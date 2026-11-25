import 'dart:collection';

import 'datos_opciones.dart';
import 'metro_lineas.dart';

/// Un tramo continuo en una misma línea del Metro de Santiago.
class TramoViajeMetro {
  const TramoViajeMetro({
    required this.linea,
    required this.desde,
    required this.hasta,
    required this.direccion,
    required this.estacionesIntermedias,
  });

  final LineaMetro linea;
  final String desde;
  final String hasta;
  final String direccion;
  final int estacionesIntermedias;

  String get textoLecturaFacil {
    final paradas = estacionesIntermedias == 1
        ? '1 estación'
        : '$estacionesIntermedias estaciones';
    return 'Sube en ${linea.nombre} (dirección $direccion) en $desde. '
        'Viaja $paradas y baja en $hasta.';
  }
}

/// Ruta completa paso a paso entre dos estaciones del Metro de Santiago.
class RutaViajeMetro {
  const RutaViajeMetro({
    required this.origen,
    required this.destino,
    required this.tramos,
  });

  final String origen;
  final String destino;
  final List<TramoViajeMetro> tramos;

  int get totalEstaciones =>
      tramos.fold<int>(0, (acc, t) => acc + t.estacionesIntermedias);

  int get totalCombinaciones => tramos.length > 1 ? tramos.length - 1 : 0;

  /// Texto hablado completo en Lectura Fácil para TTS.
  String get resumenHablado {
    if (tramos.isEmpty) {
      return 'Ya estás en la estación $destino.';
    }
    final partes = <String>[
      'Ruta desde $origen hasta $destino.',
      for (var i = 0; i < tramos.length; i++)
        i == 0
            ? 'Paso 1: ${tramos[i].textoLecturaFacil}'
            : 'Paso ${i + 1}: Combina a ${tramos[i].linea.nombre} '
                  '(dirección ${tramos[i].direccion}). '
                  'Viaja ${tramos[i].estacionesIntermedias == 1 ? "1 estación" : "${tramos[i].estacionesIntermedias} estaciones"} '
                  'y baja en ${tramos[i].hasta}.',
    ];
    return partes.join(' ');
  }
}

/// Catálogo único de todas las estaciones del Metro (sin duplicados, ordenadas).
List<String> todasLasEstacionesMetro() {
  final vistas = <String, String>{};
  for (final g in gruposOpciones) {
    if (!g.id.startsWith('metro_')) continue;
    for (final o in g.opciones) {
      final clave = _normalizar(o.titulo);
      vistas.putIfAbsent(clave, () => o.titulo);
    }
  }
  final lista = vistas.values.toList()
    ..sort((a, b) => _normalizar(a).compareTo(_normalizar(b)));
  return lista;
}

