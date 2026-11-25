import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Coordina la tasa de refresco de pantalla (60 Hz y 120 Hz) con Android nativo
/// (`MainActivity.kt`), priorizando 120 Hz en paneles comerciales compatibles y
/// volviendo a 60 Hz cuando la persona activa "Reducir animaciones".
class DisplayRefreshService {
  DisplayRefreshService._();

  static final DisplayRefreshService instance = DisplayRefreshService._();

  static const MethodChannel _channel = MethodChannel('itsmylife/display');

  bool? _ultimoPreferirAlta;

  bool get _esAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Selecciona la frecuencia objetivo entre las tasas soportadas por el panel.
  /// - Con [preferirAltaFrecuencia] = `true`: prioriza la mayor tasa hasta 120 Hz
  ///   (120 Hz en teléfonos modernos, 90 Hz si es su tope, 60 Hz en paneles estándar).
  /// - Con [preferirAltaFrecuencia] = `false`: elige la tasa más cercana a 60 Hz.
  static double elegirFrecuenciaObjetivo(
    List<double> disponibles, {
    required bool preferirAltaFrecuencia,
  }) {
    if (disponibles.isEmpty) return 60.0;
    if (preferirAltaFrecuencia) {
      final hasta120 = [
        for (final hz in disponibles)
          if (hz <= 120.5) hz,
      ];
      final candidatos = hasta120.isNotEmpty ? hasta120 : disponibles;
      return candidatos.reduce((a, b) => a >= b ? a : b);
    }
    return disponibles.reduce(
      (a, b) => (a - 60.0).abs() <= (b - 60.0).abs() ? a : b,
    );
  }

  /// Aplica la configuración de refresco en Android. Evita llamadas redundantes
  /// si el estado no cambió y falla de forma segura fuera de Android o en tests.
  Future<double?> configurarFrecuencia({
    required bool preferirAltaFrecuencia,
  }) async {
    if (!_esAndroid) return null;
    if (_ultimoPreferirAlta == preferirAltaFrecuencia) return null;
    _ultimoPreferirAlta = preferirAltaFrecuencia;
    try {
      final res = await _channel.invokeMethod<num>('configurarFrecuencia', {
        'preferirAltaFrecuencia': preferirAltaFrecuencia,
      });
      return res?.toDouble();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
