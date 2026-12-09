import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart' show dayKey, monthNames, weekdayNames;
import '../../data/calendario/modelos_calendario.dart';
import '../app/app_state.dart';
import 'constantes_remedios.dart';

/// Lógica de "Mi día" sin interfaz. Lee tareas, rutinas y eventos tal como
/// están (solo lectura) y arma lo que muestra la pantalla.

/// Primer día de la tira semanal. En Chile la semana parte el lunes.
/// Para partir el domingo, cambia esta línea a `DateTime.sunday`.
const int primerDiaSemana = DateTime.monday;

/// Un ítem pasa a "pronto" cuando faltan estos minutos o menos.
const int kMinutosPronto = 15;

/// Las filas muestran "En N minutos" si faltan estos minutos o menos.
const int kMinutosCuentaRegresiva = 60;

/// Abreviaturas legibles (índice = `DateTime.weekday - 1`).
const List<String> kAbreviaturasDia = [
  'Lun',
  'Mar',
  'Mié',
  'Jue',
  'Vie',
  'Sáb',
  'Dom',
];

enum OrigenItem { tarea, rutina, evento }

enum EstadoItem { hecho, atrasado, pronto, pendiente, noCompletado }

enum MomentoDia { manana, tarde, noche, sinHora }

/// Un elemento de "Mi día". [fuente] es el objeto original (tarea, rutina o
/// evento) para poder abrirlo o marcarlo con los métodos existentes.
class ItemDelDia {
  const ItemDelDia({
    required this.id,
    required this.origen,
    required this.titulo,
    required this.hora,
    required this.hecho,
    required this.icono,
    required this.color,
    this.sprite,
    this.esRemedio = false,
    this.pasosCompletados = 0,
    this.pasosTotales = 0,
    this.fuente,
  });

  final String id;
  final OrigenItem origen;
  final String titulo;
  final TimeOfDay? hora;
  final bool hecho;
  final IconData icono;
  final Color color;
  final String? sprite;
  final bool esRemedio;
  final int pasosCompletados;
  final int pasosTotales;
  final Object? fuente;

  /// Solo las tareas se marcan con un check.
  bool get tieneCheck => origen == OrigenItem.tarea;

  /// Los eventos no se "completan": no entran en el contador.
  bool get cuentaParaProgreso => origen != OrigenItem.evento;
}

final RegExp _palabrasRemedio = RegExp(
  r'remedio|medicamento|pastilla',
  caseSensitive: false,
);

bool esRemedio(String titulo, String? sprite) =>
    sprite == 'remedios' || _palabrasRemedio.hasMatch(titulo);

bool _mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool esDiaPasado(DateTime dia, DateTime ahora) => DateTime(
  dia.year,
  dia.month,
  dia.day,
).isBefore(DateTime(ahora.year, ahora.month, ahora.day));

/// `true` si la rutina corresponde a ese día (weekdays usa 1-7, lunes = 1).
bool rutinaAplicaEn(Rutina rutina, DateTime dia) => switch (rutina.type) {
  TipoRutina.diaria => true,
  TipoRutina.semanal => rutina.weekdays.contains(dia.weekday),
  TipoRutina.diaEspecial =>
    rutina.specialDate != null && _mismoDia(rutina.specialDate!, dia),
};

ItemDelDia itemDesdeTarea(ElementoTarea tarea) => ItemDelDia(
  id: 'tarea-${identityHashCode(tarea)}',
  origen: OrigenItem.tarea,
  titulo: tarea.title,
  hora: tarea.time,
  hecho: tarea.done,
  icono: tarea.icon,
  color: tarea.color,
  sprite: tarea.sprite,
  esRemedio: esRemedio(tarea.title, tarea.sprite),
  fuente: tarea,
);

ItemDelDia itemDesdeRutina(Rutina rutina, DateTime dia) {
  // El avance guardado vale solo para el día en que se hizo.
  final avanceDeEseDia = rutina.diaPasos == dayKey(dia);
  final completados = avanceDeEseDia ? rutina.pasosCompletados : 0;
  return ItemDelDia(
    id: 'rutina-${rutina.id}',
    origen: OrigenItem.rutina,
    titulo: rutina.title,
    hora: rutina.time,
    hecho: avanceDeEseDia && rutina.exitosa,
    icono: Icons.event_repeat_rounded,
    color: rutina.color,
    esRemedio: esRemedio(rutina.title, null),
    pasosCompletados: completados,
    pasosTotales: rutina.pasos.length,
    fuente: rutina,
  );
}

ItemDelDia itemDesdeEvento(EventoCalendario evento) => ItemDelDia(
  id: 'evento-${evento.id}',
  origen: OrigenItem.evento,
  titulo: evento.title,
  hora: evento.time,
  hecho: false,
  icono: Icons.event_rounded,
  color: const Color(0xFF7C3AED),
  fuente: evento,
);

