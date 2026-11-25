import 'modelos_calendario.dart';

/// Contrato para leer y guardar turnos y eventos del calendario.
///
/// Hay dos implementaciones:
///   * [RepositorioCalendarioLocal]  → guarda en el teléfono (siempre activo).
///   * [RepositorioCalendarioRemoto] → base de datos (se activa al configurar
///     `configuracion_bd.dart`).
///
/// Para usar otra base de datos (Firebase, MySQL con una API propia, etc.)
/// basta con crear una clase nueva que implemente esta interfaz y devolverla
/// en `crearRepositorioRemoto()` de `configuracion_bd.dart`.
abstract interface class RepositorioCalendario {
  /// Nombre que se muestra a la persona ("Teléfono", "Base de datos").
  String get nombre;

  Future<List<EventoCalendario>> obtenerEventos(DateTime desde, DateTime hasta);

  Future<List<TurnoCalendario>> obtenerTurnos(DateTime desde, DateTime hasta);

  /// Devuelve el evento guardado (la base de datos puede asignarle un id).
  Future<EventoCalendario> guardarEvento(EventoCalendario evento);

  Future<void> eliminarEvento(String id);

  Future<TurnoCalendario> guardarTurno(TurnoCalendario turno);

  Future<void> eliminarTurno(String id);
}

/// Error al hablar con la base de datos (sin internet, credenciales, etc.).
class ErrorBaseDatos implements Exception {
  ErrorBaseDatos(this.mensaje);
  final String mensaje;

  @override
  String toString() => 'ErrorBaseDatos: $mensaje';
}

/// `true` si [fecha] está entre [desde] y [hasta] (ambos incluidos).
bool fechaEnRango(DateTime fecha, DateTime desde, DateTime hasta) {
  final f = DateTime(fecha.year, fecha.month, fecha.day);
  final a = DateTime(desde.year, desde.month, desde.day);
  final b = DateTime(hasta.year, hasta.month, hasta.day);
  return !f.isBefore(a) && !f.isAfter(b);
}
