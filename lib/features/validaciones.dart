/// Validaciones de entrada compartidas por las pantallas.
///
/// Dart puro (sin Flutter) para poder cubrirlas con tests simples.
library;

/// Duración máxima de un evento: el calendario muestra eventos de un solo día.
const duracionMaximaEvento = Duration(hours: 23, minutes: 59);

/// Resultado de validar la duración escrita en "Duración personalizada".
typedef ResultadoDuracion = ({Duration? duracion, String? error});

/// Valida las horas y minutos escritos por la persona.
///
/// Acepta solo dígitos (sin signos, espacios ni decimales), minutos entre 0 y
/// 59 y un total entre 1 minuto y [duracionMaximaEvento].
ResultadoDuracion validarDuracion(String horasTexto, String minutosTexto) {
  final soloDigitos = RegExp(r'^[0-9]{1,2}$');
  final h = horasTexto.trim().isEmpty ? '0' : horasTexto.trim();
  final m = minutosTexto.trim().isEmpty ? '0' : minutosTexto.trim();
  if (!soloDigitos.hasMatch(h) || !soloDigitos.hasMatch(m)) {
    return (duracion: null, error: 'Escribe solo números.');
  }
  final horas = int.parse(h);
  final minutos = int.parse(m);
  if (minutos > 59) {
    return (duracion: null, error: 'Los minutos van de 0 a 59.');
  }
  final total = Duration(hours: horas, minutes: minutos);
  if (total == Duration.zero) {
    return (duracion: null, error: 'La duración debe ser mayor que cero.');
  }
  if (total > duracionMaximaEvento) {
    return (
      duracion: null,
      error: 'Un evento puede durar como máximo 23 horas y 59 minutos.',
    );
  }
  return (duracion: total, error: null);
}

/// Un PIN válido son exactamente 4 dígitos 0-9 (lo único que se puede
/// marcar en el teclado de la pantalla de bloqueo).
bool pinValido(String pin) => RegExp(r'^[0-9]{4}$').hasMatch(pin);

/// Máximo de dígitos en los campos de dinero: $999.999.999.
const maxDigitosMonto = 9;

/// Formatea una cadena de dígitos con separador de miles chileno (`.`):
/// `"20000"` -> `"20.000"`, `"1250000"` -> `"1.250.000"`.
/// Conserva como máximo [maxDigitosMonto] dígitos.
String formatearMontoMiles(String texto) {
  var digitos = texto.replaceAll(RegExp(r'[^0-9]'), '');
  if (digitos.isEmpty) return '';
  digitos = digitos.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (digitos.length > maxDigitosMonto) {
    digitos = digitos.substring(0, maxDigitosMonto);
  }
  final buffer = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    final restantes = digitos.length - i;
    if (i > 0 && restantes % 3 == 0) buffer.write('.');
    buffer.write(digitos[i]);
  }
  return buffer.toString();
}

/// Convierte el texto de un campo de dinero en un monto, o `null` si no es un
/// número entero positivo de hasta [maxDigitosMonto] dígitos.
/// Acepta tanto dígitos seguidos (`1500`) como miles con punto (`1.500`).
int? montoDesdeTexto(String texto) {
  final t = texto.trim();
  final plano = RegExp('^[0-9]{1,$maxDigitosMonto}\$').hasMatch(t);
  final conMiles = RegExp(r'^[0-9]{1,3}(\.[0-9]{3}){1,2}$').hasMatch(t);
  if (!plano && !conMiles) return null;
  final digitos = t.replaceAll('.', '');
  if (digitos.length > maxDigitosMonto) return null;
  final valor = int.parse(digitos);
  return valor > 0 ? valor : null;
}

/// Clase utilitaria para validaciones y formateo de texto de entrada.
abstract final class Validaciones {
  /// Limpia una cadena dejando solo dígitos numéricos.
  static String limpiarNumero(String texto) =>
      texto.replaceAll(RegExp(r'[^0-9]'), '');
}

/// Inicio de la semana (lunes 00:00) que contiene [dia]. Suma días por
/// calendario y no por horas, para no fallar con el cambio de horario.
DateTime inicioSemana(DateTime dia) =>
    DateTime(dia.year, dia.month, dia.day - dia.weekday + 1);

/// `true` si [fecha] cae en la semana que empieza en [lunes].
bool enSemana(DateTime fecha, DateTime lunes) {
  final siguienteLunes = DateTime(lunes.year, lunes.month, lunes.day + 7);
  final f = DateTime(fecha.year, fecha.month, fecha.day);
  return !f.isBefore(lunes) && f.isBefore(siguienteLunes);
}

/// Fecha inicial válida para un selector de fechas que no permite días
/// pasados: si la guardada ya pasó, se propone hoy.
DateTime fechaInicialNoPasada(DateTime? guardada, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  if (guardada == null) return hoy;
  final g = DateTime(guardada.year, guardada.month, guardada.day);
  return g.isBefore(hoy) ? hoy : g;
}