int _minutos(TimeOfDay? t) => t == null ? 1 << 30 : t.hour * 60 + t.minute;

/// Ítems de un día: tareas de esa fecha (o de hoy si son legadas sin fecha),
/// rutinas que aplican y eventos. Los eventos que crean las rutinas en el
/// calendario se omiten para no duplicar.
List<ItemDelDia> itemsDelDia({
  required DateTime dia,
  required DateTime ahora,
  required List<ElementoTarea> tareas,
  required List<Rutina> rutinas,
  required List<EventoCalendario> eventos,
}) {
  final items = <ItemDelDia>[
    for (final t in tareas)
      if (t.correspondeADia(dia, referenciaHoy: ahora)) itemDesdeTarea(t),
    for (final r in rutinas)
      if (rutinaAplicaEn(r, dia)) itemDesdeRutina(r, dia),
    for (final e in eventos)
      if (e.origen != OrigenDato.rutina && _mismoDia(e.date, dia))
        itemDesdeEvento(e),
  ];
  // Orden estable por hora; sin hora al final.
  final indices = {for (var i = 0; i < items.length; i++) items[i]: i};
  items.sort((a, b) {
    final c = _minutos(a.hora).compareTo(_minutos(b.hora));
    return c != 0 ? c : indices[a]!.compareTo(indices[b]!);
  });
  return items;
}

/// Mañana < 12:00, Tarde 12:00–19:59, Noche ≥ 20:00 (como los saludos del
/// Inicio). Sin hora: "Cuando quiera".
MomentoDia momentoDe(TimeOfDay? hora) {
  if (hora == null) return MomentoDia.sinHora;
  if (hora.hour < 12) return MomentoDia.manana;
  if (hora.hour < 20) return MomentoDia.tarde;
  return MomentoDia.noche;
}

String nombreMomento(MomentoDia m) => switch (m) {
  MomentoDia.manana => 'Mañana',
  MomentoDia.tarde => 'Tarde',
  MomentoDia.noche => 'Noche',
  MomentoDia.sinHora => 'Cuando quiera',
};

/// Minutos desde la hora del ítem hasta [ahora] (positivo = atrasado).
/// `null` si no tiene hora.
int? minutosDeAtraso(ItemDelDia item, DateTime ahora) {
  final h = item.hora;
  if (h == null) return null;
  return ahora.hour * 60 + ahora.minute - (h.hour * 60 + h.minute);
}

EstadoItem estadoDe(
  ItemDelDia item,
  DateTime ahora, {
  bool esDiaPasado = false,
}) {
  if (item.hecho) return EstadoItem.hecho;
  if (esDiaPasado && item.cuentaParaProgreso) {
    return EstadoItem.noCompletado;
  }
  final atraso = minutosDeAtraso(item, ahora);
  if (atraso == null) return EstadoItem.pendiente;
  // Un evento ya pasado no queda "atrasado": no es algo que se marque.
  if (atraso > 0) {
    return item.origen == OrigenItem.evento
        ? EstadoItem.pendiente
        : EstadoItem.atrasado;
  }
  return -atraso <= kMinutosPronto ? EstadoItem.pronto : EstadoItem.pendiente;
}

class BloqueDelDia {
  const BloqueDelDia(this.momento, this.items);

  final MomentoDia momento;
  final List<ItemDelDia> items;

  /// Incluye todos los ítems del bloque, también el de la tarjeta urgente.
  int get total => items.where((i) => i.cuentaParaProgreso).length;
  int get completados =>
      items.where((i) => i.cuentaParaProgreso && i.hecho).length;
  bool get completo => total > 0 && completados == total;
}

/// Bloques en orden; los vacíos no aparecen.
List<BloqueDelDia> agruparEnBloques(List<ItemDelDia> items) => [
  for (final m in MomentoDia.values)
    if (items.any((i) => momentoDe(i.hora) == m))
      BloqueDelDia(m, [
        for (final i in items)
          if (momentoDe(i.hora) == m) i,
      ]),
];

String textoContador(int completados, int total) =>
    '$completados de $total completadas';

