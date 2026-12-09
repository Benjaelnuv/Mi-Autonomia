/// Lógica pura del juego "Camino de números" (estilo Zip de LinkedIn):
/// recorre todas las casillas de la cuadrícula en un solo trazo continuo,
/// conectando los números del 1 hasta N en orden, sin pasar dos veces por
/// la misma casilla y tocando paso a paso (sin arrastre obligatorio).
library;

class NivelCaminoNumeros {
  const NivelCaminoNumeros({
    required this.id,
    required this.nombre,
    required this.dificultad,
    required this.tamano,
    required this.puntosControl,
    required this.solucion,
  });

  final String id;
  final String nombre;
  final String dificultad;
  final int tamano;

  /// Mapa `indiceCelda -> numero` (`1..N`).
  final Map<int, int> puntosControl;

  /// Camino hamiltoniano completo que resuelve el tablero paso a paso.
  final List<int> solucion;

  int get totalCeldas => tamano * tamano;

  int get numeroMaximo {
    var maxN = 1;
    for (final v in puntosControl.values) {
      if (v > maxN) maxN = v;
    }
    return maxN;
  }

  int get celdaInicio => puntosControl.entries.firstWhere((e) => e.value == 1).key;
}

const List<NivelCaminoNumeros> kNivelesCaminoNumeros = [
  NivelCaminoNumeros(
    id: 'facil_1',
    nombre: 'Fácil 1',
    dificultad: '3×3',
    tamano: 3,
    puntosControl: {0: 1, 5: 2, 3: 3, 8: 4},
    solucion: [0, 1, 2, 5, 4, 3, 6, 7, 8],
  ),
  NivelCaminoNumeros(
    id: 'facil_2',
    nombre: 'Fácil 2',
    dificultad: '3×3',
    tamano: 3,
    puntosControl: {6: 1, 0: 2, 8: 3, 4: 4},
    solucion: [6, 3, 0, 1, 2, 5, 8, 7, 4],
  ),
  NivelCaminoNumeros(
    id: 'medio_1',
    nombre: 'Medio 1',
    dificultad: '4×4',
    tamano: 4,
    puntosControl: {0: 1, 3: 2, 4: 3, 11: 4, 12: 5},
    solucion: [0, 1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11, 15, 14, 13, 12],
  ),
  NivelCaminoNumeros(
    id: 'medio_2',
    nombre: 'Medio 2',
    dificultad: '4×4',
    tamano: 4,
    puntosControl: {12: 1, 1: 2, 14: 3, 2: 4, 15: 5},
    solucion: [12, 8, 4, 0, 1, 5, 9, 13, 14, 10, 6, 2, 3, 7, 11, 15],
  ),
  NivelCaminoNumeros(
    id: 'desafio_1',
    nombre: 'Desafío 1',
    dificultad: '4×4',
    tamano: 4,
    puntosControl: {0: 1, 15: 2, 12: 3, 6: 4, 9: 5},
    solucion: [0, 1, 2, 3, 7, 11, 15, 14, 13, 12, 8, 4, 5, 6, 10, 9],
  ),
  NivelCaminoNumeros(
    id: 'desafio_2',
    nombre: 'Desafío 2',
    dificultad: '4×4',
    tamano: 4,
    puntosControl: {13: 1, 4: 2, 3: 3, 10: 4, 14: 5},
    solucion: [13, 12, 8, 9, 5, 4, 0, 1, 2, 3, 7, 6, 10, 11, 15, 14],
  ),
];

class EstadoCaminoNumeros {
  EstadoCaminoNumeros(this.nivel) : _camino = [nivel.celdaInicio];

  final NivelCaminoNumeros nivel;
  final List<int> _camino;
  String? ultimoAviso;

  List<int> get camino => List.unmodifiable(_camino);

  int get ultimaCelda => _camino.last;

  int get siguienteNumeroEsperado {
    var mayorVisto = 1;
    for (final c in _camino) {
      final n = nivel.puntosControl[c];
      if (n != null && n > mayorVisto) mayorVisto = n;
    }
    return mayorVisto + 1;
  }

  bool esAdyacente(int a, int b) {
    final n = nivel.tamano;
    final ra = a ~/ n;
    final ca = a % n;
    final rb = b ~/ n;
    final cb = b % n;
    return (ra - rb).abs() + (ca - cb).abs() == 1;
  }

  bool contiene(int celda) => _camino.contains(celda);

  bool puedeAvanzarA(int celda) {
    if (celda < 0 || celda >= nivel.totalCeldas) return false;
    if (contiene(celda)) return false;
    if (!esAdyacente(ultimaCelda, celda)) return false;
    final punto = nivel.puntosControl[celda];
    if (punto != null && punto != siguienteNumeroEsperado) {
      return false;
    }
    return true;
  }

  /// Toca una casilla para avanzar, o toca una casilla ya recorrida para
  /// retroceder hasta ella sin reiniciar todo.
  bool tocarCelda(int celda) {
    ultimoAviso = null;
    final idxExistente = _camino.indexOf(celda);
    if (idxExistente >= 0) {
      if (idxExistente == _camino.length - 1) return false;
      _camino.removeRange(idxExistente + 1, _camino.length);
      return true;
    }
    if (!esAdyacente(ultimaCelda, celda)) {
      ultimoAviso = 'Toca una casilla vecina (arriba, abajo o al lado).';
      return false;
    }
    final punto = nivel.puntosControl[celda];
    final esperado = siguienteNumeroEsperado;
    if (punto != null && punto != esperado) {
      ultimoAviso = 'Primero debes pasar por el número $esperado.';
      return false;
    }
    _camino.add(celda);
    return true;
  }

  bool deshacer() {
    ultimoAviso = null;
    if (_camino.length <= 1) return false;
    _camino.removeLast();
    return true;
  }

  void reiniciar() {
    ultimoAviso = null;
    _camino
      ..clear()
      ..add(nivel.celdaInicio);
  }

  bool get estaEnRutaSolucion {
    if (_camino.length > nivel.solucion.length) return false;
    for (var i = 0; i < _camino.length; i++) {
      if (_camino[i] != nivel.solucion[i]) return false;
    }
    return true;
  }

  /// Devuelve el siguiente paso sugerido si el camino va por buen rumbo, o
  /// `null` si se desvió (en cuyo caso conviene tocar "Deshacer").
  int? siguientePista() {
    if (resuelto) return null;
    if (!estaEnRutaSolucion) return null;
    return nivel.solucion[_camino.length];
  }

  bool get resuelto {
    if (_camino.length != nivel.totalCeldas) return false;
    if (_camino.toSet().length != nivel.totalCeldas) return false;
    var esperado = 1;
    for (final c in _camino) {
      final n = nivel.puntosControl[c];
      if (n != null) {
        if (n != esperado) return false;
        esperado++;
      }
    }
    return esperado - 1 == nivel.numeroMaximo;
  }
}
