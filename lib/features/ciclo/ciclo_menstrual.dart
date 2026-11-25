/// Cálculo del calendario de la regla, inspirado en la app Flo.
///
/// La persona solo anota UNA vez el día en que le llegó la regla. Con esas
/// fechas se calcula:
///   * cuánto dura su ciclo (promedio de sus últimos ciclos, o 28 días),
///   * qué días está con la regla (inicio + duración de la regla),
///   * cuándo le puede llegar la próxima (y las siguientes).
///
/// Es Dart puro (sin Flutter) para poder probarlo con tests simples.
library;

/// Situación del ciclo en un día concreto, para el mensaje principal.
sealed class EstadoCiclo {
  const EstadoCiclo();
}

/// Todavía no hay ninguna regla anotada.
class SinDatos extends EstadoCiclo {
  const SinDatos();
}

/// Hoy está con la regla. [dia] parte en 1.
class EnRegla extends EstadoCiclo {
  const EnRegla(this.dia);
  final int dia;
}

/// Faltan [dias] para la próxima regla (estimada para [fecha]).
class Faltan extends EstadoCiclo {
  const Faltan(this.dias, this.fecha);
  final int dias;
  final DateTime fecha;
}

/// La regla podría llegar hoy.
class LlegaHoy extends EstadoCiclo {
  const LlegaHoy();
}

/// La regla viene [dias] días más tarde de lo calculado.
class Atrasada extends EstadoCiclo {
  const Atrasada(this.dias);
  final int dias;
}

/// Se aproxima la etapa de ovulación en [dias] días.
class CercaDeOvulacion extends EstadoCiclo {
  const CercaDeOvulacion(this.dias, this.fecha);
  final int dias;
  final DateTime fecha;
}

/// Hoy está en la etapa de ovulación (fase de mayor energía y vitalidad).
class EnOvulacion extends EstadoCiclo {
  const EnOvulacion(this.fecha);
  final DateTime fecha;
}

class CicloMenstrual {
  CicloMenstrual({
    required Iterable<DateTime> inicios,
    this.duracionRegla = duracionReglaPorDefecto,
  }) : inicios = _normalizar(inicios);

  static const duracionCicloPorDefecto = 28;
  static const duracionReglaPorDefecto = 5;

  /// Ciclos más cortos o más largos que esto se consideran un error al anotar
  /// (o un ciclo poco común) y no se usan para el promedio.
  static const cicloMinimo = 21;
  static const cicloMaximo = 45;

  /// Cuántos ciclos recientes se promedian.
  static const ciclosParaPromedio = 6;

  /// Fechas de inicio anotadas, sin hora, ordenadas y sin repetir.
  final List<DateTime> inicios;
  final int duracionRegla;

  static List<DateTime> _normalizar(Iterable<DateTime> fechas) {
    final unicas = <DateTime>{for (final f in fechas) soloFecha(f)};
    return unicas.toList()..sort();
  }

  /// Quita la hora y deja la fecha a mediodía UTC (evita líos de horario de
  /// verano al sumar días).
  static DateTime soloFecha(DateTime f) => DateTime.utc(f.year, f.month, f.day);

  static DateTime sumarDias(DateTime f, int dias) =>
      DateTime.utc(f.year, f.month, f.day + dias);

  static int diasEntre(DateTime desde, DateTime hasta) =>
      soloFecha(hasta).difference(soloFecha(desde)).inDays;

  DateTime? get ultimoInicio => inicios.isEmpty ? null : inicios.last;

  /// Duración del ciclo: promedio de los últimos ciclos válidos (redondeado).
  int get duracionCiclo {
    final largos = <int>[];
    for (var i = 1; i < inicios.length; i++) {
      final d = diasEntre(inicios[i - 1], inicios[i]);
      if (d >= cicloMinimo && d <= cicloMaximo) largos.add(d);
    }
    if (largos.isEmpty) return duracionCicloPorDefecto;
    final recientes = largos.length > ciclosParaPromedio
        ? largos.sublist(largos.length - ciclosParaPromedio)
        : largos;
    final suma = recientes.fold<int>(0, (a, b) => a + b);
    return (suma / recientes.length).round();
  }

  /// Próximo inicio calculado a partir de la última regla anotada.
  DateTime? get proximoInicio {
    final ultimo = ultimoInicio;
    if (ultimo == null) return null;
    return sumarDias(ultimo, duracionCiclo);
  }

