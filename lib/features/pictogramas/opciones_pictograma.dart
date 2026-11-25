import 'dart:convert';

import '../../services/storage_service.dart';

/// Voz inyectable: recibe la frase y la lee. En pruebas se reemplaza.
typedef Hablador = Future<void> Function(String frase);

/// Pictogramas de emergencia: hablan al instante, nunca en dos pasos.
const Set<String> kPictogramasEmergencia = {
  'necesito_ayuda',
  'seguridad_digital',
  'dolor_cabeza',
  'ir_a_casa',
};

/// Largo máximo de una opción que agrega la persona.
const int kMaxLargoOpcion = 30;

/// Clave de StorageService donde se guardan las opciones propias.
const String kClaveOpcionesPictogramas = 'opcionesPictogramas';

class OpcionPictograma {
  const OpcionPictograma({
    required this.id,
    required this.titulo,
    this.esPersonalizada = false,
  });

  final String id;
  final String titulo;

  /// `true` si la agregó la persona (solo esas se pueden quitar).
  final bool esPersonalizada;
}

/// Un pictograma "padre" que abre opciones (por ejemplo, las estaciones de
/// una línea). La frase se arma reemplazando `{opcion}`.
class GrupoOpciones {
  const GrupoOpciones({
    required this.id,
    required this.pictogramaPadreId,
    required this.titulo,
    required this.plantillaFrase,
    required this.opciones,
  });

  final String id;
  final String pictogramaPadreId;

  /// Texto de la ficha de la barra de frase, por ejemplo "Línea 1".
  final String titulo;
  final String plantillaFrase;
  final List<OpcionPictograma> opciones;

  String fraseCon(OpcionPictograma opcion) => plantillaFrase
      .replaceAll('{opcion}', opcion.titulo)
      // "la estación Estación Central" → "la Estación Central".
      .replaceAll('estación Estación ', 'Estación ');
}

String _normalizar(String s) => s.trim().toLowerCase();

/// Revisa el texto de una opción nueva. Devuelve el mensaje de error o
/// `null` si se puede agregar.
String? validarOpcionNueva(String texto, List<OpcionPictograma> existentes) {
  final limpio = texto.trim();
  if (limpio.isEmpty) return 'Escribe una opción.';
  if (limpio.length > kMaxLargoOpcion) {
    return 'Usa $kMaxLargoOpcion letras o menos.';
  }
  final buscado = _normalizar(limpio);
  if (existentes.any((o) => _normalizar(o.titulo) == buscado)) {
    return 'Esa opción ya está en la lista.';
  }
  return null;
}

/// Opciones propias guardadas en el teléfono (sin Firestore).
/// Formato: `{"<grupoId>": ["texto", ...]}`. Si el JSON está dañado, se
/// ignora y el resto de la pantalla sigue funcionando.
class AlmacenOpcionesPersonalizadas {
  AlmacenOpcionesPersonalizadas(this._storage);

  final StorageService? _storage;

  Map<String, List<String>> _leer() {
    final crudo = _storage?.getString(kClaveOpcionesPictogramas);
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

  List<OpcionPictograma> de(String grupoId) => [
    for (final t in _leer()[grupoId] ?? const <String>[])
      OpcionPictograma(
        id: '$grupoId:propia:${_normalizar(t)}',
        titulo: t,
        esPersonalizada: true,
      ),
  ];

  Future<void> _guardar(Map<String, List<String>> datos) async {
    try {
      await _storage?.setString(kClaveOpcionesPictogramas, jsonEncode(datos));
    } catch (_) {
      // Sin almacenamiento, la opción vale solo mientras la pantalla esté abierta.
    }
  }

  Future<void> agregar(String grupoId, String texto) async {
    final datos = _leer();
    (datos[grupoId] ??= []).add(texto.trim());
    await _guardar(datos);
  }

  Future<void> quitar(String grupoId, String texto) async {
    final datos = _leer();
    datos[grupoId]?.removeWhere((t) => _normalizar(t) == _normalizar(texto));
    await _guardar(datos);
  }
}
