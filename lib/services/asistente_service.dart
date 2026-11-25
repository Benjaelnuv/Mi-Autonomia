import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/state.dart';
import 'voz/speech_text_normalizer.dart';
import 'voz/stt_service.dart';

import '../features/asistente/cliente_asistente.dart';
import '../features/asistente/respuesta_asistente.dart';

class AsistenteService {
  static const String _endpoint = String.fromEnvironment(
    'ASISTENTE_API_URL',
    defaultValue:
        'https://asistente-mi-autonomia.benja-bustos-flores.workers.dev/',
  );

  final FlutterTts _tts;
  final SpeechToText _speech;
  final ClienteAsistente _cliente;

  /// Los parámetros son opcionales y sirven para pruebas; en la app se usan
  /// los valores reales.
  AsistenteService({
    ClienteAsistente? cliente,
    FlutterTts? tts,
    SpeechToText? speech,
  }) : _cliente = cliente ?? ClienteAsistente(endpoint: Uri.parse(_endpoint)),
       _tts = tts ?? FlutterTts(),
       _speech = speech ?? SpeechToText() {
    unawaited(_configurarVoz());
  }

  Future<void> _configurarVoz() async {
    try {
      await _tts.setLanguage('es-CL');
      await _tts.setSpeechRate(appState.velocidadVoz);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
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

  /// Lee en voz alta. Si la voz falla, no lanza: el texto sigue en pantalla.
  Future<void> hablar(String texto) async {
    try {
      final limpio = SpeechTextNormalizer.normalizar(texto);
      if (limpio.isEmpty) return;
      await _tts.setSpeechRate(appState.velocidadVoz);
      await _tts.stop();
      await _tts.speak(limpio);
    } catch (error) {
      debugPrint('Asistente: no se pudo leer en voz alta ($error).');
    }
  }

  Future<void> detenerVoz() async {
    try {
      await _tts.stop();
      if (_speech.isListening) await _speech.stop();
    } catch (error) {
      debugPrint('Asistente: no se pudo detener la voz ($error).');
    }
  }

  /// Devuelve `false` si el micrófono no está disponible o falla.
  Future<bool> escuchar(void Function(String texto) onResult) async {
    try {
      final disponible = await _speech.initialize();
      if (!disponible) return false;
      await _speech.listen(
        onResult: (resultado) {
          if (resultado.finalResult &&
              resultado.recognizedWords.trim().isNotEmpty) {
            onResult(resultado.recognizedWords.trim());
          }
        },
        // Tiempos amplios (estándar SENADIS): 5 s de pausa, 30 s máximo.
        listenOptions: SpeechListenOptions(
          localeId: 'es_CL',
          listenFor: SttService.duracionMaxima,
          pauseFor: SttService.pausa,
          listenMode: ListenMode.dictation,
          partialResults: false,
        ),
      );
      return true;
    } catch (error) {
      debugPrint('Asistente: no se pudo usar el micrófono ($error).');
      return false;
    }
  }

  /// Libera el cliente HTTP propio. Llamar al cerrar la pantalla.
  void cerrar() => _cliente.cerrar();
}
