import 'package:cloud_firestore/cloud_firestore.dart';

class EventoGlobalModel {
  const EventoGlobalModel({
    required this.id,
    required this.titulo,
    required this.fecha,
    required this.tipo,
    required this.pictograma,
  });

  final String id;
  final String titulo;
  final DateTime fecha;
  final String tipo;
  final String pictograma;

  /// Extrae la fecha calendario (año, mes, día) sin desplazamiento de zona
  /// horaria: en Firestore los feriados suelen guardarse a medianoche UTC
  /// (`2026-12-08T00:00:00Z`), que en Chile (UTC-3) retrocedería al día 7 si se
  /// convirtiera directo con `toDate()`.
  static DateTime parsearFechaSoloDia(Object? fecha) {
    if (fecha is Timestamp) {
      final utc = fecha.toDate().toUtc();
      return DateTime(utc.year, utc.month, utc.day);
    }
    if (fecha is String) {
      final limpia = fecha.trim();
      final soloFecha = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(limpia);
      if (soloFecha != null) {
        return DateTime(
          int.parse(soloFecha.group(1)!),
          int.parse(soloFecha.group(2)!),
          int.parse(soloFecha.group(3)!),
        );
      }
      final parsed = DateTime.tryParse(limpia);
      if (parsed != null) {
        final utc = parsed.toUtc();
        return DateTime(utc.year, utc.month, utc.day);
      }
    }
    final ahora = DateTime.now();
    return DateTime(ahora.year, ahora.month, ahora.day);
  }

  factory EventoGlobalModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final fechaParseada = parsearFechaSoloDia(data['fecha']);

    return EventoGlobalModel(
      id: doc.id,
      titulo: data['titulo'] as String? ?? '',
      fecha: fechaParseada,
      tipo: (data['tipo'] as String? ?? 'aviso').trim(),
      pictograma: data['pictograma'] as String? ?? 'info',
    );
  }
}
