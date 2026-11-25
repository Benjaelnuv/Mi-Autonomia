import 'dart:convert';

/// Tiempo máximo que esperamos una respuesta del asistente en cada intento.
const Duration kTiempoEsperaAsistente = Duration(seconds: 20);

/// Resultado de revisar lo que devolvió el servidor del asistente.
sealed class ResultadoValidacion {
  const ResultadoValidacion();
}

/// La respuesta trae texto que se puede mostrar a la persona.
final class RespuestaValida extends ResultadoValidacion {
  const RespuestaValida(this.texto);

  final String texto;
}

/// La respuesta no sirve para mostrarla. [motivo] es solo para el registro
/// técnico (debugPrint); nunca se muestra en pantalla.
final class RespuestaInvalida extends ResultadoValidacion {
  const RespuestaInvalida(this.motivo);

  final String motivo;
}

final RegExp _letraONumero = RegExp(r'[\p{L}\p{N}]', unicode: true);
final List<RegExp> _patronesDeTraza = [
  RegExp(r'^\s*#\d+\s', multiLine: true), // traza de Dart
  RegExp(r'^\s*at\s+\S+.*\(.*\)\s*$', multiLine: true), // traza de JS
  RegExp(r'\.(dart|js|mjs|ts):\d+'),
  RegExp(r'^\s*[A-Za-z]*(Exception|Error)\s*:'),
];

/// Decide si lo que devolvió el servidor se puede mostrar.
///
/// Acepta un `Map` con la clave `respuesta` (contrato actual del Worker) o un
/// `String` ya extraído. Es válida solo si hay texto, no queda vacía tras
/// `trim()` y no es solo puntuación. Nunca deja pasar "null", JSON crudo
/// ni trazas de error.
ResultadoValidacion validarRespuestaAsistente(dynamic cruda) {
  if (cruda == null) return const RespuestaInvalida('respuesta nula');

  var valor = cruda;
  if (valor is Map) {
    if (!valor.containsKey('respuesta')) {
      return const RespuestaInvalida('falta el campo "respuesta"');
    }
    valor = valor['respuesta'];
    if (valor == null) return const RespuestaInvalida('"respuesta" es nula');
  }
  if (valor is! String) {
    return const RespuestaInvalida('"respuesta" no es texto');
  }

  final texto = valor.trim();
  if (texto.isEmpty) return const RespuestaInvalida('texto vacío');
  if (!_letraONumero.hasMatch(texto)) {
    return const RespuestaInvalida('solo signos de puntuación');
  }

  final minusculas = texto.toLowerCase();
  if (minusculas == 'null' ||
      minusculas == 'undefined' ||
      minusculas == 'nan' ||
      minusculas == 'none') {
    return const RespuestaInvalida('valor técnico vacío');
  }

  if (texto.startsWith('{') || texto.startsWith('[')) {
    try {
      jsonDecode(texto);
      return const RespuestaInvalida('JSON sin procesar');
    } on FormatException {
      // No es JSON: se sigue revisando como texto normal.
    }
  }

  for (final patron in _patronesDeTraza) {
    if (patron.hasMatch(texto)) {
      return const RespuestaInvalida('parece una traza de error');
    }
  }

  return RespuestaValida(texto);
}

/// Tipos de falla que la persona puede ver.
enum TipoFallo { sinConexion, respuestaInvalida, tiempoAgotado }

/// Texto exacto que se muestra para cada falla.
String mensajeDeFallo(TipoFallo tipo) => switch (tipo) {
  TipoFallo.sinConexion =>
    'No tengo internet ahora. Revisa tu conexión e inténtalo de nuevo.',
  TipoFallo.respuestaInvalida =>
    'No pude responder esta vez. ¿Lo intentamos otra vez?',
  TipoFallo.tiempoAgotado => 'Estoy tardando mucho. Inténtalo de nuevo.',
};

/// Resultado final de una consulta al asistente.
sealed class ResultadoConsulta {
  const ResultadoConsulta();
}

final class ConsultaExitosa extends ResultadoConsulta {
  const ConsultaExitosa(this.texto);

  final String texto;
}

final class ConsultaFallida extends ResultadoConsulta {
  const ConsultaFallida(this.tipo);

  final TipoFallo tipo;
}
