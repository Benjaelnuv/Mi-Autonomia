import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Reconocimiento de voz compartido por toda la aplicación (Asistente,
/// Pictogramas y Creación de tareas):
/// - Espera hasta 30 s en modo escucha clásico ([escuchar]).
/// - En modo VAD ([escucharConVad]), calibra el ruido ambiente y detecta
///   silencio de `1,7 s` tras hablar para enviar/cerrar automáticamente sin
///   hacer esperar de más al usuario.
///
/// Si el micrófono no está disponible, nunca lanza: avisa limpio para usar
/// dibujos o escritura.
class SttService {
  SttService({SpeechToText? motor}) : _motor = motor ?? SpeechToText();

  final SpeechToText _motor;
  bool disponible = false;

  static const pausa = Duration(seconds: 5);
  static const duracionMaxima = Duration(seconds: 30);

  Timer? _timerSilencioInicial;
  Timer? _timerFinHabla;
  String _ultimoParcial = '';
  bool _resultadoEntregado = false;
  double _nivelBaseRuido = 0.0;
  int _muestrasNivel = 0;

  bool get escuchando => _motor.isListening;

  void _cancelarTimers() {
    _timerSilencioInicial?.cancel();
    _timerSilencioInicial = null;
    _timerFinHabla?.cancel();
    _timerFinHabla = null;
  }

  Future<bool> iniciar() async {
    try {
      disponible = await _motor.initialize(
        onError: (e) => debugPrint('SttService: ${e.errorMsg}'),
      );
    } catch (e) {
      debugPrint('SttService.iniciar: $e');
      disponible = false;
    }
    return disponible;
  }

  /// Empieza a escuchar en modo simple. [alTexto] recibe el texto parcial y
  /// [alTerminar] el texto final (puede ser vacío si no se entendió).
  Future<void> escuchar({
    required void Function(String texto) alTexto,
    required void Function(String texto) alTerminar,
  }) async {
    if (!disponible && !await iniciar()) {
      alTerminar('');
      return;
    }
    try {
      await _motor.listen(
        listenOptions: SpeechListenOptions(
          localeId: 'es_CL',
          pauseFor: pausa,
          listenFor: duracionMaxima,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (r) {
          alTexto(r.recognizedWords);
          if (r.finalResult) alTerminar(r.recognizedWords);
        },
      );
    } catch (e) {
      debugPrint('SttService.escuchar: $e');
      alTerminar('');
    }
  }

  /// Escucha con detección activa de voz y silencio (VAD), reutilizada por el
  /// Asistente y el dictado de tareas:
  /// - Calibra el ruido ambiente en las primeras 4 muestras.
  /// - Emite actividad de voz (`onActividadVoz`) y parciales (`onPartial`).
  /// - Corta automáticamente tras `1,7 s` de silencio posterior al habla.
  /// - Cierra limpio tras `5,5 s` si nadie habló (`onFinalizadoSinTexto`).
  ///
  /// Devuelve `false` si el micrófono no está disponible o falla al iniciar.
  Future<bool> escucharConVad(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) async {
    try {
      _cancelarTimers();
      _ultimoParcial = '';
      _resultadoEntregado = false;
      _nivelBaseRuido = 0.0;
      _muestrasNivel = 0;

      void entregarSiCorresponde(String texto) {
        if (_resultadoEntregado) return;
        final limpio = texto.trim();
        _cancelarTimers();
        onActividadVoz?.call(false, 0.0);
        _resultadoEntregado = true;
        if (limpio.isNotEmpty) {
          onResult(limpio);
        } else {
          onFinalizadoSinTexto?.call();
        }
      }

      void programarCorteTrasSilencio() {
        _timerSilencioInicial?.cancel();
        _timerFinHabla?.cancel();
        _timerFinHabla = Timer(const Duration(milliseconds: 1700), () async {
          if (_resultadoEntregado) return;
          final texto = _ultimoParcial.trim();
          await detener();
          entregarSiCorresponde(texto);
        });
      }

      disponible = await _motor.initialize(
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

      _timerSilencioInicial = Timer(const Duration(milliseconds: 5500), () async {
        if (_resultadoEntregado) return;
        if (_ultimoParcial.trim().isEmpty) {
          await detener();
          entregarSiCorresponde('');
        }
      });

      await _motor.listen(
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
            programarCorteTrasSilencio();
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: 'es_CL',
          listenFor: duracionMaxima,
          pauseFor: const Duration(milliseconds: 2200),
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
      );
      return true;
    } catch (e) {
      _cancelarTimers();
      debugPrint('SttService.escucharConVad: $e');
      return false;
    }
  }

  Future<void> detener() async {
    _cancelarTimers();
    try {
      if (_motor.isListening) await _motor.stop();
    } catch (_) {
      // Nada que detener.
    }
  }
}
