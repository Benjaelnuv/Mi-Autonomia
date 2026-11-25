import 'package:cloud_firestore/cloud_firestore.dart';

class ActividadModel {
  const ActividadModel({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.categoria,
    required this.costo,
    required this.duracionMin,
    required this.verificada,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final String categoria;
  final String costo;
  final int duracionMin;
  final bool verificada;

  factory ActividadModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final duracion = data['duracion_min'];

    return ActividadModel(
      id: doc.id,
      titulo: data['titulo'] as String? ?? '',
      descripcion: data['descripcion'] as String? ?? '',
      categoria: data['categoria'] as String? ?? 'interior',
      costo: data['costo'] as String? ?? 'gratis',
      duracionMin: duracion is num ? duracion.toInt() : 0,
      verificada: data['verificada'] as bool? ?? false,
    );
  }
}
