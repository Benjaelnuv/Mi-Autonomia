/// Utilidades puras para detectar y presentar el cumpleaños del usuario en el
/// calendario y en la pantalla de Inicio (estándar SENADIS / Lectura Fácil).
library;

bool _esBisiesto(int anio) =>
    (anio % 4 == 0 && anio % 100 != 0) || (anio % 400 == 0);

/// Indica si [fecha] corresponde al cumpleaños según [nacimiento].
/// Para personas nacidas el 29 de febrero, en años no bisiestos se celebra el
/// 28 de febrero.
bool esCumpleanosEnFecha(DateTime? nacimiento, DateTime fecha) {
  if (nacimiento == null) return false;
  if (nacimiento.month == 2 &&
      nacimiento.day == 29 &&
      !_esBisiesto(fecha.year)) {
    return fecha.month == 2 && fecha.day == 28;
  }
  return nacimiento.month == fecha.month && nacimiento.day == fecha.day;
}

/// Calcula los años cumplidos en [fecha], o `null` si no aplica un rango válido.
int? edadEnFecha(DateTime? nacimiento, DateTime fecha) {
  if (nacimiento == null) return null;
  final edad = fecha.year - nacimiento.year;
  return edad >= 1 && edad <= 120 ? edad : null;
}

String? _limpiarNombre(String? nombre) {
  final limpio = nombre?.trim();
  if (limpio == null || limpio.isEmpty) return null;
  return limpio;
}

String tituloCumpleanos({String? nombre, bool esHoy = true}) {
  final nombreLimpio = _limpiarNombre(nombre);
  if (esHoy) {
    return nombreLimpio != null
        ? '¡Feliz cumpleaños, $nombreLimpio!'
        : '¡Feliz cumpleaños!';
  }
  return nombreLimpio != null
      ? 'Cumpleaños de $nombreLimpio'
      : '¡Tu cumpleaños!';
}

String mensajeCumpleanosMotivacional({
  String? nombre,
  int? edad,
  bool esHoy = true,
}) {
  if (esHoy) {
    if (edad != null) {
      return 'Hoy cumples $edad años. Cada paso que das con tu propia '
          'autonomía vale muchísimo. Disfruta este día a tu ritmo, celebra '
          'tus logros y siéntete orgulloso de todo lo que has avanzado.';
    }
    return 'Cada paso que das con tu propia autonomía vale muchísimo. Hoy es '
        'tu día para celebrar tus logros, disfrutar a tu ritmo y sentirte '
        'orgulloso de todo lo que has avanzado.';
  }
  if (edad != null) {
    return 'Ese día celebrarás tus $edad años de vida y autonomía. ¡Puedes '
        'anotar cómo te gustaría festejarlo!';
  }
  return 'Ese día celebras un nuevo año de vida y autonomía. ¡Puedes anotar '
      'cómo te gustaría festejarlo!';
}

String mensajeVozCumpleanos({String? nombre, int? edad, bool esHoy = true}) {
  final titulo = tituloCumpleanos(nombre: nombre, esHoy: esHoy);
  final mensaje = mensajeCumpleanosMotivacional(
    nombre: nombre,
    edad: edad,
    esHoy: esHoy,
  );
  return '$titulo $mensaje';
}
