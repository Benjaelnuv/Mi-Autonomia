import 'package:flutter/material.dart';

import '../../core/theme.dart' show kBlue;
import 'catalogo_pictogramas.dart';
import 'datos_opciones.dart';
import 'opciones_pictograma.dart';

/// Texto oscuro accesible para fondos claros (por ejemplo el amarillo de L2).
const Color kTextoOscuroAccesible = Color(0xFF111827);

/// Elige blanco o negro carbón según cuál tenga más contraste (WCAG) sobre
/// [fondo]. Así cada línea queda con el mejor contraste posible.
Color contrasteSobre(Color fondo) {
  final l = fondo.computeLuminance();
  final conBlanco = 1.05 / (l + 0.05);
  final conOscuro =
      (l + 0.05) / (kTextoOscuroAccesible.computeLuminance() + 0.05);
  return conBlanco >= conOscuro ? Colors.white : kTextoOscuroAccesible;
}

/// Una línea del Metro con su color oficial (el mismo de "Mis pictogramas").
class LineaMetro {
  const LineaMetro({
    required this.id,
    required this.nombre,
    required this.insignia,
    required this.color,
  });

  /// Coincide con `GrupoOpciones.id` y con el id del pictograma (`metro_l1`).
  final String id;

  /// "Línea 1".
  final String nombre;

  /// "L1", "L4A".
  final String insignia;
  final Color color;

  Color get colorTexto => contrasteSobre(color);
}

/// Línea de Metro del grupo [grupoId], o `null` si no es una línea.
/// Reutiliza el color y la insignia del catálogo de pictogramas.
LineaMetro? lineaMetroDeGrupo(String grupoId) {
  if (!grupoId.startsWith('metro_')) return null;
  for (final p in catalogoPictogramas) {
    if (p.id != grupoId) continue;
    return LineaMetro(
      id: p.id,
      nombre: grupoDePictograma(p.id)?.titulo ?? p.titulo,
      insignia: p.insignia ?? '',
      color: p.colorContraste,
    );
  }
  return null;
}

/// Color del pictograma padre de un grupo (para grupos que no son Metro).
Color colorDeGrupo(GrupoOpciones grupo) {
  for (final p in catalogoPictogramas) {
    if (p.id == grupo.pictogramaPadreId) return p.colorContraste;
  }
  return kBlue;
}

Map<String, Set<String>>? _lineasPorEstacion;

String _clave(String nombre) => nombre.trim().toLowerCase();

Map<String, Set<String>> _indiceCombinaciones() {
  final cache = _lineasPorEstacion;
  if (cache != null) return cache;
  final indice = <String, Set<String>>{};
  for (final g in gruposOpciones) {
    if (!g.id.startsWith('metro_')) continue;
    for (final o in g.opciones) {
      (indice[_clave(o.titulo)] ??= <String>{}).add(g.id);
    }
  }
  return _lineasPorEstacion = indice;
}

/// Otras líneas que paran en [estacion] (combinaciones), en orden de línea.
/// Se calcula con los mismos datos de las estaciones: no hay listas aparte.
List<LineaMetro> combinacionesDe(String grupoId, String estacion) {
  final ids = _indiceCombinaciones()[_clave(estacion)];
  if (ids == null) return const [];
  return [
    for (final g in gruposOpciones)
      if (g.id != grupoId && ids.contains(g.id)) ?lineaMetroDeGrupo(g.id),
  ];
}

/// Etiquetas de los 3 tramos de una línea.
const List<String> kEtiquetasZona = ['Inicio', 'Centro', 'Final'];

/// Índice de la primera estación de cada tramo (inicio, centro, final).
List<int> iniciosDeZona(int total) => [0, total ~/ 3, (total * 2) ~/ 3];
