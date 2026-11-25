import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/state.dart';
import 'speech_text_normalizer.dart';

/// Firma de una voz inyectable (pruebas o pantallas sin voz).
typedef Hablar = Future<void> Function(String texto);

/// Voz única de la app: español de Chile, velocidad de Ajustes y
/// texto normalizado. Si el teléfono no tiene es-CL, usa es-419 o es-ES.
/// Nunca lanza: si la voz falla, el texto sigue en pantalla.
class TtsService {
  TtsService._();
  static final TtsService instancia = TtsService._();

  /// Reemplazo para pruebas: si no es `null`, se usa en vez del motor real.
  @visibleForTesting
  static Hablar? hablarDePrueba;

  FlutterTts? _tts;
  bool _listo = false;
  double? _velocidadAplicada;
  String? _vozAplicada;

  static const _idiomas = ['es-CL', 'es-419', 'es-US', 'es-ES', 'es'];

  Future<FlutterTts> _motor() async {
    final tts = _tts ??= FlutterTts();
    if (!_listo) {
      for (final idioma in _idiomas) {
        try {
          final ok = await tts.isLanguageAvailable(idioma);
          if (ok == true) {
            await tts.setLanguage(idioma);
            break;
          }
        } catch (_) {
          // Se prueba el siguiente idioma.
        }
      }
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);
      _listo = true;
    }
    final velocidad = appState.velocidadVoz;
    if (_velocidadAplicada != velocidad) {
      await tts.setSpeechRate(velocidad);
      _velocidadAplicada = velocidad;
    }
    final voz = appState.vozPreferida;
    if (voz != null && voz != _vozAplicada) {
      try {
        await tts.setVoice({'name': voz, 'locale': 'es-CL'});
      } catch (_) {
        // Voz no disponible: se queda la automática.
      }
      _vozAplicada = voz;
    }
    return tts;
  }

  /// Lee [texto] en voz alta. Corta lo que se estaba leyendo antes.
  Future<void> hablar(String texto) async {
    final limpio = SpeechTextNormalizer.normalizar(texto);
    if (limpio.isEmpty) return;
    final prueba = hablarDePrueba;
    if (prueba != null) return prueba(limpio);
    try {
      final tts = await _motor();
      await tts.stop();
      await tts.speak(limpio);
    } catch (e) {
      debugPrint('TtsService.hablar: $e');
    }
  }

  Future<void> detener() async {
    try {
      await _tts?.stop();
    } catch (_) {
      // Nada que detener.
    }
  }

  /// Voces en español del teléfono, para elegir en Ajustes.
  Future<List<String>> vocesEnEspanol() async {
    try {
      final tts = await _motor();
      final voces = await tts.getVoices;
      if (voces is! List) return const [];
      return [
        for (final v in voces)
          if (v is Map &&
              (v['locale']?.toString().toLowerCase().startsWith('es') ?? false))
            v['name'].toString(),
      ];
    } catch (_) {
      return const [];
    }
  }
}
