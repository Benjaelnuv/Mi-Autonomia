import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/actividad_model.dart';
import 'firestore_service.dart';

/// Catálogo inicial verificado (respaldo offline-first) para que el apartado
/// "Más películas, juegos y actividades" siempre muestre contenido útil desde
/// el primer uso, incluso antes de la primera sincronización mensual de
/// Firestore o sin conexión a internet.
const List<ActividadModel> kCatalogoActividadesIniciales = [
  ActividadModel(
    id: 'pelicula-intensamente',
    titulo: 'Intensamente',
    descripcion:
        'Película animada familiar sobre cómo entender y acompañar las emociones.',
    categoria: 'peliculas',
    costo: 'bajo',
    duracionMin: 95,
    verificada: true,
    fuente: 'iTunes Chile',
  ),
  ActividadModel(
    id: 'pelicula-mi-vecino-totoro',
    titulo: 'Mi Vecino Totoro',
    descripcion:
        'Historia tranquila y luminosa ideal para descansar y ver a tu ritmo.',
    categoria: 'peliculas',
    costo: 'bajo',
    duracionMin: 86,
    verificada: true,
    fuente: 'iTunes Chile',
  ),
  ActividadModel(
    id: 'pelicula-coco',
    titulo: 'Coco',
    descripcion:
        'Aventura musical llena de color sobre la familia, la música y los recuerdos.',
    categoria: 'peliculas',
    costo: 'bajo',
    duracionMin: 105,
    verificada: true,
    fuente: 'iTunes Chile',
  ),
  ActividadModel(
    id: 'cipt-stardew-valley',
    titulo: 'Stardew Valley (Guía accesible)',
    descripcion:
        'Guía de accesibilidad (Can I Play That?): ritmo pausado, sin perder vidas y con controles simples.',
    categoria: 'videojuegos',
    costo: 'bajo',
    duracionMin: 45,
    verificada: true,
    fuente: 'Can I Play That?',
  ),
  ActividadModel(
    id: 'cipt-animal-crossing',
    titulo: 'Animal Crossing (Guía accesible)',
    descripcion:
        'Guía de accesibilidad (Can I Play That?): textos claros, diseño relajado y actividades diarias predecibles.',
    categoria: 'videojuegos',
    costo: 'bajo',
    duracionMin: 40,
    verificada: true,
    fuente: 'Can I Play That?',
  ),
  ActividadModel(
    id: 'juego-ftg-ajedrez-puzzles',
    titulo: 'Puzzles y Ajedrez en navegador',
    descripcion:
        'Juego gratuito de ingenio sin descargas ni anuncios invasivos, ideal para entrenar la mente.',
    categoria: 'videojuegos',
    costo: 'gratis',
    duracionMin: 30,
    verificada: true,
    fuente: 'FreeToGame',
  ),
  ActividadModel(
    id: 'actividad-bellas-artes',
    titulo: 'Museo Nacional de Bellas Artes',
    descripcion:
        'Recorrido cultural gratuito por salas amplias y tranquilas en el Parque Forestal.',
    categoria: 'exterior',
    costo: 'gratis',
    duracionMin: 60,
    verificada: true,
    fuente: 'Wikipedia ES',
  ),
  ActividadModel(
    id: 'actividad-biblioteca-santiago',
    titulo: 'Biblioteca de Santiago',
    descripcion:
        'Espacio gratuito con salas silenciosas, lectura fácil, cómics y actividades comunitarias.',
    categoria: 'interior',
    costo: 'gratis',
    duracionMin: 45,
    verificada: true,
    fuente: 'Wikipedia ES',
  ),
];

/// Caché local (`SharedPreferences`) + sincronización en vivo con la colección
/// `actividades` de Firestore (películas, videojuegos accesibles y actividades).
///
/// Estrategia offline-first:
/// 1. Al abrir "Mi tiempo libre" entrega de inmediato lo guardado en caché
///    (o [kCatalogoActividadesIniciales] si aún no se sincronizó).
/// 2. En paralelo asegura sesión anónima y escucha Firestore (`actividades`
///    donde `verificada == true`).
/// 3. Cada actualización mensual desde Firestore reemplaza la caché local y
///    refresca la pantalla automáticamente sin reiniciar la app.
class ActividadesCacheService {
  ActividadesCacheService._();

  static const String _kCacheKey = 'cache_actividades_firestore_v1';
  static const String _kCacheFechaKey = 'cache_actividades_actualizado_v1';

  /// Gancho opcional para pruebas de widget/unidad sin Firebase.
  @visibleForTesting
  static List<ActividadModel>? actividadesDePrueba;

  /// Lista inicial segura para mostrar de inmediato mientras carga la caché o
  /// Firestore.
  static List<ActividadModel> get datosIniciales =>
      actividadesDePrueba ?? kCatalogoActividadesIniciales;

  /// Carga las actividades guardadas en caché local.
  static Future<List<ActividadModel>> cargarCache({
    SharedPreferences? prefs,
  }) async {
    if (actividadesDePrueba != null) return actividadesDePrueba!;
    try {
      final storage = prefs ?? await SharedPreferences.getInstance();
      final raw = storage.getString(_kCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>) ActividadModel.fromMap(item),
      ].where((a) => a.titulo.isNotEmpty && a.verificada).toList();
    } catch (e) {
      debugPrint('ActividadesCacheService.cargarCache: $e');
      return const [];
    }
  }

  /// Guarda las actividades verificadas en caché local para uso sin conexión.
  static Future<void> guardarCache(
    List<ActividadModel> actividades, {
    SharedPreferences? prefs,
  }) async {
    try {
      final storage = prefs ?? await SharedPreferences.getInstance();
      final verificadas = actividades
          .where((a) => a.titulo.isNotEmpty && a.verificada)
          .toList();
      final encoded = jsonEncode([for (final a in verificadas) a.toJson()]);
      await storage.setString(_kCacheKey, encoded);
      await storage.setString(
        _kCacheFechaKey,
        DateTime.now().toIso8601String(),
      );
    } catch (e) {
      debugPrint('ActividadesCacheService.guardarCache: $e');
    }
  }

  /// Combina caché local inmediata (o catálogo inicial verificado) + stream en
  /// vivo de Firestore. Cuando Firestore recibe nuevos registros (actualización
  /// mensual), actualiza la caché y emite la nueva lista a la interfaz.
  static Stream<List<ActividadModel>> streamConCache({
    Stream<List<ActividadModel>>? fuenteRemota,
    SharedPreferences? prefs,
  }) async* {
    if (actividadesDePrueba != null) {
      yield actividadesDePrueba!;
      return;
    }

    final enCache = await cargarCache(prefs: prefs);
    if (enCache.isNotEmpty) {
      yield enCache;
    } else {
      yield kCatalogoActividadesIniciales;
    }

    Stream<List<ActividadModel>>? remoto = fuenteRemota;
    if (remoto == null) {
      try {
        final fs = FirestoreService();
        await fs.signInAnonymously();
        remoto = fs.streamActividades();
      } catch (e) {
        debugPrint('ActividadesCacheService: Firestore no disponible ($e)');
        return;
      }
    }

    try {
      await for (final lista in remoto) {
        final filtradas = lista
            .where((a) => a.titulo.isNotEmpty && a.verificada)
            .toList();
        if (filtradas.isNotEmpty) {
          await guardarCache(filtradas, prefs: prefs);
          yield filtradas;
        }
      }
    } catch (e) {
      debugPrint('ActividadesCacheService.streamConCache: $e');
    }
  }
}
