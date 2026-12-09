import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/state.dart';
import 'speech_text_normalizer.dart';
import 'voces_pregrabadas.dart';

/// Firma de una voz inyectable (pruebas o pantallas sin voz).
typedef Hablar = Future<void> Function(String texto);

/// Metadatos normalizados de una voz en español disponible en el dispositivo.
class VozEspanol {
  const VozEspanol({
    required this.nombre,
    required this.locale,
    required this.etiqueta,
    required this.puntuacion,
    required this.esLocal,
    required this.esNeural,
  });

  final String nombre;
  final String locale;
  final String etiqueta;
  final int puntuacion;
  final bool esLocal;
  final bool esNeural;
}

/// Motor único de voz de la app (singleton):
/// - Selecciona automáticamente la voz en español más natural/neural **local**
///   del dispositivo (priorizando `com.google.android.tts` en Android, sin
///   modelos pesados en CPU ni streaming constante que calienten el teléfono).
/// - Comparte una sola instancia nativa de `FlutterTts` en toda la app
///   (incluido el Asistente) y cachea el listado de voces para evitar llamadas
///   IPC repetitivas.
/// - Detiene la síntesis solo cuando realmente está activa y aplica antispam
///   de 220 ms ante toques repetidos.
/// - Nunca lanza: si la voz falla, el texto sigue en pantalla.
class TtsService {
  TtsService._();
  static final TtsService instancia = TtsService._();

  /// Reemplazo para pruebas: si no es `null`, se usa en vez del motor real.
  @visibleForTesting
  static Hablar? hablarDePrueba;

  /// Reemplazo para pruebas de reproducción de audios MP3 pregrabados.
  @visibleForTesting
  static Future<bool> Function(String asset, double velocidad)?
  reproducirPregrabadoDePrueba;

  static const MethodChannel _canalVoz = MethodChannel('itsmylife/voz');

  /// Motor preferido en Android: Google Speech Recognition & Synthesis usa
  /// voces neurales livianas locales optimizadas por hardware (bajo calor).
  static const String _motorGoogleAndroid = 'com.google.android.tts';

  static const List<String> _idiomas = ['es-CL', 'es-419', 'es-US', 'es-ES', 'es'];

  /// Tono ligeramente más cálido que el 1.0 plano por defecto, sin sonar agudo.
  static const double _tonoHumano = 1.0;

  /// Ventana corta para evitar repetir la misma frase en toques accidentales.
  static const Duration _ventanaAntispam = Duration(milliseconds: 220);

  FlutterTts? _tts;
  Future<FlutterTts>? _inicializando;
  bool _listo = false;
  bool _hablando = false;
  bool _pregrabadoActivo = false;
  double? _velocidadAplicada;
  String? _vozAplicada;
  List<VozEspanol>? _vocesCacheadas;
  String? _ultimoTexto;
  DateTime? _ultimoDisparo;

  /// Clasifica y ordena las voces crudas devueltas por `FlutterTts.getVoices`
  /// priorizando voces en español **locales** (cero uso de red/batería) y de
  /// calidad **neural/natural** por sobre sintetizadores robóticos antiguos.
  static List<VozEspanol> ordenarVocesNaturales(List<dynamic> crudas) {
    final encontradas = <String, VozEspanol>{};
    for (final item in crudas) {
      if (item is! Map) continue;
      final nombre = item['name']?.toString().trim() ?? '';
      final locale = item['locale']?.toString().trim() ?? '';
      if (nombre.isEmpty || locale.isEmpty) continue;
      final locLower = locale.toLowerCase().replaceAll('_', '-');
      if (!locLower.startsWith('es')) continue;

      final lower = nombre.toLowerCase();
      final requiereRed =
          item['networkConnectionRequired'] == true ||
          lower.contains('-network') ||
          lower.contains('network');
      final esLocal = !requiereRed;

      final esNeural =
          lower.contains('neural') ||
          lower.contains('wavenet') ||
          lower.contains('studio') ||
          lower.contains('natural') ||
          lower.contains('enhanced') ||
          lower.contains('premium') ||
          lower.contains('journey') ||
          lower.contains('chirp') ||
          lower.contains('hd') ||
          lower.contains('online') ||
          lower.contains('siri') ||
          RegExp(r'es-[a-z]{2}-x-(sfb|esd|esc|esf|esg|sfg|eea|eed|eef|esb|sfa|esl)').hasMatch(lower);

      final esAntigua =
          lower.contains('compact') ||
          lower.contains('legacy') ||
          lower.contains('espeak') ||
          lower.contains('pico') ||
          lower.contains('robot') ||
          lower.contains('low');

      var puntos = 0;
      // Prioridad 1: voz local en dispositivo (rápida, offline y sin calor por red).
      if (esLocal) puntos += 120;
      // Prioridad 2: motor neural / alta naturalidad.
      if (esNeural) puntos += 70;
      if (esAntigua) puntos -= 80;

      // Prioridad 3: cercanía al español de Chile y Latinoamérica.
      if (locLower == 'es-cl') {
        puntos += 50;
      } else if (locLower == 'es-419' ||
          locLower == 'es-us' ||
          locLower == 'es-mx' ||
          locLower == 'es-ar' ||
          locLower == 'es-co') {
        puntos += 40;
      } else if (locLower == 'es-es') {
        puntos += 20;
      } else {
        puntos += 15;
      }

      // Evita duplicados por nombre manteniendo el mejor puntaje.
      final previa = encontradas[nombre];
      if (previa == null || puntos > previa.puntuacion) {
        encontradas[nombre] = VozEspanol(
          nombre: nombre,
          locale: locale,
          etiqueta: '',
          puntuacion: puntos,
          esLocal: esLocal,
          esNeural: esNeural,
        );
      }
    }

    final ordenadas = encontradas.values.toList()
      ..sort((a, b) => b.puntuacion.compareTo(a.puntuacion));

    // Asigna etiquetas legibles en Lectura Fácil en vez de IDs técnicos crudos.
    final resultado = <VozEspanol>[];
    for (var i = 0; i < ordenadas.length; i++) {
      final v = ordenadas[i];
      final region = _nombreRegion(v.locale);
      final tipo = v.esNeural ? 'Voz natural' : 'Voz clara';
      resultado.add(
        VozEspanol(
          nombre: v.nombre,
          locale: v.locale,
          etiqueta: '$tipo ${i + 1} ($region)',
          puntuacion: v.puntuacion,
          esLocal: v.esLocal,
          esNeural: v.esNeural,
        ),
      );
    }
    return resultado;
  }

