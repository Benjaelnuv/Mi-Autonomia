import '../models/evento_global_model.dart';

/// Respaldo oficial de feriados nacionales de Chile (2026 y 2027) para que el
/// asistente siempre pueda informar el próximo feriado incluso si Firestore aún
/// no cargó o está sin conexión.
final List<EventoGlobalModel> kFeriadosOficialesChile = [
  // 2026
  EventoGlobalModel(
    id: 'cl-2026-01-01',
    titulo: 'Año Nuevo',
    fecha: DateTime(2026, 1, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-04-03',
    titulo: 'Viernes Santo',
    fecha: DateTime(2026, 4, 3),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-04-04',
    titulo: 'Sábado Santo',
    fecha: DateTime(2026, 4, 4),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-05-01',
    titulo: 'Día Nacional del Trabajo',
    fecha: DateTime(2026, 5, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-05-21',
    titulo: 'Día de las Glorias Navales',
    fecha: DateTime(2026, 5, 21),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-06-21',
    titulo: 'Día Nacional de los Pueblos Indígenas',
    fecha: DateTime(2026, 6, 21),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-06-29',
    titulo: 'San Pedro y San Pablo',
    fecha: DateTime(2026, 6, 29),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-07-16',
    titulo: 'Día de la Virgen del Carmen',
    fecha: DateTime(2026, 7, 16),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-08-15',
    titulo: 'Asunción de la Virgen',
    fecha: DateTime(2026, 8, 15),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-09-18',
    titulo: 'Independencia Nacional',
    fecha: DateTime(2026, 9, 18),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-09-19',
    titulo: 'Día de las Glorias del Ejército',
    fecha: DateTime(2026, 9, 19),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-10-12',
    titulo: 'Encuentro de Dos Mundos',
    fecha: DateTime(2026, 10, 12),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-10-31',
    titulo: 'Día de las Iglesias Evangélicas y Protestantes',
    fecha: DateTime(2026, 10, 31),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-11-01',
    titulo: 'Día de Todos los Santos',
    fecha: DateTime(2026, 11, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-12-08',
    titulo: 'Inmaculada Concepción',
    fecha: DateTime(2026, 12, 8),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2026-12-25',
    titulo: 'Navidad',
    fecha: DateTime(2026, 12, 25),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  // 2027
  EventoGlobalModel(
    id: 'cl-2027-01-01',
    titulo: 'Año Nuevo',
    fecha: DateTime(2027, 1, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-03-26',
    titulo: 'Viernes Santo',
    fecha: DateTime(2027, 3, 26),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-03-27',
    titulo: 'Sábado Santo',
    fecha: DateTime(2027, 3, 27),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-05-01',
    titulo: 'Día Nacional del Trabajo',
    fecha: DateTime(2027, 5, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-05-21',
    titulo: 'Día de las Glorias Navales',
    fecha: DateTime(2027, 5, 21),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-06-21',
    titulo: 'Día Nacional de los Pueblos Indígenas',
    fecha: DateTime(2027, 6, 21),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-06-28',
    titulo: 'San Pedro y San Pablo',
    fecha: DateTime(2027, 6, 28),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-07-16',
    titulo: 'Día de la Virgen del Carmen',
    fecha: DateTime(2027, 7, 16),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-08-15',
    titulo: 'Asunción de la Virgen',
    fecha: DateTime(2027, 8, 15),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-09-18',
    titulo: 'Independencia Nacional',
    fecha: DateTime(2027, 9, 18),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-09-19',
    titulo: 'Día de las Glorias del Ejército',
    fecha: DateTime(2027, 9, 19),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-10-11',
    titulo: 'Encuentro de Dos Mundos',
    fecha: DateTime(2027, 10, 11),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-10-31',
    titulo: 'Día de las Iglesias Evangélicas y Protestantes',
    fecha: DateTime(2027, 10, 31),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-11-01',
    titulo: 'Día de Todos los Santos',
    fecha: DateTime(2027, 11, 1),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-12-08',
    titulo: 'Inmaculada Concepción',
    fecha: DateTime(2027, 12, 8),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
  EventoGlobalModel(
    id: 'cl-2027-12-25',
    titulo: 'Navidad',
    fecha: DateTime(2027, 12, 25),
    tipo: 'feriado',
    pictograma: 'feriado',
  ),
];

/// Devuelve los próximos feriados a partir de [desde] (inclusive), priorizando
/// [remotos] (Firestore) y usando [kFeriadosOficialesChile] como respaldo.
List<EventoGlobalModel> proximosFeriadosChile({
  required List<EventoGlobalModel> remotos,
  DateTime? desde,
}) {
  final base = desde ?? DateTime.now();
  final hoySinHora = DateTime(base.year, base.month, base.day);
  final futurosRemotos = remotos
      .where(
        (e) =>
            e.tipo.toLowerCase().trim() == 'feriado' &&
            !DateTime(e.fecha.year, e.fecha.month, e.fecha.day)
                .isBefore(hoySinHora),
      )
      .toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  if (futurosRemotos.isNotEmpty) return futurosRemotos;

  final respaldo = kFeriadosOficialesChile
      .where((e) => !e.fecha.isBefore(hoySinHora))
      .toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  return respaldo;
}
