import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'respuesta_asistente.dart';

/// Llamada HTTP al Worker del asistente.
///
/// - Un intento dura como máximo [tiempoEspera].
/// - Si la red falla o el servidor responde 5xx/429, reintenta una vez.
///   Un tiempo agotado no se reintenta, para no dejar a la persona esperando
///   el doble.
/// - Si llega otra consulta mientras una está en curso, devuelve la misma
///   (protección contra doble toque).
/// - Nunca lanza excepciones: siempre devuelve un [ResultadoConsulta].
class ClienteAsistente {
  ClienteAsistente({
    required this.endpoint,
    http.Client? cliente,
    this.tiempoEspera = kTiempoEsperaAsistente,
    this.esperaReintento = const Duration(milliseconds: 800),
  }) : _cliente = cliente ?? http.Client(),
       _clientePropio = cliente == null;

  final Uri endpoint;
  final Duration tiempoEspera;
  final Duration esperaReintento;
  final http.Client _cliente;
  final bool _clientePropio;

  Future<ResultadoConsulta>? _enCurso;

  Future<ResultadoConsulta> consultar(
    String mensaje, {
    Map<String, dynamic>? contexto,
  }) {
    final actual = _enCurso;
    if (actual != null) return actual;

    final futuro = _consultarConReintento(mensaje, contexto);
    _enCurso = futuro;
    unawaited(
      futuro.whenComplete(() {
        if (identical(_enCurso, futuro)) _enCurso = null;
      }),
    );
    return futuro;
  }

  Future<ResultadoConsulta> _consultarConReintento(
    String mensaje,
    Map<String, dynamic>? contexto,
  ) async {
    final (resultado, reintentable) = await _intentar(mensaje, contexto);
    if (!reintentable) return resultado;
    await Future<void>.delayed(esperaReintento);
    final (segundo, _) = await _intentar(mensaje, contexto);
    return segundo;
  }

  Future<(ResultadoConsulta, bool)> _intentar(
    String mensaje,
    Map<String, dynamic>? contexto,
  ) async {
    try {
      final cuerpo = <String, dynamic>{
        'mensaje': mensaje,
        if (contexto != null && contexto.isNotEmpty) 'contexto': contexto,
      };
      final respuesta = await _cliente
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode(cuerpo),
          )
          .timeout(tiempoEspera);

      final estado = respuesta.statusCode;
      if (estado >= 500 || estado == 429) {
        debugPrint('Asistente: HTTP $estado, se puede reintentar.');
        return (const ConsultaFallida(TipoFallo.respuestaInvalida), true);
      }
      if (estado < 200 || estado >= 300) {
        debugPrint('Asistente: HTTP $estado.');
        return (const ConsultaFallida(TipoFallo.respuestaInvalida), false);
      }

      // bodyBytes + utf8: si el Worker no declara charset, `body` se leería
      // como latin1 y las tildes llegarían rotas.
      final dynamic datos;
      try {
        datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      } on FormatException catch (error) {
        debugPrint('Asistente: JSON inválido ($error).');
        return (const ConsultaFallida(TipoFallo.respuestaInvalida), false);
      }

      switch (validarRespuestaAsistente(datos)) {
        case RespuestaValida(:final texto):
          return (ConsultaExitosa(texto), false);
        case RespuestaInvalida(:final motivo):
          debugPrint('Asistente: respuesta descartada ($motivo).');
          return (const ConsultaFallida(TipoFallo.respuestaInvalida), false);
      }
    } on TimeoutException {
      debugPrint('Asistente: tiempo de espera agotado.');
      return (const ConsultaFallida(TipoFallo.tiempoAgotado), false);
    } on http.ClientException catch (error) {
      // En http ^1.x los errores de socket también llegan como ClientException.
      debugPrint('Asistente: sin conexión ($error).');
      return (const ConsultaFallida(TipoFallo.sinConexion), true);
    } catch (error) {
      debugPrint('Asistente: error inesperado ($error).');
      return (const ConsultaFallida(TipoFallo.respuestaInvalida), false);
    }
  }

  /// Cierra el cliente HTTP solo si lo creó esta clase.
  void cerrar() {
    if (_clientePropio) _cliente.close();
  }
}