  static String _nombreRegion(String locale) {
    final l = locale.toLowerCase().replaceAll('_', '-');
    if (l.startsWith('es-cl')) return 'Chile';
    if (l.startsWith('es-419') || l.startsWith('es-us')) return 'Latinoamérica';
    if (l.startsWith('es-mx')) return 'México';
    if (l.startsWith('es-ar')) return 'Argentina';
    if (l.startsWith('es-co')) return 'Colombia';
    if (l.startsWith('es-es')) return 'España';
    return 'Español';
  }

  Future<FlutterTts> _motor() {
    if (_listo && _tts != null) {
      return _sincronizarPreferencias(_tts!);
    }
    return _inicializando ??= _inicializarMotor();
  }

  Future<FlutterTts> _inicializarMotor() async {
    final tts = _tts ??= FlutterTts();
    try {
      // En Android prefiere el motor nativo de Google (voces neurales locales
      // livianas y eficientes en batería/temperatura).
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final engines = await tts.getEngines;
          if (engines is List &&
              engines.any((e) => e.toString() == _motorGoogleAndroid)) {
            await tts.setEngine(_motorGoogleAndroid);
          }
        } catch (_) {
          // Usa el motor configurado por el teléfono.
        }
      }

      tts.setStartHandler(() => _hablando = true);
      tts.setCompletionHandler(() => _hablando = false);
      tts.setCancelHandler(() => _hablando = false);
      tts.setErrorHandler((_) => _hablando = false);

      await tts.awaitSpeakCompletion(false);

      // Descubre voces en español una sola vez y elige la más natural local.
      final voces = await _cargarVocesUnaVez(tts);
      if (voces.isNotEmpty) {
        final mejor = voces.first;
        try {
          await tts.setLanguage(mejor.locale);
          await tts.setVoice({'name': mejor.nombre, 'locale': mejor.locale});
          _vozAplicada = mejor.nombre;
        } catch (_) {
          await _configurarIdiomaRespaldo(tts);
        }
      } else {
        await _configurarIdiomaRespaldo(tts);
      }