  /// Inicios calculados hacia adelante (el primero es [proximoInicio]).
  List<DateTime> proximosInicios({int cantidad = 12}) {
    final ultimo = ultimoInicio;
    if (ultimo == null) return const [];
    return [
      for (var k = 1; k <= cantidad; k++) sumarDias(ultimo, duracionCiclo * k),
    ];
  }

  /// Si [fecha] cae en una regla anotada, devuelve el día de regla (1, 2, ...).
  int? diaDeRegla(DateTime fecha) {
    final f = soloFecha(fecha);
    for (var i = inicios.length - 1; i >= 0; i--) {
      final inicio = inicios[i];
      if (f.isBefore(inicio)) continue;
      final dia = diasEntre(inicio, f) + 1;
      // Si la siguiente regla anotada empieza antes, se corta ahí.
      final siguiente = i + 1 < inicios.length ? inicios[i + 1] : null;
      if (dia <= duracionRegla &&
          (siguiente == null || f.isBefore(siguiente))) {
        return dia;
      }
      return null;
    }
    return null;
  }

  bool esDiaDeRegla(DateTime fecha) => diaDeRegla(fecha) != null;

  bool esInicioAnotado(DateTime fecha) => inicios.contains(soloFecha(fecha));

  /// Inicio anotado de la regla que incluye [fecha], si hay.
  DateTime? inicioQueIncluye(DateTime fecha) {
    final dia = diaDeRegla(fecha);
    if (dia == null) return null;
    return sumarDias(soloFecha(fecha), -(dia - 1));
  }

  /// Día en que la regla PODRÍA venir (estimación). Solo hacia el futuro de
  /// la última regla anotada y nunca encima de una regla ya anotada.
  ///
  /// Si la regla está atrasada, la estimación se corre para empezar en [hoy],
  /// tal como hace Flo: así siempre se ve en el calendario cuándo esperarla.
  bool esDiaPrevisto(DateTime fecha, {DateTime? hoy}) {
    if (inicios.isEmpty || esDiaDeRegla(fecha)) return false;
    final f = soloFecha(fecha);
    for (final inicio in _iniciosPrevistos(hoy ?? DateTime.now())) {
      if (f.isBefore(inicio)) return false;
      if (diasEntre(inicio, f) < duracionRegla) return true;
    }
    return false;
  }

  /// Inicios previstos, corridos si la regla viene atrasada.
  List<DateTime> _iniciosPrevistos(DateTime hoy) {
    final h = soloFecha(hoy);
    final calculados = proximosInicios();
    if (calculados.isEmpty) return calculados;
    final atraso = diasEntre(calculados.first, h);
    final ultimoAnotadoTermino =
        diasEntre(ultimoInicio!, h) >= duracionRegla; // ya no está con regla
    if (atraso > 0 && ultimoAnotadoTermino) {
      return [for (final c in calculados) sumarDias(c, atraso)];
    }
    return calculados;
  }

  /// Próximo inicio previsto que se muestra en pantalla (considera atraso).
  DateTime? proximoInicioMostrado({DateTime? hoy}) {
    final previstos = _iniciosPrevistos(hoy ?? DateTime.now());
    return previstos.isEmpty ? null : previstos.first;
  }

  /// Día estimado de ovulación para el ciclo actual (aproximadamente 14 días antes del próximo inicio).
  DateTime? get proximaOvulacion {
    final ultimo = ultimoInicio;
    if (ultimo == null) return null;
    final diaOvulacion = (duracionCiclo - 14).clamp(10, 20);
    return sumarDias(ultimo, diaOvulacion);
  }

  /// Indica si [fecha] cae en la ventana fértil / ovulación (2 días antes a 1 día después).
  bool esDiaDeOvulacion(DateTime fecha) {
    final ovulacion = proximaOvulacion;
    if (ovulacion == null) return false;
    final diff = diasEntre(ovulacion, fecha);
    return diff >= -2 && diff <= 1;
  }

  /// Días que faltan para el día de ovulación desde [hoy].
  int? diasParaOvulacion(DateTime hoy) {
    final ovulacion = proximaOvulacion;
    if (ovulacion == null) return null;
    return diasEntre(hoy, ovulacion);
  }

  EstadoCiclo estado(DateTime hoy) {
    if (inicios.isEmpty) return const SinDatos();
    final dia = diaDeRegla(hoy);
    if (dia != null) return EnRegla(dia);

    final proximo = proximoInicio!;
    final faltan = diasEntre(hoy, proximo);
    if (faltan > 0) return Faltan(faltan, proximo);
    if (faltan == 0) return const LlegaHoy();
    return Atrasada(-faltan);
  }
}
