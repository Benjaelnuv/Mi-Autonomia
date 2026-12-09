import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'limpiador_habla_disfluente.dart';

/// Selecciona el mejor código de idioma español disponible en el dispositivo
/// (priorizando español de Chile y Latinoamérica). Devuelve `null` si el
/// motor no informa idiomas en español, para usar el idioma del sistema sin
/// fallar con `error_language_not_supported`.
String? elegirLocaleEspanol(List<String> localeIds) {
  if (localeIds.isEmpty) return null;
  const preferencias = [
    'es_cl',
    'es_419',
    'es_ar',
    'es_pe',
    'es_co',
    'es_mx',
    'es_us',
    'es_es',
  ];
  final normalizados = <String, String>{
    for (final raw in localeIds)
      if (raw.trim().isNotEmpty)
        raw.trim().toLowerCase().replaceAll('-', '_'): raw.trim(),
  };

  for (final pref in preferencias) {
    final hit = normalizados[pref];
    if (hit != null) return hit;
  }
  for (final entry in normalizados.entries) {
    if (entry.key == 'es' || entry.key.startsWith('es_')) {
      return entry.value;
    }
  }
  return null;
}

/// Reconocimiento de voz compartido por toda la aplicación (Asistente,
/// Pictogramas y Creación de tareas):
/// - Espera con paciencia ante habla entrecortada o dispositivos más lentos
///   como el Moto G35 5G: hasta 10 s antes de empezar y 4,2 s de silencio tras
///   la última palabra o detección de voz.
/// - Re-engancha automáticamente la escucha si Android corta prematuramente por
///   pausa breve entre palabras (`done` / `error_speech_timeout` / `error_no_match`),
///   acumulando el texto sin perder lo ya dicho.
/// - Resuelve automáticamente un `localeId` en español disponible en el equipo.
/// - Limpia tartamudeos y repeticiones cuando [limpiarDisfluencias] es `true`.
class SttService {
  SttService({
    SpeechToText? motor,
    this.escuchaPaciente = true,
    this.limpiarDisfluencias = true,
    this.silencioInicial = silencioInicialPaciente,
    this.silencioTrasHabla = silencioTrasHablaPaciente,
  }) : _motor = motor ?? SpeechToText();

  final SpeechToText _motor;
  final bool escuchaPaciente;
  final bool limpiarDisfluencias;
  final Duration silencioInicial;
  final Duration silencioTrasHabla;

  bool disponible = false;

  static const pausa = Duration(seconds: 6);
  static const duracionMaxima = Duration(seconds: 60);
  static const silencioInicialPaciente = Duration(seconds: 10);
  static const silencioTrasHablaPaciente = Duration(milliseconds: 4200);
  static const int maxReenganches = 6;

  Timer? _timerSilencioInicial;
  Timer? _timerFinHabla;
  Timer? _timerReenganche;

  String _textoAcumulado = '';
  String _textoSegmentoActual = '';
  bool _resultadoEntregado = false;
  bool _detencionManual = false;
  int _reenganches = 0;
  String? _localeResuelto;

  double _nivelBaseRuido = 0.0;
  int _muestrasNivel = 0;

  void Function(String texto)? _onResultActivo;
  void Function(String textoParcial)? _onPartialActivo;
  void Function(bool hablando, double nivelNormalizado)? _onActividadActivo;
  VoidCallback? _onSinTextoActivo;

  bool get escuchando => _motor.isListening;

  void _cancelarTimers() {
    _timerSilencioInicial?.cancel();
    _timerSilencioInicial = null;
    _timerFinHabla?.cancel();
    _timerFinHabla = null;
    _timerReenganche?.cancel();
    _timerReenganche = null;
  }

  String _textoActualCombinado() {
    if (limpiarDisfluencias) {
      return combinarSegmentosVoz(_textoAcumulado, _textoSegmentoActual);
    }
    return [
      if (_textoAcumulado.trim().isNotEmpty) _textoAcumulado.trim(),
      if (_textoSegmentoActual.trim().isNotEmpty) _textoSegmentoActual.trim(),
    ].join(' ');
  }

  void _consolidarSegmentoActual() {
    if (_textoSegmentoActual.trim().isEmpty) return;
    _textoAcumulado = _textoActualCombinado();
    _textoSegmentoActual = '';
  }

  static bool _esErrorRecuperable(String errorMsg) {
    final e = errorMsg.toLowerCase();
    return e.contains('timeout') || e.contains('no_match') || e.contains('busy');
  }

  Future<String?> _resolverLocale() async {
    try {
      final lista = await _motor.locales();
      final ids = [for (final l in lista) l.localeId];
      return elegirLocaleEspanol(ids);
    } catch (_) {
      return null;
    }
  }

