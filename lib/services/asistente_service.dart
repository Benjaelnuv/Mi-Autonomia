import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/state.dart';
import 'voz/speech_text_normalizer.dart';
import 'voz/stt_service.dart';
import 'voz/tts_service.dart';

import '../features/asistente/cliente_asistente.dart';
import '../features/asistente/respuesta_asistente.dart';

class AsistenteService {
  static const String _endpoint = String.fromEnvironment(
    'ASISTENTE_API_URL',
    defaultValue:
        'https://asistente-mi-autonomia.benja-bustos-flores.workers.dev/',
  );

  /// Si se inyecta un [FlutterTts] (solo en pruebas), se usa ese; en la app
  /// real se delega al singleton [TtsService.instancia] para compartir un solo
  /// motor TTS liviano y evitar sobrecalentamiento por instancias duplicadas.
  final FlutterTts? _ttsInyectado;
  final SpeechToText _speech;
  final ClienteAsistente _cliente;

  /// Los parámetros son opcionales y sirven para pruebas; en la app se usan
  /// los valores reales.
  AsistenteService({
    ClienteAsistente? cliente,
    FlutterTts? tts,
    SpeechToText? speech,
  }) : _cliente = cliente ?? ClienteAsistente(endpoint: Uri.parse(_endpoint)),
       _ttsInyectado = tts,
       _speech = speech ?? SpeechToText() {
    if (_ttsInyectado != null) {
      unawaited(_configurarVozInyectada(_ttsInyectado));
    }
  }

  Future<void> _configurarVozInyectada(FlutterTts tts) async {
    try {
      await tts.setLanguage('es-CL');
      await tts.setSpeechRate(appState.velocidadVoz);
      await tts.setVolume(1.0);
      await tts.setPitch(1.02);
      await tts.awaitSpeakCompletion(false);
    } catch (error) {
      debugPrint('Asistente: no se pudo configurar la voz ($error).');
    }
  }

  /// Consulta al asistente y devuelve un resultado tipado. Nunca lanza.
  Future<ResultadoConsulta> consultar(
    String pregunta, {
    Map<String, dynamic>? contexto,
  }) => _cliente.consultar(pregunta, contexto: contexto);

  /// Se mantiene por compatibilidad: devuelve el texto de la respuesta o el
  /// mensaje de error que corresponde.
  Future<String> preguntar(
    String pregunta, {
    Map<String, dynamic>? contexto,
  }) async {
    final resultado = await consultar(pregunta, contexto: contexto);
    return switch (resultado) {
      ConsultaExitosa(:final texto) => texto,
      ConsultaFallida(:final tipo) => mensajeDeFallo(tipo),
    };
  }

  /// Lee en voz alta usando el motor único [TtsService.instancia].
  /// Si la voz falla, no lanza: el texto sigue en pantalla.
  Future<void> hablar(String texto) async {
    final inyectado = _ttsInyectado;
    if (inyectado == null) {
      await TtsService.instancia.hablar(texto);
      return;
    }
    try {
      final limpio = SpeechTextNormalizer.normalizar(texto);
      if (limpio.isEmpty) return;
      await inyectado.setSpeechRate(appState.velocidadVoz);
      await inyectado.stop();
      await inyectado.speak(limpio);
    } catch (error) {
      debugPrint('Asistente: no se pudo leer en voz alta ($error).');
    }
  }

  Timer? _timerSilencioInicial;
  Timer? _timerFinHabla;
  String _ultimoParcial = '';
  bool _resultadoEntregado = false;
  double _nivelBaseRuido = 0.0;
  int _muestrasNivel = 0;

  void _cancelarTimersEscucha() {
    _timerSilencioInicial?.cancel();
    _timerSilencioInicial = null;
    _timerFinHabla?.cancel();
    _timerFinHabla = null;
  }

  Future<void> detenerEscucha() async {
    _cancelarTimersEscucha();
    try {
      if (_speech.isListening) await _speech.stop();
    } catch (error) {
      debugPrint('Asistente: no se pudo detener el micrófono ($error).');
    }
  }

  Future<void> detenerVoz() async {
    try {
      final inyectado = _ttsInyectado;
      if (inyectado != null) {
        await inyectado.stop();
      } else {
        await TtsService.instancia.detener();
      }
      await detenerEscucha();
    } catch (error) {
      debugPrint('Asistente: no se pudo detener la voz ($error).');
    }
  }

