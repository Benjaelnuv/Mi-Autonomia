import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Abre el selector nativo de contactos del teléfono en Android
/// (`ContactsContract.CommonDataKinds.Phone`) sin requerir permiso masivo
/// de lectura de toda la libreta.
class ContactosService {
  ContactosService._();

  static final ContactosService instance = ContactosService._();

  static const MethodChannel _channel = MethodChannel('itsmylife/contactos');

  bool get soportado =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<({String nombre, String telefono})?> elegirContactoTelefono() async {
    if (!soportado) return null;
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'elegirContacto',
      );
      if (res == null) return null;
      final telefono = (res['telefono'] ?? '').toString().trim();
      final nombre = (res['nombre'] ?? '').toString().trim();
      if (telefono.isEmpty) return null;
      return (nombre: nombre, telefono: telefono);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
