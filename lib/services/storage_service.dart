import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Acceso centralizado a los datos persistidos en el dispositivo.
class StorageService {
  StorageService(this._preferences, {FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? FlutterSecureStorage();

  final SharedPreferences _preferences;
  final FlutterSecureStorage _secureStorage;

  static Future<StorageService> create() async {
    return StorageService(await SharedPreferences.getInstance());
  }

  String? getString(String key) => _preferences.getString(key);

  Future<bool> setString(String key, String value) =>
      _preferences.setString(key, value);

  Future<String?> getSecurePin() => _secureStorage.read(key: 'pin');

  Future<void> setSecurePin(String value) =>
      _secureStorage.write(key: 'pin', value: value);

  Future<void> removeSecurePin() => _secureStorage.delete(key: 'pin');

  bool? getBool(String key) => _preferences.getBool(key);

  Future<bool> setBool(String key, bool value) =>
      _preferences.setBool(key, value);

  int? getInt(String key) => _preferences.getInt(key);

  Future<bool> setInt(String key, int value) => _preferences.setInt(key, value);

  double? getDouble(String key) => _preferences.getDouble(key);

  Future<bool> setDouble(String key, double value) =>
      _preferences.setDouble(key, value);

  List<String> getStringList(String key) =>
      _preferences.getStringList(key) ?? const [];

  Future<bool> setStringList(String key, List<String> value) =>
      _preferences.setStringList(key, value);

  Map<String, dynamic>? getJson(String key) {
    final value = getString(key);
    if (value == null) return null;

    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException(
        'El valor guardado para "$key" no es un objeto JSON',
      );
    }
    return decoded;
  }

  Future<bool> setJson(String key, Map<String, dynamic> value) =>
      setString(key, jsonEncode(value));

  Future<bool> remove(String key) => _preferences.remove(key);

  Future<bool> clear() => _preferences.clear();

  /// Vuelve a leer el disco. Necesario cuando otro isolate (por ejemplo el
  /// botón "¡Sí, tomé agua!" de una notificación) escribió mientras la app
  /// estaba en segundo plano.
  Future<void> reload() => _preferences.reload();
}