/// Calcula la ruta con menor cantidad de combinaciones y estaciones entre
/// [origen] y [destino] usando los datos reales de `gruposOpciones`.
RutaViajeMetro? calcularRutaMetro(String origen, String destino) {
  final claveOrigen = _normalizar(origen);
  final claveDestino = _normalizar(destino);
  if (claveOrigen.isEmpty || claveDestino.isEmpty) return null;

  // Mapa: grupoId -> lista ordenada de estaciones.
  final lineas = <String, List<String>>{};
  final nombresCanonicos = <String, String>{};
  for (final g in gruposOpciones) {
    if (!g.id.startsWith('metro_')) continue;
    final estaciones = [for (final o in g.opciones) o.titulo];
    lineas[g.id] = estaciones;
    for (final e in estaciones) {
      nombresCanonicos.putIfAbsent(_normalizar(e), () => e);
    }
  }

  final nombreOrigen = nombresCanonicos[claveOrigen];
  final nombreDestino = nombresCanonicos[claveDestino];
  if (nombreOrigen == null || nombreDestino == null) return null;
  if (claveOrigen == claveDestino) {
    return RutaViajeMetro(
      origen: nombreOrigen,
      destino: nombreDestino,
      tramos: const [],
    );
  }

  // Grafo de nodos (lineaId, indice) con Dijkstra ligero:
  // avanzar 1 estación = costo 1; combinar a otra línea = costo 6 (prefiere menos transbordos).
  final dist = <String, int>{};
  final prev = <String, _PasoGrafo>{};
  final cola = Queue<({String lineaId, int idx, int costo})>();

  String idNodo(String l, int i) => '$l:$i';

  // Índice inverso: claveEstacion -> lista de (lineaId, idx).
  final ocurrencias = <String, List<({String lineaId, int idx})>>{};
  for (final e in lineas.entries) {
    for (var i = 0; i < e.value.length; i++) {
      final k = _normalizar(e.value[i]);
      (ocurrencias[k] ??= []).add((lineaId: e.key, idx: i));
    }
  }

  for (final o in ocurrencias[claveOrigen] ?? const <({String lineaId, int idx})>[]) {
    final k = idNodo(o.lineaId, o.idx);
    dist[k] = 0;
    cola.add((lineaId: o.lineaId, idx: o.idx, costo: 0));
  }

  String? mejorDestino;
  var mejorCosto = 1 << 30;

  while (cola.isNotEmpty) {
    // Extraer el menor costo (grafo pequeño ~140 nodos: rápido y sin dependencias).
    var bestItem = cola.first;
    for (final item in cola) {
      if (item.costo < bestItem.costo) bestItem = item;
    }
    cola.remove(bestItem);

    final actualKey = idNodo(bestItem.lineaId, bestItem.idx);
    if (bestItem.costo > (dist[actualKey] ?? (1 << 30))) continue;

    final estaciones = lineas[bestItem.lineaId]!;
    final claveActual = _normalizar(estaciones[bestItem.idx]);
    if (claveActual == claveDestino && bestItem.costo < mejorCosto) {
      mejorCosto = bestItem.costo;
      mejorDestino = actualKey;
    }

    // Vecinos en la misma línea.
    for (final delta in const [-1, 1]) {
      final nextIdx = bestItem.idx + delta;
      if (nextIdx < 0 || nextIdx >= estaciones.length) continue;
      final nextKey = idNodo(bestItem.lineaId, nextIdx);
      final nuevoCosto = bestItem.costo + 1;
      if (nuevoCosto < (dist[nextKey] ?? (1 << 30))) {
        dist[nextKey] = nuevoCosto;
        prev[nextKey] = _PasoGrafo(
          desdeKey: actualKey,
          lineaId: bestItem.lineaId,
          desdeIdx: bestItem.idx,
          hastaIdx: nextIdx,
          esCombinacion: false,
        );
        cola.add((lineaId: bestItem.lineaId, idx: nextIdx, costo: nuevoCosto));
      }
    }

    // Combinaciones a otras líneas en la misma estación.
    // Penalización de 15 estaciones para priorizar rutas con menos combinaciones
    // (menor carga cognitiva al viajar solo).
    for (final otra in ocurrencias[claveActual] ?? const <({String lineaId, int idx})>[]) {
      if (otra.lineaId == bestItem.lineaId) continue;
      final nextKey = idNodo(otra.lineaId, otra.idx);
      final nuevoCosto = bestItem.costo + 15;
      if (nuevoCosto < (dist[nextKey] ?? (1 << 30))) {
        dist[nextKey] = nuevoCosto;
        prev[nextKey] = _PasoGrafo(
          desdeKey: actualKey,
          lineaId: otra.lineaId,
          desdeIdx: bestItem.idx,
          hastaIdx: otra.idx,
          esCombinacion: true,
        );
        cola.add((lineaId: otra.lineaId, idx: otra.idx, costo: nuevoCosto));
      }
    }
  }

  if (mejorDestino == null) return null;

  // Reconstruir secuencia de pasos y agrupar por línea continua.
  final pasos = <_PasoGrafo>[];
  var cursor = mejorDestino;
  while (prev.containsKey(cursor)) {
    final p = prev[cursor]!;
    pasos.add(p);
    cursor = p.desdeKey;
  }
  final ordenados = pasos.reversed.toList();

  final tramos = <TramoViajeMetro>[];
  String? lineaActual;
  int? inicioIdx;
  int? finIdx;

  void cerrarTramo() {
    final lId = lineaActual;
    final iIdx = inicioIdx;
    final fIdx = finIdx;
    if (lId == null || iIdx == null || fIdx == null) return;
    if (iIdx == fIdx) return;
    final linea = lineaMetroDeGrupo(lId);
    final estaciones = lineas[lId];
    if (linea == null || estaciones == null) return;
    final direccion = fIdx > iIdx ? estaciones.last : estaciones.first;
    tramos.add(
      TramoViajeMetro(
        linea: linea,
        desde: estaciones[iIdx],
        hasta: estaciones[fIdx],
        direccion: direccion,
        estacionesIntermedias: (fIdx - iIdx).abs(),
      ),
    );
  }

  for (final paso in ordenados) {
    if (paso.esCombinacion) {
      cerrarTramo();
      lineaActual = null;
      inicioIdx = null;
      finIdx = null;
      continue;
    }
    if (lineaActual != paso.lineaId) {
      cerrarTramo();
      lineaActual = paso.lineaId;
      inicioIdx = paso.desdeIdx;
      finIdx = paso.hastaIdx;
    } else {
      finIdx = paso.hastaIdx;
    }
  }
  cerrarTramo();

  return RutaViajeMetro(
    origen: nombreOrigen,
    destino: nombreDestino,
    tramos: tramos,
  );
}

class _PasoGrafo {
  const _PasoGrafo({
    required this.desdeKey,
    required this.lineaId,
    required this.desdeIdx,
    required this.hastaIdx,
    required this.esCombinacion,
  });

  final String desdeKey;
  final String lineaId;
  final int desdeIdx;
  final int hastaIdx;
  final bool esCombinacion;
}

String _normalizar(String s) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñ';
  const sin = 'aaaaeeeeiiiioooouuuun';
  var r = s.toLowerCase().trim();
  for (var i = 0; i < con.length; i++) {
    r = r.replaceAll(con[i], sin[i]);
  }
  return r;
}
