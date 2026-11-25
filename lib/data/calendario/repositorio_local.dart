import 'dart:convert';

import '../../services/storage_service.dart';
import 'modelos_calendario.dart';
import 'repositorio_calendario.dart';

/// Guarda turnos y eventos en el teléfono (SharedPreferences).
/// Funciona sin internet y es la opción por defecto.
class RepositorioCalendarioLocal implements RepositorioCalendario {
  RepositorioCalendarioLocal(this._storage) {
    _eventos = _leer(_claveEventos, EventoCalendario.fromJson);
    _turnos = _leer(_claveTurnos, TurnoCalendario.fromJson);
  }

  /// Sin almacenamiento (útil para tests): todo queda en memoria.
  RepositorioCalendarioLocal.enMemoria() : _storage = null {
    _eventos = [];
    _turnos = [];
  }

  static const _claveEventos = 'calendario_eventos';
  static const _claveTurnos = 'calendario_turnos';

  final StorageService? _storage;
  late final List<EventoCalendario> _eventos;
  late final List<TurnoCalendario> _turnos;

  @override
  String get nombre => 'Teléfono';

  List<T> _leer<T>(
    String clave,
    T Function(Map<String, dynamic>, {OrigenDato origen}) desdeJson,
  ) {
    final texto = _storage?.getString(clave);
    if (texto == null) return [];
    try {
      final lista = jsonDecode(texto) as List<dynamic>;
      return [
        for (final item in lista)
          desdeJson(item as Map<String, dynamic>, origen: OrigenDato.local),
      ];
    } on Object {
      // Datos dañados: se parte de cero en vez de cerrar la app.
      return [];
    }
  }

  Future<void> _guardarEventos() async => _storage?.setString(
    _claveEventos,
    jsonEncode([for (final e in _eventos) e.toLocalJson()]),
  );

  Future<void> _guardarTurnos() async => _storage?.setString(
    _claveTurnos,
    jsonEncode([for (final t in _turnos) t.toLocalJson()]),
  );

  @override
  Future<List<EventoCalendario>> obtenerEventos(
    DateTime desde,
    DateTime hasta,
  ) async => _eventos.where((e) => fechaEnRango(e.date, desde, hasta)).toList();

  @override
  Future<List<TurnoCalendario>> obtenerTurnos(
    DateTime desde,
    DateTime hasta,
  ) async => _turnos.where((t) => fechaEnRango(t.date, desde, hasta)).toList();

  /// Todo lo guardado (para cargar el calendario al abrir la app).
  List<EventoCalendario> get todosLosEventos => List.unmodifiable(_eventos);
  List<TurnoCalendario> get todosLosTurnos => List.unmodifiable(_turnos);

  @override
  Future<EventoCalendario> guardarEvento(EventoCalendario evento) async {
    _eventos
      ..removeWhere((e) => e.id == evento.id)
      ..add(evento);
    await _guardarEventos();
    return evento;
  }

  @override
  Future<void> eliminarEvento(String id) async {
    _eventos.removeWhere((e) => e.id == id);
    await _guardarEventos();
  }

  @override
  Future<TurnoCalendario> guardarTurno(TurnoCalendario turno) async {
    _turnos
      ..removeWhere((t) => t.id == turno.id)
      ..add(turno);
    await _guardarTurnos();
    return turno;
  }

  @override
  Future<void> eliminarTurno(String id) async {
    _turnos.removeWhere((t) => t.id == id);
    await _guardarTurnos();
  }
}