  Future<bool> iniciar() async {
    try {
      disponible = await _motor.initialize(
        onError: (e) => debugPrint('SttService: ${e.errorMsg}'),
      );
      if (disponible) {
        _localeResuelto = await _resolverLocale();
      }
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
          localeId: _localeResuelto,
          pauseFor: pausa,
          listenFor: duracionMaxima,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (r) {
          final txt = limpiarDisfluencias
              ? limpiarHablaDisfluente(r.recognizedWords)
              : r.recognizedWords;
          alTexto(txt);
          if (r.finalResult) alTerminar(txt);
        },
      );
    } catch (e) {
      debugPrint('SttService.escuchar: $e');
      alTerminar('');
    }
  }

  void _entregarSiCorresponde(String texto) {
    if (_resultadoEntregado) return;
    final limpio = limpiarDisfluencias
        ? limpiarHablaDisfluente(texto)
        : texto.trim();
    _cancelarTimers();
    _onActividadActivo?.call(false, 0.0);
    _resultadoEntregado = true;
    final onResult = _onResultActivo;
    final onSinTexto = _onSinTextoActivo;
    _onResultActivo = null;
    _onPartialActivo = null;
    _onActividadActivo = null;
    _onSinTextoActivo = null;

    if (limpio.isNotEmpty) {
      onResult?.call(limpio);
    } else {
      onSinTexto?.call();
    }
  }

  void _programarSilencioInicial() {
    _timerSilencioInicial?.cancel();
    _timerSilencioInicial = Timer(silencioInicial, () async {
      if (_resultadoEntregado) return;
      final combinado = _textoActualCombinado();
      if (combinado.isEmpty) {
        _detencionManual = true;
        await detener();
        _entregarSiCorresponde('');
      }
    });
  }

  void _programarCorteTrasSilencio() {
    _timerSilencioInicial?.cancel();
    _timerFinHabla?.cancel();
    _timerFinHabla = Timer(silencioTrasHabla, () async {
      if (_resultadoEntregado) return;
      _detencionManual = true;
      final texto = _textoActualCombinado();
      await detener();
      _entregarSiCorresponde(texto);
    });
  }

  void _programarReenganche() {
    if (!escuchaPaciente ||
        _detencionManual ||
        _resultadoEntregado ||
        _reenganches >= maxReenganches) {
      _entregarSiCorresponde(_textoActualCombinado());
      return;
    }
    _consolidarSegmentoActual();
    if (_textoAcumulado.isNotEmpty) {
      if (_timerFinHabla == null) _programarCorteTrasSilencio();
    } else {
      if (_timerSilencioInicial == null) _programarSilencioInicial();
    }
    _reenganches++;
    _timerReenganche?.cancel();
    _timerReenganche = Timer(const Duration(milliseconds: 220), () {
      if (_resultadoEntregado || _detencionManual) return;
      unawaited(_iniciarListenActivo());
    });
  }

  Future<void> _iniciarListenActivo() async {
    if (_resultadoEntregado || _detencionManual) return;
    try {
      await _motor.listen(
        onResult: (resultado) {
          if (_resultadoEntregado) return;
          final palabras = resultado.recognizedWords.trim();
          if (palabras.isNotEmpty) {
            _textoSegmentoActual = palabras;
            final visible = _textoActualCombinado();
            _onPartialActivo?.call(visible);
            _onActividadActivo?.call(true, 0.75);
            if (resultado.finalResult) {
              _consolidarSegmentoActual();
              if (!escuchaPaciente) {
                _entregarSiCorresponde(visible);
              } else {
                _programarCorteTrasSilencio();
              }
            } else {
              _programarCorteTrasSilencio();
            }
          } else if (resultado.finalResult) {
            if (!escuchaPaciente) {
              _entregarSiCorresponde(_textoActualCombinado());
            } else {
              _programarReenganche();
            }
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
          final hablando = delta > 1.5 || level > 2.5;
          final normalizado = ((delta + 1.0) / 10.0).clamp(0.0, 1.0);
          _onActividadActivo?.call(hablando, normalizado);
          if (hablando) {
            if (_textoActualCombinado().isNotEmpty) {
              _programarCorteTrasSilencio();
            } else {
              _programarSilencioInicial();
            }
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: _localeResuelto,
          listenFor: duracionMaxima,
          pauseFor: pausa,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: !escuchaPaciente,
        ),
      );
    } catch (e) {
      debugPrint('SttService._iniciarListenActivo: $e');
      _entregarSiCorresponde(_textoActualCombinado());
    }
  }

  /// Escucha con detección activa de voz y silencio (VAD), reutilizada por el
  /// Asistente, BotonDictadoInput y dictado de tareas.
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
      _textoAcumulado = '';
      _textoSegmentoActual = '';
      _resultadoEntregado = false;
      _detencionManual = false;
      _reenganches = 0;
      _nivelBaseRuido = 0.0;
      _muestrasNivel = 0;

      _onResultActivo = onResult;
      _onPartialActivo = onPartial;
      _onActividadActivo = onActividadVoz;
      _onSinTextoActivo = onFinalizadoSinTexto;

      disponible = await _motor.initialize(
        onStatus: (estado) {
          if (_resultadoEntregado || _detencionManual) return;
          if (estado == 'done' || estado == 'notListening') {
            _programarReenganche();
          }
        },
        onError: (e) {
          if (_resultadoEntregado || _detencionManual) return;
          if (escuchaPaciente && _esErrorRecuperable(e.errorMsg)) {
            _programarReenganche();
          } else {
            _entregarSiCorresponde(_textoActualCombinado());
          }
        },
      );
      if (!disponible) return false;

      _localeResuelto ??= await _resolverLocale();
      _programarSilencioInicial();
      await _iniciarListenActivo();
      return true;
    } catch (e) {
      _cancelarTimers();
      debugPrint('SttService.escucharConVad: $e');
      return false;
    }
  }

  /// Finaliza la escucha manualmente conservando y entregando todo el texto
  /// captado hasta este momento (sin descartarlo).
  Future<String> finalizarYEntregar() async {
    _detencionManual = true;
    final texto = _textoActualCombinado();
    await detener();
    _entregarSiCorresponde(texto);
    return texto;
  }

  Future<void> detener() async {
    _detencionManual = true;
    _cancelarTimers();
    try {
      if (_motor.isListening) await _motor.stop();
    } catch (_) {
      // Nada que detener.
    }
  }
}
