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
    this.fuente = 'Curada',
    this.enlaceUrl,
    this.imagenUrl,
    this.actualizado,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final String categoria;
  final String costo;
  final int duracionMin;
  final bool verificada;
  final String fuente;
  final String? enlaceUrl;
  final String? imagenUrl;
  final String? actualizado;

  factory ActividadModel.fromMap(
    Map<String, dynamic> data, {
    String? idFallback,
  }) {
    final duracion = data['duracion_min'];
    final fuenteRaw = (data['fuente'] as String? ?? '').trim();
    final actualizadoRaw = data['actualizado'];
    String? actualizadoTexto;
    if (actualizadoRaw is String && actualizadoRaw.trim().isNotEmpty) {
      actualizadoTexto = actualizadoRaw.trim();
    } else if (actualizadoRaw is Timestamp) {
      final dt = actualizadoRaw.toDate().toUtc();
      actualizadoTexto =
          '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
    }

    return ActividadModel(
      id: (data['id'] as String?) ?? idFallback ?? '',
      titulo: (data['titulo'] as String? ?? '').trim(),
      descripcion: (data['descripcion'] as String? ?? '').trim(),
      categoria: (data['categoria'] as String? ?? 'interior').trim(),
      costo: (data['costo'] as String? ?? 'gratis').trim(),
      duracionMin: duracion is num ? duracion.toInt() : 0,
      verificada: data['verificada'] as bool? ?? false,
      fuente: fuenteRaw.isEmpty ? 'Curada' : fuenteRaw,
      enlaceUrl: (data['enlace_url'] as String?)?.trim(),
      imagenUrl: (data['imagen_url'] as String?)?.trim(),
      actualizado: actualizadoTexto,
    );
  }

  factory ActividadModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) => ActividadModel.fromMap(
    doc.data() ?? const <String, dynamic>{},
    idFallback: doc.id,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'titulo': titulo,
    'descripcion': descripcion,
    'categoria': categoria,
    'costo': costo,
    'duracion_min': duracionMin,
    'verificada': verificada,
    'fuente': fuente,
    if (enlaceUrl != null && enlaceUrl!.isNotEmpty) 'enlace_url': enlaceUrl,
    if (imagenUrl != null && imagenUrl!.isNotEmpty) 'imagen_url': imagenUrl,
    if (actualizado != null && actualizado!.isNotEmpty)
      'actualizado': actualizado,
  };
}
