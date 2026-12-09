import 'package:flutter/material.dart';

/// Lógica pura de rompecabezas visual accesible por 2 toques (sin arrastre):
/// toca una pieza y luego otra para intercambiarlas de lugar hasta ordenar
/// toda la escena del 1 al N.
class PiezaRompecabezas {
  const PiezaRompecabezas({
    required this.id,
    required this.etiqueta,
    required this.icono,
    required this.color,
  });

  final int id;
  final String etiqueta;
  final IconData icono;
  final Color color;
}

class EscenaRompecabezas {
  const EscenaRompecabezas({
    required this.id,
    required this.titulo,
    required this.dificultad,
    required this.columnas,
    required this.piezas,
  });

  final String id;
  final String titulo;
  final String dificultad;
  final int columnas;
  final List<PiezaRompecabezas> piezas;
}

const List<EscenaRompecabezas> kEscenasRompecabezas = [
  EscenaRompecabezas(
    id: 'dia_2x2',
    titulo: 'Mi día',
    dificultad: '2×2 Fácil',
    columnas: 2,
    piezas: [
      PiezaRompecabezas(
        id: 0,
        etiqueta: 'Despertar',
        icono: Icons.wb_sunny_rounded,
        color: Color(0xFFD97706),
      ),
      PiezaRompecabezas(
        id: 1,
        etiqueta: 'Desayuno',
        icono: Icons.free_breakfast_rounded,
        color: Color(0xFFDC2626),
      ),
      PiezaRompecabezas(
        id: 2,
        etiqueta: 'Paseo',
        icono: Icons.park_rounded,
        color: Color(0xFF15803D),
      ),
      PiezaRompecabezas(
        id: 3,
        etiqueta: 'Dormir',
        icono: Icons.nights_stay_rounded,
        color: Color(0xFF1D4ED8),
      ),
    ],
  ),
  EscenaRompecabezas(
    id: 'viaje_2x2',
    titulo: 'Viaje y Hogar',
    dificultad: '2×2 Fácil',
    columnas: 2,
    piezas: [
      PiezaRompecabezas(
        id: 0,
        etiqueta: 'Casa',
        icono: Icons.home_rounded,
        color: Color(0xFF047857),
      ),
      PiezaRompecabezas(
        id: 1,
        etiqueta: 'Metro',
        icono: Icons.subway_rounded,
        color: Color(0xFFB91C1C),
      ),
      PiezaRompecabezas(
        id: 2,
        etiqueta: 'Taller',
        icono: Icons.school_rounded,
        color: Color(0xFF4F46E5),
      ),
      PiezaRompecabezas(
        id: 3,
        etiqueta: 'Meta',
        icono: Icons.emoji_events_rounded,
        color: Color(0xFFB45309),
      ),
    ],
  ),
  EscenaRompecabezas(
    id: 'rutina_3x3',
    titulo: 'Vida Sana',
    dificultad: '3×3 Medio',
    columnas: 3,
    piezas: [
      PiezaRompecabezas(
        id: 0,
        etiqueta: 'Sol',
        icono: Icons.wb_sunny_rounded,
        color: Color(0xFFD97706),
      ),
      PiezaRompecabezas(
        id: 1,
        etiqueta: 'Ducha',
        icono: Icons.shower_rounded,
        color: Color(0xFF0284C7),
      ),
      PiezaRompecabezas(
        id: 2,
        etiqueta: 'Dientes',
        icono: Icons.clean_hands_rounded,
        color: Color(0xFF0D9488),
      ),
      PiezaRompecabezas(
        id: 3,
        etiqueta: 'Agua',
        icono: Icons.water_drop_rounded,
        color: Color(0xFF1D4ED8),
      ),
      PiezaRompecabezas(
        id: 4,
        etiqueta: 'Fruta',
        icono: Icons.apple_rounded,
        color: Color(0xFFDC2626),
      ),
      PiezaRompecabezas(
        id: 5,
        etiqueta: 'Caminar',
        icono: Icons.directions_walk_rounded,
        color: Color(0xFF15803D),
      ),
      PiezaRompecabezas(
        id: 6,
        etiqueta: 'Música',
        icono: Icons.music_note_rounded,
        color: Color(0xFF7C3AED),
      ),
      PiezaRompecabezas(
        id: 7,
        etiqueta: 'Amigos',
        icono: Icons.groups_rounded,
        color: Color(0xFFEA580C),
      ),
      PiezaRompecabezas(
        id: 8,
        etiqueta: 'Descanso',
        icono: Icons.bedtime_rounded,
        color: Color(0xFF334155),
      ),
    ],
  ),
];

class EstadoRompecabezas {
  EstadoRompecabezas(this.escena, {int semilla = 0})
      : _orden = List<PiezaRompecabezas>.from(escena.piezas) {
    mezclar(semilla: semilla);
  }

  final EscenaRompecabezas escena;
  List<PiezaRompecabezas> _orden;
  int? posicionSeleccionada;
  int movimientos = 0;

  List<PiezaRompecabezas> get orden => List.unmodifiable(_orden);

  int get piezasEnSuLugar {
    var count = 0;
    for (var i = 0; i < _orden.length; i++) {
      if (_orden[i].id == i) count++;
    }
    return count;
  }

  bool get resuelto => piezasEnSuLugar == _orden.length;

  /// Mezcla las piezas con rotaciones e intercambios determinísticos asegurando
  /// que nunca quede ya resuelto al empezar.
  void mezclar({int semilla = 0}) {
    _orden = List<PiezaRompecabezas>.from(escena.piezas);
    posicionSeleccionada = null;
    movimientos = 0;
    final n = _orden.length;
    if (n < 2) return;
    final rot = (semilla % (n - 1)) + 1;
    _orden = [
      ..._orden.skip(rot),
      ..._orden.take(rot),
    ];
    for (var i = 0; i < n - 1; i++) {
      final j = (i * 3 + 1 + semilla) % n;
      final tmp = _orden[i];
      _orden[i] = _orden[j];
      _orden[j] = tmp;
    }
    if (resuelto) {
      final tmp = _orden[0];
      _orden[0] = _orden[1];
      _orden[1] = tmp;
    }
  }

  /// Primer toque selecciona una casilla; segundo toque en otra casilla las
  /// intercambia. Devuelve `true` si completó un intercambio.
  bool tocarPosicion(int pos) {
    if (pos < 0 || pos >= _orden.length || resuelto) return false;
    final sel = posicionSeleccionada;
    if (sel == null) {
      posicionSeleccionada = pos;
      return false;
    }
    if (sel == pos) {
      posicionSeleccionada = null;
      return false;
    }
    final tmp = _orden[sel];
    _orden[sel] = _orden[pos];
    _orden[pos] = tmp;
    posicionSeleccionada = null;
    movimientos++;
    return true;
  }

  /// Devuelve el primer par de casillas `(origen, destino)` que acerca el tablero
  /// a la solución.
  ({int origen, int destino})? obtenerPista() {
    for (var destino = 0; destino < _orden.length; destino++) {
      if (_orden[destino].id != destino) {
        final origen = _orden.indexWhere((p) => p.id == destino);
        if (origen >= 0) {
          return (origen: origen, destino: destino);
        }
      }
    }
    return null;
  }
}