      await tts.setVolume(1.0);
      await tts.setPitch(_tonoHumano);
      _listo = true;
    } finally {
      _inicializando = null;
    }
    return _sincronizarPreferencias(tts);
  }

  Future<void> _configurarIdiomaRespaldo(FlutterTts tts) async {
    for (final idioma in _idiomas) {
      try {
        final ok = await tts.isLanguageAvailable(idioma);
        if (ok == true) {
          await tts.setLanguage(idioma);
          return;
        }
      } catch (_) {
        // Se prueba el siguiente idioma.
      }
    }
  }

  Future<List<VozEspanol>> _cargarVocesUnaVez(FlutterTts tts) async {
    final cache = _vocesCacheadas;
    if (cache != null) return cache;
    try {
      final crudas = await tts.getVoices;
      if (crudas is List) {
        final ordenadas = ordenarVocesNaturales(crudas);
        _vocesCacheadas = ordenadas;
        return ordenadas;
      }
    } catch (_) {
      // Sin listado de voces disponible.
    }
    return const [];
  }

  Future<FlutterTts> _sincronizarPreferencias(FlutterTts tts) async {
    final velocidad = appState.velocidadVoz;
    if (_velocidadAplicada != velocidad) {
      await tts.setSpeechRate(velocidad);
      _velocidadAplicada = velocidad;
    }

    final preferidaBruta = appState.vozPreferida;
    final preferida = esVozPregrabada(preferidaBruta) ? null : preferidaBruta;
    if (preferida != null && preferida != _vozAplicada) {
      final voces = await _cargarVocesUnaVez(tts);
      VozEspanol? encontrada;
      for (final v in voces) {
        if (v.nombre == preferida) {
          encontrada = v;
          break;
        }
      }
      try {
        final locale = encontrada?.locale ?? 'es-CL';
        await tts.setLanguage(locale);
        await tts.setVoice({'name': preferida, 'locale': locale});
      } catch (_) {
        // Voz no disponible: conserva la automática.
      }
      _vozAplicada = preferida;
    } else if (preferida == null && _vocesCacheadas != null && _vocesCacheadas!.isNotEmpty) {
      final mejor = _vocesCacheadas!.first;
      if (_vozAplicada != mejor.nombre) {
        try {
          await tts.setLanguage(mejor.locale);
          await tts.setVoice({'name': mejor.nombre, 'locale': mejor.locale});
        } catch (_) {
          // Conserva la actual.
        }
        _vozAplicada = mejor.nombre;
      }
    }
    return tts;
  }

  /// Lee [texto] en voz alta con prosodia natural. Corta solo si ya había una
  /// locución activa e ignora repeticiones idénticas en menos de 220 ms.
  Future<void> hablar(String texto) async {
    final limpio = SpeechTextNormalizer.normalizar(texto);
    if (limpio.isEmpty) return;
    final prueba = hablarDePrueba;
    if (prueba != null) return prueba(limpio);

    final ahora = DateTime.now();
    if (_ultimoTexto == limpio &&
        _ultimoDisparo != null &&
        ahora.difference(_ultimoDisparo!) < _ventanaAntispam) {
      return;
    }
    _ultimoTexto = limpio;
    _ultimoDisparo = ahora;

    final assetPregrabado = resolverAssetPregrabado(
      appState.vozPreferida,
      limpio,
    );
    if (assetPregrabado != null) {
      try {
        await _tts?.stop();
      } catch (_) {
        // Sin síntesis activa.
      }
      _hablando = false;
      final factorVelocidad =
          (appState.velocidadVoz * 2.0).clamp(0.5, 1.5).toDouble();
      if (await _reproducirPregrabado(assetPregrabado, factorVelocidad)) {
        _hablando = true;
        _pregrabadoActivo = true;
        return;
      }
    }

    await _detenerPregrabado();

    try {
      final tts = await _motor();
      if (_hablando) {
        await tts.stop();
        _hablando = false;
      }
      _hablando = true;
      await tts.speak(limpio);
    } catch (e) {
      _hablando = false;
      debugPrint('TtsService.hablar: $e');
    }
  }

  Future<bool> _reproducirPregrabado(String asset, double velocidad) async {
    final prueba = reproducirPregrabadoDePrueba;
    if (prueba != null) return prueba(asset, velocidad);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      return await _canalVoz.invokeMethod<bool>('reproducirAsset', {
            'asset': asset,
            'velocidad': velocidad,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _detenerPregrabado() async {
    if (!_pregrabadoActivo) return;
    _pregrabadoActivo = false;
    if (reproducirPregrabadoDePrueba != null) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _canalVoz.invokeMethod<bool>('detener');
    } catch (_) {
      // Sin canal nativo en entorno de pruebas.
    }
  }

  /// Detiene inmediatamente la locución y libera la síntesis activa.
  Future<void> detener() async {
    _hablando = false;
    await _detenerPregrabado();
    try {
      await _tts?.stop();
    } catch (_) {
      // Nada que detener.
    }
  }

  /// Mejores voces locales en español disponibles en el teléfono, ordenadas de
  /// la más humana/natural a la más simple (máximo 5 para baja carga cognitiva).
  Future<List<VozEspanol>> vocesNaturalesEnEspanol({int maximo = 5}) async {
    try {
      final tts = await _motor();
      final todas = await _cargarVocesUnaVez(tts);
      final locales = todas.where((v) => v.esLocal).toList();
      final fuente = locales.isNotEmpty ? locales : todas;
      return fuente.take(maximo).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Compatibilidad: devuelve los nombres de voces en español del teléfono.
  Future<List<String>> vocesEnEspanol() async {
    final voces = await vocesNaturalesEnEspanol(maximo: 10);
    return [for (final v in voces) v.nombre];
  }
}
