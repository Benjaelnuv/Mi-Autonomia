import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:url_launcher/url_launcher.dart';

/// Acciones de "Pedir ayuda": llamar, mandar SMS y subir el brillo para
/// mostrar la pantalla a otra persona en la calle.
///
/// Solo se usa dentro de "Pedir ayuda" (decisión del estándar SENADIS):
/// ninguna otra pantalla llama sola.
class SosHardwareService {
  SosHardwareService._();
  static final SosHardwareService instancia = SosHardwareService._();

  /// SAMU Chile. Se marca si no hay contacto de emergencia guardado.
  static const numeroEmergencia = '133';

  /// Acepta solo dígitos (3 a 15) con un "+" opcional al inicio.
  static String? numeroValido(String? numero) {
    final n = numero?.replaceAll(RegExp(r'[\s-]'), '') ?? '';
    return RegExp(r'^\+?[0-9]{3,15}$').hasMatch(n) ? n : null;
  }

  /// Abre el marcador con [numero] (o 133). Devuelve `false` si no se pudo.
  Future<bool> llamar(String? numero) async {
    HapticFeedback.heavyImpact();
    final destino = numeroValido(numero) ?? numeroEmergencia;
    return _abrir(Uri(scheme: 'tel', path: destino));
  }

  /// Abre la app de mensajes con un texto listo para enviar.
  Future<bool> enviarSms(String? numero, String mensaje) async {
    final destino = numeroValido(numero);
    if (destino == null) return false;
    // Se codifica a mano: con queryParameters los espacios saldrían como "+".
    return _abrir(
      Uri(
        scheme: 'sms',
        path: destino,
        query: 'body=${Uri.encodeComponent(mensaje)}',
      ),
    );
  }

  Future<bool> _abrir(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('SosHardwareService: $e');
      return false;
    }
  }

  /// Brillo al máximo mientras se muestra la tarjeta de ayuda.
  Future<void> brilloMaximo() async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(1.0);
    } catch (e) {
      debugPrint('SosHardwareService.brilloMaximo: $e');
    }
  }

  /// Devuelve el brillo al que tenía el sistema.
  Future<void> restaurarBrillo() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {
      // Nada que restaurar.
    }
  }
}