/// Elige UN ítem para la tarjeta urgente. Solo tareas con hora y sin hacer.
/// Prioridad: remedios atrasados > otros atrasados (el más antiguo) >
/// "pronto" (el más cercano). Un ítem pospuesto no aparece hasta que
/// termina su plazo.
ItemDelDia? elegirUrgente(
  List<ItemDelDia> items,
  DateTime ahora, {
  Map<String, DateTime> pospuestos = const {},
}) {
  final candidatos = items.where((i) {
    if (!i.tieneCheck || i.hecho || i.hora == null) return false;
    final hasta = pospuestos[i.id];
    return hasta == null || !ahora.isBefore(hasta);
  }).toList();

  int porHora(ItemDelDia a, ItemDelDia b) =>
      _minutos(a.hora).compareTo(_minutos(b.hora));

  final atrasados =
      candidatos
          .where((i) => estadoDe(i, ahora) == EstadoItem.atrasado)
          .toList()
        ..sort(porHora);
  for (final i in atrasados) {
    if (i.esRemedio) return i;
  }
  if (atrasados.isNotEmpty) return atrasados.first;

  final pronto =
      candidatos.where((i) => estadoDe(i, ahora) == EstadoItem.pronto).toList()
        ..sort(porHora);
  return pronto.isEmpty ? null : pronto.first;
}

String formatoHora(TimeOfDay h) =>
    '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

String _plural(int n, String singular, String plural) =>
    '$n ${n == 1 ? singular : plural}';

/// "1 minuto", "14 minutos", "1 hora", "1 hora 5 minutos", "2 horas".
String textoDuracion(int minutos) {
  final horas = minutos ~/ 60;
  final resto = minutos % 60;
  if (horas == 0) return _plural(resto, 'minuto', 'minutos');
  final h = _plural(horas, 'hora', 'horas');
  return resto == 0 ? h : '$h ${_plural(resto, 'minuto', 'minutos')}';
}

/// `true` si es un remedio con más atraso que el máximo configurado.
bool superoAtrasoMaximo(ItemDelDia item, DateTime ahora) {
  final atraso = minutosDeAtraso(item, ahora);
  return item.esRemedio && atraso != null && atraso > kMaxAtrasoRemedioMin;
}

/// Texto de la píldora de la tarjeta urgente.
String textoPildora(ItemDelDia item, DateTime ahora) {
  final atraso = minutosDeAtraso(item, ahora);
  if (atraso == null) return '';
  if (atraso == 0) return 'Ahora';
  if (atraso > 0) {
    if (superoAtrasoMaximo(item, ahora)) {
      return 'Atrasado desde las ${formatoHora(item.hora!)}';
    }
    return 'Atrasado ${textoDuracion(atraso)}';
  }
  return 'En ${textoDuracion(-atraso)}';
}

/// Subtexto de la tarjeta urgente: "Eran a las 20:00" o "A las 20:30".
String subtextoUrgente(ItemDelDia item, DateTime ahora) {
  final h = item.hora;
  if (h == null) return '';
  final atraso = minutosDeAtraso(item, ahora)!;
  return atraso > 0
      ? 'Eran a las ${formatoHora(h)}'
      : 'A las ${formatoHora(h)}';
}

String etiquetaAccion(ItemDelDia item) =>
    item.esRemedio ? 'Ya los tomé' : 'Ya lo hice';

/// "En 10 min" se oculta al agotar las pospuestas o si un remedio superó
/// el atraso máximo.
bool puedePosponer(ItemDelDia item, DateTime ahora, int vecesPospuesto) =>
    vecesPospuesto < kMaxPosponer && !superoAtrasoMaximo(item, ahora);

/// Texto de la fila: "20:30 · En 16 minutos", "22:00 · Más tarde",
/// "20:00 · Atrasado", "09:00 · No completada".
String textoFila(
  ItemDelDia item,
  DateTime ahora, {
  required bool esHoy,
  bool esDiaPasado = false,
}) {
  final partes = <String>[];
  final h = item.hora;
  if (h != null) {
    partes.add(formatoHora(h));
    if (esHoy && !item.hecho) {
      final faltan = -minutosDeAtraso(item, ahora)!;
      if (estadoDe(item, ahora) == EstadoItem.atrasado) {
        partes.add('Atrasado');
      } else if (faltan == 0) {
        partes.add('Ahora');
      } else if (faltan > 0 && faltan <= kMinutosCuentaRegresiva) {
        partes.add('En ${textoDuracion(faltan)}');
      } else if (faltan > 0) {
        partes.add('Más tarde');
      }
    }
  }
  if (esDiaPasado && item.cuentaParaProgreso) {
    partes.add(item.hecho ? 'Completada' : 'No completada');
  }
  if (item.origen == OrigenItem.rutina && item.pasosTotales > 0) {
    partes.add('${item.pasosCompletados} de ${item.pasosTotales} pasos');
  }
  return partes.join(' · ');
}

