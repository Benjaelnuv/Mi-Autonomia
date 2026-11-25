import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Reconocimiento de voz con tiempos amplios: espera 5 s de silencio y
/// escucha hasta 30 s, para que la persona hable a su ritmo.
/// Si el micrófono no está disponible, [disponible] queda en `false` y la
/// pantalla ofrece escribir o tocar botones.
class SttService {
  SttService({SpeechToText? motor}) : _motor = motor ?? SpeechToText();

  final SpeechToText _motor;
  bool disponible = false;

  static const pausa = Duration(seconds: 5);
  static const duracionMaxima = Duration(seconds: 30);

  bool get escuchando => _motor.isListening;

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

  /// Empieza a escuchar. [alTexto] recibe el texto parcial y [alTerminar]
  /// el texto final (puede ser vacío si no se entendió).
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

  Future<void> detener() async {
    try {
      await _motor.stop();
    } catch (_) {
      // Nada que detener.
    }
  }
}
