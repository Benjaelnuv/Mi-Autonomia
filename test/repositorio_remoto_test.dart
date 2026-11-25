import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/data/calendario/configuracion_bd.dart';
import 'package:itsmylife/data/calendario/modelos_calendario.dart';
import 'package:itsmylife/data/calendario/repositorio_calendario.dart';
import 'package:itsmylife/data/calendario/repositorio_remoto.dart';

/// Prueba el conector con un servidor falso que imita a PostgREST/Supabase.
void main() {
  late HttpServer servidor;
  late RepositorioCalendarioRemoto repo;
  final peticiones = <HttpRequest>[];
  final cuerpos = <String>[];
  var fallar = false;

  setUp(() async {
    peticiones.clear();
    cuerpos.clear();
    fallar = false;
    servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servidor.listen((req) async {
      peticiones.add(req);
      cuerpos.add(await utf8.decoder.bind(req).join());
      final res = req.response..headers.contentType = ContentType.json;
      if (fallar) {
        res.statusCode = 500;
        res.write('{"message":"error"}');
      } else if (req.method == 'GET' && req.uri.path.endsWith('/eventos')) {
        res.write(
          jsonEncode([
            {
              'id': 'e1',
              'usuario_id': 'u1',
              'titulo': 'Control médico',
              'fecha': '2026-11-20',
              'hora': '08:30:00',
              'duracion_min': 45,
              'descripcion': null,
            },
          ]),
        );
      } else if (req.method == 'GET' && req.uri.path.endsWith('/turnos')) {
        res.write(
          jsonEncode([
            {
              'id': 't1',
              'titulo': 'Taller de cocina',
              'fecha': '2026-11-18',
              'hora_inicio': '09:00:00',
              'hora_fin': '13:00:00',
              'lugar': 'Fundación',
            },
          ]),
        );
      } else if (req.method == 'POST') {
        final fila = jsonDecode(cuerpos.last) as Map<String, dynamic>;
        res.statusCode = 201;
        res.write(
          jsonEncode([
            {...fila, 'id': 'nuevo-1'},
          ]),
        );
      } else {
        res.statusCode = 204;
      }
      await res.close();
    });
    repo = RepositorioCalendarioRemoto(
      ConfiguracionBaseDatos(
        urlBase: 'http://127.0.0.1:${servidor.port}/rest/v1',
        apiKey: 'clave',
        usuarioId: 'u1',
      ),
    );
  });

  tearDown(() => servidor.close(force: true));

  test('lee eventos del mes con filtros de PostgREST', () async {
    final eventos = await repo.obtenerEventos(
      DateTime(2026, 11, 1),
      DateTime(2026, 11, 30),
    );
    expect(eventos.length, 1);
    expect(eventos.first.title, 'Control médico');
    expect(eventos.first.time, const TimeOfDay(hour: 8, minute: 30));
    expect(eventos.first.duration, const Duration(minutes: 45));
    expect(eventos.first.origen, OrigenDato.remoto);

    final uri = peticiones.single.uri;
    expect(uri.queryParameters['usuario_id'], 'eq.u1');
    expect(uri.queryParametersAll['fecha'], [
      'gte.2026-11-01',
      'lte.2026-11-30',
    ]);
    expect(peticiones.single.headers.value('apikey'), 'clave');
  });

  test('lee turnos con horario y lugar', () async {
    final turnos = await repo.obtenerTurnos(
      DateTime(2026, 11, 1),
      DateTime(2026, 11, 30),
    );
    expect(turnos.single.title, 'Taller de cocina');
    expect(turnos.single.start, const TimeOfDay(hour: 9, minute: 0));
    expect(turnos.single.end, const TimeOfDay(hour: 13, minute: 0));
    expect(turnos.single.place, 'Fundación');
  });

  test('guarda un turno y usa el id que entrega la base de datos', () async {
    final guardado = await repo.guardarTurno(
      TurnoCalendario(
        date: DateTime(2026, 11, 25),
        start: const TimeOfDay(hour: 8, minute: 0),
        end: const TimeOfDay(hour: 12, minute: 30),
      ),
    );
    expect(guardado.id, 'nuevo-1');
    expect(guardado.origen, OrigenDato.remoto);
    final enviado = jsonDecode(cuerpos.single) as Map<String, dynamic>;
    expect(enviado['usuario_id'], 'u1');
    expect(enviado['fecha'], '2026-11-25');
    expect(enviado['hora_fin'], '12:30');
    expect(enviado.containsKey('id'), isFalse);
  });

  test('borra por id', () async {
    await repo.eliminarEvento('e1');
    expect(peticiones.single.method, 'DELETE');
    expect(peticiones.single.uri.queryParameters['id'], 'eq.e1');
  });

  test('si la base de datos falla lanza ErrorBaseDatos', () async {
    fallar = true;
    Object? error;
    try {
      await repo.obtenerEventos(DateTime(2026, 11, 1), DateTime(2026, 11, 30));
    } on ErrorBaseDatos catch (e) {
      error = e;
    }
    expect(error, isA<ErrorBaseDatos>());
  });
}
