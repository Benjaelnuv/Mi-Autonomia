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
  final SttService _stt;
  final ClienteAsistente _cliente;

  /// Los parámetros son opcionales y sirven para pruebas; en la app se usan
  /// los valores reales.
  AsistenteService({
    ClienteAsistente? cliente,
    FlutterTts? tts,
    SpeechToText? speech,
    SttService? stt,
  }) : _cliente = cliente ?? ClienteAsistente(endpoint: Uri.parse(_endpoint)),
       _ttsInyectado = tts,
       _stt = stt ?? SttService(motor: speech) {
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

  Future<void> detenerEscucha() => _stt.detener();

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

  /// Escucha con detección activa de voz y silencio (VAD) delegando en
  /// [SttService] para compartir el mismo motor en toda la app.
  Future<bool> escuchar(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) => _stt.escucharConVad(
    onResult,
    onPartial: onPartial,
    onActividadVoz: onActividadVoz,
    onFinalizadoSinTexto: onFinalizadoSinTexto,
  );

  /// Libera el cliente HTTP propio. Llamar al cerrar la pantalla.
  void cerrar() => _cliente.cerrar();
}