  /// Escucha con detección activa de voz y silencio (VAD):
  /// - Detecta en tiempo real cuándo alguien está hablando o callado (`onActividadVoz`).
  /// - Muestra palabras parciales al vuelo (`onPartial`).
  /// - Al detectar `1.7 s` de silencio tras hablar, envía automáticamente sin
  ///   esperar 5–24 segundos incómodos.
  /// - Si nadie habla en `5.5 s`, cierra limpio (`onFinalizadoSinTexto`).
  ///
  /// Devuelve `false` si el micrófono no está disponible o falla.
  Future<bool> escuchar(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) async {
    try {
      _cancelarTimersEscucha();
      _ultimoParcial = '';
      _resultadoEntregado = false;
      _nivelBaseRuido = 0.0;
      _muestrasNivel = 0;

      void entregarSiCorresponde(String texto) {
        if (_resultadoEntregado) return;
        final limpio = texto.trim();
        _cancelarTimersEscucha();
        onActividadVoz?.call(false, 0.0);
        if (limpio.isNotEmpty) {
          _resultadoEntregado = true;
          onResult(limpio);
        } else {
          _resultadoEntregado = true;
          onFinalizadoSinTexto?.call();
        }
      }

      void programarCorteTrasSilencio() {
        _timerSilencioInicial?.cancel();
        _timerFinHabla?.cancel();
        _timerFinHabla = Timer(const Duration(milliseconds: 1700), () async {
          if (_resultadoEntregado) return;
          final texto = _ultimoParcial.trim();
          await detenerEscucha();
          entregarSiCorresponde(texto);
        });
      }

      final disponible = await _speech.initialize(
        onStatus: (estado) {
          if (_resultadoEntregado) return;
          if (estado == 'done' || estado == 'notListening') {
            entregarSiCorresponde(_ultimoParcial);
          }
        },
        onError: (_) {
          if (_resultadoEntregado) return;
          entregarSiCorresponde(_ultimoParcial);
        },
      );
      if (!disponible) return false;

      // Si pasan 5.5 s sin que nadie hable, cierra suavemente para evitar esperas largas.
      _timerSilencioInicial = Timer(const Duration(milliseconds: 5500), () async {
        if (_resultadoEntregado) return;
        if (_ultimoParcial.trim().isEmpty) {
          await detenerEscucha();
          entregarSiCorresponde('');
        }
      });

      await _speech.listen(
        onResult: (resultado) {
          if (_resultadoEntregado) return;
          final palabras = resultado.recognizedWords.trim();
          if (palabras.isNotEmpty) {
            _ultimoParcial = palabras;
            onPartial?.call(palabras);
            onActividadVoz?.call(true, 0.75);
            if (resultado.finalResult) {
              entregarSiCorresponde(palabras);
            } else {
              programarCorteTrasSilencio();
            }
          } else if (resultado.finalResult) {
            entregarSiCorresponde(_ultimoParcial);
          }
        },
        onSoundLevelChange: (level) {
          if (_resultadoEntregado) return;
          // Calibra el ruido ambiente con las primeras 4 muestras para distinguir
          // voz real de ruido de fondo en cualquier teléfono Android.
          if (_muestrasNivel < 4) {
            _nivelBaseRuido =
                ((_nivelBaseRuido * _muestrasNivel) + level) /
                (_muestrasNivel + 1);
            _muestrasNivel++;
          }
          final delta = level - _nivelBaseRuido;
          final hablando = delta > 2.2 || level > 4.0;
          final normalizado = ((delta + 1.0) / 10.0).clamp(0.0, 1.0);
          onActividadVoz?.call(hablando, normalizado);
          if (hablando && _ultimoParcial.isNotEmpty) {
            // La persona sigue hablando: renueva el temporizador de silencio.
            programarCorteTrasSilencio();
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: 'es_CL',
          listenFor: SttService.duracionMaxima,
          pauseFor: const Duration(milliseconds: 2200),
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
      );
      return true;
    } catch (error) {
      _cancelarTimersEscucha();
      debugPrint('Asistente: no se pudo usar el micrófono ($error).');
      return false;
    }
  }

  /// Libera el cliente HTTP propio. Llamar al cerrar la pantalla.
  void cerrar() => _cliente.cerrar();
}
