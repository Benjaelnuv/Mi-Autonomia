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

  factory EventoGlobalModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final fecha = data['fecha'];
    DateTime fechaParseada = DateTime.now();
    if (fecha is Timestamp) {
      fechaParseada = fecha.toDate();
    } else if (fecha is String) {
      fechaParseada = DateTime.tryParse(fecha) ?? DateTime.now();
    }

    return EventoGlobalModel(
      id: doc.id,
      titulo: data['titulo'] as String? ?? '',
      fecha: fechaParseada,
      tipo: (data['tipo'] as String? ?? 'aviso').trim(),
      pictograma: data['pictograma'] as String? ?? 'info',
    );
  }
}