/// Días de la semana que contiene [dia], partiendo en [primerDia].
List<DateTime> diasDeLaSemana(DateTime dia, {int primerDia = primerDiaSemana}) {
  final base = DateTime(dia.year, dia.month, dia.day);
  final retroceso = (base.weekday - primerDia + 7) % 7;
  final inicio = DateTime(base.year, base.month, base.day - retroceso);
  return [
    for (var i = 0; i < 7; i++)
      DateTime(inicio.year, inicio.month, inicio.day + i),
  ];
}

/// Etiqueta legible para la semana que se está mirando en "Mi día".
String etiquetaSemana(List<DateTime> diasSemana, DateTime hoy) {
  final inicio = diasSemana.first;
  final fin = diasSemana.last;
  final inicioHoy = diasDeLaSemana(hoy).first;
  final diffDias = DateTime.utc(inicio.year, inicio.month, inicio.day)
      .difference(DateTime.utc(inicioHoy.year, inicioHoy.month, inicioHoy.day))
      .inDays;
  final diffSemanas = (diffDias / 7).round();
  if (diffSemanas == 0) return 'Esta semana';
  final rango = inicio.month == fin.month
      ? '${inicio.day}–${fin.day} ${monthNames[fin.month - 1]}'
      : '${inicio.day} ${monthNames[inicio.month - 1]}–${fin.day} ${monthNames[fin.month - 1]}';
  if (diffSemanas == 1) return 'Próxima semana · $rango';
  if (diffSemanas == -1) return 'Semana pasada · $rango';
  if (diffSemanas > 1) return 'En $diffSemanas semanas · $rango';
  return 'Hace ${-diffSemanas} semanas · $rango';
}

String abreviaturaDia(DateTime d) => kAbreviaturasDia[d.weekday - 1];

/// Nombre completo para lectores de pantalla: "domingo 22".
String nombreCompletoDia(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day}';

String _mayuscula(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String etiquetaFechaTareaAnterior(DateTime fecha, DateTime ahora) {
  final f = DateTime.utc(fecha.year, fecha.month, fecha.day);
  final h = DateTime.utc(ahora.year, ahora.month, ahora.day);
  if (h.difference(f).inDays == 1) return 'Ayer';
  return '${_mayuscula(weekdayNames[fecha.weekday - 1])} ${fecha.day}';
}

/// "Domingo 22 de noviembre · 20:14".
String textoFechaEncabezado(DateTime d) =>
    '${_mayuscula(weekdayNames[d.weekday - 1])} ${d.day} de '
    '${monthNames[d.month - 1]} · '
    '${formatoHora(TimeOfDay(hour: d.hour, minute: d.minute))}';

/// "pamela" → "Pamela"; "maría josé" → "María José". No cambia el dato.
String capitalizarNombre(String? nombre) => (nombre ?? '')
    .trim()
    .split(RegExp(r'\s+'))
    .where((p) => p.isNotEmpty)
    .map(_mayuscula)
    .join(' ');

/// Resumen que lee el botón "Escuchar".
String resumenParaVoz({
  required String? nombre,
  required ItemDelDia? urgente,
  required DateTime ahora,
  required int completadas,
  required int total,
}) {
  final n = capitalizarNombre(nombre);
  final saludo = n.isEmpty ? 'Hola.' : 'Hola, $n.';
  if (urgente == null || urgente.hora == null) {
    if (total == 0) return '$saludo Hoy no tienes tareas anotadas.';
    return '$saludo Vas muy bien. Hoy llevas '
        '${textoContador(completadas, total)}.';
  }
  final hora = formatoHora(urgente.hora!);
  final atrasado = estadoDe(urgente, ahora) == EstadoItem.atrasado;
  final pendiente = switch ((urgente.esRemedio, atrasado)) {
    (true, true) => 'Te falta tomar tus remedios, estaban a las $hora.',
    (true, false) => 'Pronto toca tomar tus remedios, a las $hora.',
    (false, true) => 'Te falta: ${urgente.titulo}, era a las $hora.',
    (false, false) => 'Pronto: ${urgente.titulo}, a las $hora.',
  };
  return '$saludo $pendiente Hoy llevas $completadas de $total tareas '
      'completadas.';
}

/// Pregunta para un día sin nada anotado, según la hora.
String preguntaDiaVacio(DateTime ahora) => switch (momentoDe(
  TimeOfDay(hour: ahora.hour, minute: ahora.minute),
)) {
  MomentoDia.manana => '¿Qué tienes previsto para esta mañana?',
  MomentoDia.tarde => '¿Qué tienes previsto para esta tarde?',
  _ => '¿Qué tienes previsto para esta noche?',
};

/// Razón de contraste WCAG entre dos colores opacos (1 a 21).
double razonContraste(Color a, Color b) {
  double canal(double c) => c <= 0.03928
      ? c / 12.92
      : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double luminancia(Color c) =>
      0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
  final la = luminancia(a);
  final lb = luminancia(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
