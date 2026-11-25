import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'configuracion_bd.dart';
import 'modelos_calendario.dart';
import 'repositorio_calendario.dart';

/// Lee y guarda turnos y eventos en una base de datos a través de una API REST.
///
/// Está escrito para **PostgREST**, que es la API que trae Supabase y que se
/// puede montar sobre cualquier PostgreSQL. Tablas esperadas: `turnos` y
/// `eventos` (script en `docs/base_de_datos/esquema_calendario.sql`).
///
///   GET    {url}/eventos?usuario_id=eq.X&fecha=gte.2026-11-01&fecha=lte.2026-11-30
///   POST   {url}/eventos                (cuerpo JSON, devuelve la fila creada)
///   DELETE {url}/eventos?id=eq.ID
///   (igual para /turnos)
///
/// Si el equipo usa otra API (por ejemplo una propia en Node o Java con MySQL),
/// solo hay que cambiar [_uriLista], [_uriEliminar] y los encabezados.
class RepositorioCalendarioRemoto implements RepositorioCalendario {
  RepositorioCalendarioRemoto(this.config, {HttpClient? cliente})
    : _cliente = cliente ?? HttpClient() {
    _cliente.connectionTimeout = config.tiempoEspera;
  }

  final ConfiguracionBaseDatos config;
  final HttpClient _cliente;

  @override
  String get nombre => 'Base de datos';

  // ----------------------------------------------------------------- URLs

  Uri _uriLista(String tabla, DateTime desde, DateTime hasta) {
    final base = Uri.parse('${config.urlBase}/$tabla');
    return base.replace(
      queryParameters: {
        'select': '*',
        'usuario_id': 'eq.${config.usuarioId}',
        // PostgREST permite repetir el parámetro para un rango.
        'fecha': ['gte.${fechaAJson(desde)}', 'lte.${fechaAJson(hasta)}'],
        'order': 'fecha.asc',
      },
    );
  }

  Uri _uriCrear(String tabla) => Uri.parse('${config.urlBase}/$tabla');

  Uri _uriEliminar(String tabla, String id) => Uri.parse(
    '${config.urlBase}/$tabla',
  ).replace(queryParameters: {'id': 'eq.$id'});

  // ------------------------------------------------------------- Peticiones

  Future<Object?> _enviar(String metodo, Uri uri, {Object? cuerpo}) async {
    try {
      final peticion = await _cliente
          .openUrl(metodo, uri)
          .timeout(config.tiempoEspera);
      peticion.headers
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8')
        // Supabase pide la clave en estos dos encabezados.
        ..set('apikey', config.apiKey)
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${config.apiKey}')
        // Para que el POST devuelva la fila creada (con su id).
        ..set('Prefer', 'return=representation');
      if (cuerpo != null) peticion.write(jsonEncode(cuerpo));
      final respuesta = await peticion.close().timeout(config.tiempoEspera);
      final texto = await respuesta.transform(utf8.decoder).join();
      if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
        throw ErrorBaseDatos('HTTP ${respuesta.statusCode}: $texto');
      }
      return texto.isEmpty ? null : jsonDecode(texto);
    } on ErrorBaseDatos {
      rethrow;
    } on TimeoutException {
      throw ErrorBaseDatos('La base de datos no respondió a tiempo.');
    } on SocketException catch (e) {
      throw ErrorBaseDatos('Sin conexión: ${e.message}');
    } on FormatException catch (e) {
      throw ErrorBaseDatos('Respuesta no válida: ${e.message}');
    }
  }

  List<Map<String, dynamic>> _filas(Object? json) => [
    if (json is List)
      for (final fila in json) Map<String, dynamic>.from(fila as Map),
  ];

  // ------------------------------------------------------------- Eventos

  @override
  Future<List<EventoCalendario>> obtenerEventos(
    DateTime desde,
    DateTime hasta,
  ) async {
    final json = await _enviar('GET', _uriLista('eventos', desde, hasta));
    return [for (final fila in _filas(json)) EventoCalendario.fromJson(fila)];
  }

  @override
  Future<EventoCalendario> guardarEvento(EventoCalendario evento) async {
    final json = await _enviar(
      'POST',
      _uriCrear('eventos'),
      cuerpo: evento.toJson(usuarioId: config.usuarioId),
    );
    final filas = _filas(json);
    return filas.isEmpty
        ? evento
        : EventoCalendario.fromJson(filas.first, origen: OrigenDato.remoto);
  }

  @override
  Future<void> eliminarEvento(String id) =>
      _enviar('DELETE', _uriEliminar('eventos', id));

  // ------------------------------------------------------------- Turnos

  @override
  Future<List<TurnoCalendario>> obtenerTurnos(
    DateTime desde,
    DateTime hasta,
  ) async {
    final json = await _enviar('GET', _uriLista('turnos', desde, hasta));
    return [for (final fila in _filas(json)) TurnoCalendario.fromJson(fila)];
  }

  @override
  Future<TurnoCalendario> guardarTurno(TurnoCalendario turno) async {
    final json = await _enviar(
      'POST',
      _uriCrear('turnos'),
      cuerpo: turno.toJson(usuarioId: config.usuarioId),
    );
    final filas = _filas(json);
    return filas.isEmpty
        ? turno
        : TurnoCalendario.fromJson(filas.first, origen: OrigenDato.remoto);
  }

  @override
  Future<void> eliminarTurno(String id) =>
      _enviar('DELETE', _uriEliminar('turnos', id));
}
