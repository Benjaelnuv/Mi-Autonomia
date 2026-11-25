import '../app/app_state.dart';
import '../validaciones.dart';

enum ResultadoCambioPin { exitoso, noCoincide, formatoInvalido, actualIncorrecto }

/// Validación y cambio del PIN, independiente de la interfaz.
class ControladorConfiguracion {
  const ControladorConfiguracion(this.state);

  final EstadoAplicacion state;

  ResultadoCambioPin changePin({
    required String current,
    required String next,
    required String confirmation,
  }) {
    if (next != confirmation) return ResultadoCambioPin.noCoincide;
    // Solo 4 dígitos: " 123" o "-123" pasaban con int.tryParse y dejaban a la
    // persona sin poder entrar (el teclado de bloqueo solo tiene 0-9).
    if (!pinValido(next)) {
      return ResultadoCambioPin.formatoInvalido;
    }
    return state.changePin(current, next)
        ? ResultadoCambioPin.exitoso
        : ResultadoCambioPin.actualIncorrecto;
  }

  /// Permite crear un PIN desde cero cuando no estaba habilitado.
  ResultadoCambioPin createPin({
    required String next,
    required String confirmation,
  }) {
    if (next != confirmation) return ResultadoCambioPin.noCoincide;
    if (!pinValido(next)) return ResultadoCambioPin.formatoInvalido;
    return state.crearPin(next)
        ? ResultadoCambioPin.exitoso
        : ResultadoCambioPin.formatoInvalido;
  }
}
