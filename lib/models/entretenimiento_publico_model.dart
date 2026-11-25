import 'package:cloud_firestore/cloud_firestore.dart';

/// Panorama público de entretenimiento y cultura (desde Firestore
/// `entretenimiento_publico` o la API pública Wikimedia vía Worker).
class EntretenimientoPublicoModel {
  const EntretenimientoPublicoModel({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.categoria,
    required this.costo,
    required this.duracionMin,
    required this.comuna,
    required this.metro,
    required this.fuente,
    required this.verificada,
    this.imagenUrl,
    this.enlaceUrl,
    this.orden = 0,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final String categoria;
  final String costo;
  final int duracionMin;
  final String comuna;
  final String metro;
  final String fuente;
  final bool verificada;
  final String? imagenUrl;
  final String? enlaceUrl;
  final int orden;

  factory EntretenimientoPublicoModel.fromMap(
    Map<String, dynamic> data, {
    String? idFallback,
  }) {
    final duracion = data['duracion_min'];
    final orden = data['orden'];
    return EntretenimientoPublicoModel(
      id: (data['id'] as String?) ?? idFallback ?? '',
      titulo: (data['titulo'] as String? ?? '').trim(),
      descripcion: (data['descripcion'] as String? ?? '').trim(),
      categoria: (data['categoria'] as String? ?? 'cultura').trim(),
      costo: (data['costo'] as String? ?? 'gratis').trim(),
      duracionMin: duracion is num ? duracion.toInt() : 45,
      comuna: (data['comuna'] as String? ?? 'Santiago').trim(),
      metro: (data['metro'] as String? ?? '').trim(),
      fuente: (data['fuente'] as String? ?? 'API pública').trim(),
      verificada: data['verificada'] as bool? ?? true,
      imagenUrl: data['imagen_url'] as String?,
      enlaceUrl: data['enlace_url'] as String?,
      orden: orden is num ? orden.toInt() : 0,
    );
  }

  factory EntretenimientoPublicoModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) => EntretenimientoPublicoModel.fromMap(
    doc.data() ?? <String, dynamic>{},
    idFallback: doc.id,
  );
}
