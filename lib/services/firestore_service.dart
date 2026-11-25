import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/comunas_santiago.dart';
import '../models/actividad_model.dart';
import '../models/clima_model.dart';
import '../models/entretenimiento_publico_model.dart';
import '../models/evento_global_model.dart';

class FirestoreService {
  FirestoreService({
    FirebaseFirestore? database,
    FirebaseAuth? auth,
  }) : _db = database ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<UserCredential?> signInAnonymously() async {
    if (_auth.currentUser != null) return null;
    return _auth.signInAnonymously();
  }

  Stream<ClimaModel?> streamClima(String comunaId) {
    return _db.collection('clima').doc(comunaId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return ClimaModel.fromFirestore(doc);
    });
  }

  /// Obtiene el clima puntual de una comuna desde Firestore.
  Future<ClimaModel?> obtenerClima(String comunaId) async {
    final doc = await _db.collection('clima').doc(comunaId).get();
    if (!doc.exists) return null;
    return ClimaModel.fromFirestore(doc);
  }

  /// Lista las comunas disponibles en Firestore combinadas con el catálogo RM.
  Future<List<ComunaSantiago>> obtenerComunasDisponibles() async {
    final mapa = <String, ComunaSantiago>{
      for (final c in kComunasSantiago) c.id: c,
    };
    try {
      final snap = await _db.collection('clima').get();
      for (final doc in snap.docs) {
        final nombre = (doc.data()['comuna'] as String?)?.trim();
        mapa[doc.id] = ComunaSantiago(
          doc.id,
          (nombre != null && nombre.isNotEmpty)
              ? nombre
              : nombreComunaPorId(doc.id),
        );
      }
    } catch (_) {
      // Sin conexión, se usa el catálogo local de comunas de Santiago.
    }
    final lista = mapa.values.toList()
      ..sort((a, b) => normalizarTextoComuna(a.nombre)
          .compareTo(normalizarTextoComuna(b.nombre)));
    return lista;
  }

  Stream<List<EventoGlobalModel>> streamEventos() {
    return _db
        .collection('eventos_globales')
        .orderBy('fecha')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(EventoGlobalModel.fromFirestore)
              .toList(),
        );
  }

  /// Obtiene los eventos globales (incluidos feriados) en una lectura puntual.
  Future<List<EventoGlobalModel>> obtenerEventos() async {
    final snapshot =
        await _db.collection('eventos_globales').orderBy('fecha').get();
    return snapshot.docs.map(EventoGlobalModel.fromFirestore).toList();
  }

  Stream<List<ActividadModel>> streamActividades({
    String? categoria,
    String? costo,
  }) {
    Query<Map<String, dynamic>> query = _db
        .collection('actividades')
        .where('verificada', isEqualTo: true);

    if (categoria != null) {
      query = query.where('categoria', isEqualTo: categoria);
    }
    if (costo != null) {
      query = query.where('costo', isEqualTo: costo);
    }

    return query.snapshots().map(
      (snapshot) => snapshot.docs.map(ActividadModel.fromFirestore).toList(),
    );
  }

  /// Lee el apartado `entretenimiento_publico` de Firestore (panoramas
  /// culturales y al aire libre obtenidos desde API pública y verificados).
  Stream<List<EntretenimientoPublicoModel>> streamEntretenimientoPublico() {
    return _db
        .collection('entretenimiento_publico')
        .where('verificada', isEqualTo: true)
        .orderBy('orden')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(EntretenimientoPublicoModel.fromFirestore)
              .where((item) => item.titulo.isNotEmpty)
              .toList(),
        );
  }
}
