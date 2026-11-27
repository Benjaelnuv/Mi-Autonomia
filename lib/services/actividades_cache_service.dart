import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/actividad_model.dart';
import 'firestore_service.dart';

/// Caché local (`SharedPreferences`) + sincronización en vivo con la colección
/// `actividades` de Firestore (películas, videojuegos accesibles y actividades).
///
/// Estrategia offline-first:
/// 1. Al abrir "Mi tiempo libre" entrega de inmediato lo guardado en caché.
/// 2. En paralelo escucha Firestore (`actividades` donde `verificada == true`).
/// 3. Cada actualización mensual desde Firestore reemplaza la caché local y
///    refresca la pantalla automáticamente sin reiniciar la app.
class ActividadesCacheService {
  ActividadesCacheService._();

  static const String _kCacheKey = 'cache_actividades_firestore_v1';
  static const String _kCacheFechaKey = 'cache_actividades_actualizado_v1';

  /// Gancho opcional para pruebas de widget/unidad sin Firebase.
  @visibleForTesting
  static List<ActividadModel>? actividadesDePrueba;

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
          if (item is Map<String, dynamic>)
            ActividadModel.fromMap(item),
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

  /// Combina caché local inmediata + stream en vivo de Firestore.
  /// Cuando Firestore recibe nuevos registros (actualización mensual),
  /// actualiza la caché y emite la nueva lista a la interfaz.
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
    }

    Stream<List<ActividadModel>>? remoto = fuenteRemota;
    if (remoto == null) {
      try {
        remoto = FirestoreService().streamActividades();
      } catch (e) {
        debugPrint('ActividadesCacheService: Firestore no inicializado ($e)');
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
