import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/entretenimiento_publico_model.dart';
import 'firestore_service.dart';

/// Carga panoramas públicos de entretenimiento priorizando Firestore
/// (`entretenimiento_publico`) y usando como respaldo la API pública expuesta
/// por el Worker (`/entretenimiento`, basada en Wikipedia en español).
class EntretenimientoPublicoService {
  static const String _endpoint = String.fromEnvironment(
    'ENTRETENIMIENTO_API_URL',
    defaultValue:
        'https://asistente-mi-autonomia.benja-bustos-flores.workers.dev/entretenimiento',
  );

  /// Gancho opcional para pruebas de widget (evita red/Firebase en tests).
  @visibleForTesting
  static Future<List<EntretenimientoPublicoModel>> Function()?
      cargarDePrueba;

  static Future<List<EntretenimientoPublicoModel>> obtenerDesdeApiPublica({
    http.Client? cliente,
  }) async {
    final override = cargarDePrueba;
    if (override != null) return override();

    final client = cliente ?? http.Client();
    final propio = cliente == null;
    try {
      final respuesta = await client
          .get(Uri.parse(_endpoint))
          .timeout(const Duration(seconds: 6));
      if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
        return const [];
      }
      final cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes));
      if (cuerpo is! Map<String, dynamic>) return const [];
      final lista = cuerpo['items'];
      if (lista is! List) return const [];
      return [
        for (final item in lista)
          if (item is Map<String, dynamic>)
            EntretenimientoPublicoModel.fromMap(item),
      ].where((e) => e.titulo.isNotEmpty && e.verificada).toList();
    } catch (e) {
      debugPrint('EntretenimientoPublicoService: $e');
      return const [];
    } finally {
      if (propio) client.close();
    }
  }

  /// Intenta abrir el stream de Firestore; devuelve `null` si Firebase no está
  /// inicializado (por ejemplo en pruebas sin entorno Firebase).
  static Stream<List<EntretenimientoPublicoModel>>? streamFirestore() {
    if (cargarDePrueba != null) return null;
    try {
      return FirestoreService().streamEntretenimientoPublico();
    } catch (_) {
      return null;
    }
  }
}
