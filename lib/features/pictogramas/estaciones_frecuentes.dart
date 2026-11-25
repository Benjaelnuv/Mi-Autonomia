import 'dart:convert';

import '../../services/storage_service.dart';

/// Clave de StorageService donde se guardan las estaciones frecuentes.
const String kClaveEstacionesFrecuentes = 'estacionesFrecuentes';

/// Máximo de frecuentes por línea: pocas y siempre a un toque.
const int kMaxFrecuentes = 4;

String _normalizar(String s) => s.trim().toLowerCase();

/// Estaciones frecuentes guardadas en el teléfono (sin Firestore).
/// Formato: `{"<grupoId>": ["Los Héroes", ...]}`. Si el JSON está dañado se
/// ignora y el resto de la pantalla sigue funcionando.
class AlmacenEstacionesFrecuentes {
  AlmacenEstacionesFrecuentes(this._storage);

  final StorageService? _storage;

  Map<String, List<String>> _leer() {
    final crudo = _storage?.getString(kClaveEstacionesFrecuentes);
    if (crudo == null) return {};
    try {
      final datos = jsonDecode(crudo);
      if (datos is! Map) return {};
      return {
        for (final e in datos.entries)
          if (e.key is String && e.value is List)
            e.key as String: [
              for (final t in e.value as List)
                if (t is String && t.trim().isNotEmpty) t.trim(),
            ],
      };
    } on FormatException {
      return {};
    }
  }

  List<String> de(String grupoId) =>
      List.unmodifiable(_leer()[grupoId] ?? const <String>[]);

  bool contiene(String grupoId, String titulo) =>
      de(grupoId).any((t) => _normalizar(t) == _normalizar(titulo));

  Future<void> _guardar(Map<String, List<String>> datos) async {
    try {
      await _storage?.setString(kClaveEstacionesFrecuentes, jsonEncode(datos));
    } catch (_) {
      // Sin almacenamiento, el cambio vale mientras la pantalla esté abierta.
    }
  }

  /// Fija o quita [titulo]. Devuelve `false` solo si no se pudo fijar
  /// porque ya hay [kMaxFrecuentes].
  Future<bool> alternar(String grupoId, String titulo) async {
    final datos = _leer();
    final lista = datos[grupoId] ??= [];
    final i = lista.indexWhere((t) => _normalizar(t) == _normalizar(titulo));
    if (i >= 0) {
      lista.removeAt(i);
    } else {
      if (lista.length >= kMaxFrecuentes) return false;
      lista.add(titulo.trim());
    }
    await _guardar(datos);
    return true;
  }
}
