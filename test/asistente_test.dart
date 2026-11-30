import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:itsmylife/features/asistente/cliente_asistente.dart';
import 'package:itsmylife/features/asistente/respuesta_asistente.dart';
import 'package:itsmylife/models/clima_model.dart';
import 'package:itsmylife/models/evento_global_model.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/screens/asistente_screen.dart';
import 'package:itsmylife/services/asistente_service.dart';

final Uri _endpoint = Uri.parse('https://asistente.test/');

/// Respuesta JSON en UTF-8 sin charset en la cabecera, como podría
/// mandarla el Worker.
http.Response _json(Object cuerpo, [int estado = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(cuerpo)),
  estado,
  headers: const {'content-type': 'application/json'},
);

ClienteAsistente _cliente(
  MockClientHandler manejador, {
  Duration tiempoEspera = kTiempoEsperaAsistente,
}) => ClienteAsistente(
  endpoint: _endpoint,
  cliente: MockClient(manejador),
  tiempoEspera: tiempoEspera,
  esperaReintento: Duration.zero,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => 1,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  group('validarRespuestaAsistente', () {
    test('acepta texto con contenido y lo recorta', () {
      final r = validarRespuestaAsistente({'respuesta': '  Hola, ¿cómo estás?  '});
      expect(r, isA<RespuestaValida>());
      expect((r as RespuestaValida).texto, 'Hola, ¿cómo estás?');
    });

    test('acepta un String ya extraído', () {
      expect(validarRespuestaAsistente('Lleva paraguas.'), isA<RespuestaValida>());
    });

    test('rechaza null, campo nulo y campo ausente', () {
      expect(validarRespuestaAsistente(null), isA<RespuestaInvalida>());
      expect(
        validarRespuestaAsistente({'respuesta': null}),
        isA<RespuestaInvalida>(),
      );
      expect(validarRespuestaAsistente({'otro': 'x'}), isA<RespuestaInvalida>());
    });

    test('rechaza vacío, solo espacios y solo puntuación', () {
      for (final texto in ['', '   ', '\n\t', '...', '¿?¡!', '— …']) {
        expect(
          validarRespuestaAsistente({'respuesta': texto}),
          isA<RespuestaInvalida>(),
          reason: 'debería rechazar "$texto"',
        );
      }
    });

    test('rechaza "null", "undefined" y valores que no son texto', () {
      for (final valor in ['null', 'NULL', 'undefined', 42, true, ['a']]) {
        expect(
          validarRespuestaAsistente({'respuesta': valor}),
          isA<RespuestaInvalida>(),
          reason: 'debería rechazar $valor',
        );
      }
    });

    test('rechaza JSON crudo y trazas de error', () {
      for (final texto in [
        '{"respuesta":"hola"}',
        '[1, 2]',
        'TypeError: Cannot read properties of undefined',
        'Exception: fallo',
        '#0      main (file:///app/main.dart:10:3)',
        'at handler (worker.js:12:5)',
      ]) {
        expect(
          validarRespuestaAsistente({'respuesta': texto}),
          isA<RespuestaInvalida>(),
          reason: 'debería rechazar "$texto"',
        );
      }
    });

    test('no confunde una frase normal con una traza', () {
      expect(
        validarRespuestaAsistente(
          'Si ves un error en la app, pide apoyo a tu persona de confianza.',
        ),
        isA<RespuestaValida>(),
      );
    });

    test('los mensajes de falla son los textos acordados', () {
      expect(
        mensajeDeFallo(TipoFallo.sinConexion),
        'No tengo internet ahora. Revisa tu conexión e inténtalo de nuevo.',
      );
      expect(
        mensajeDeFallo(TipoFallo.respuestaInvalida),
        'No pude responder esta vez. ¿Lo intentamos otra vez?',
      );
      expect(
        mensajeDeFallo(TipoFallo.tiempoAgotado),
        'Estoy tardando mucho. Inténtalo de nuevo.',
      );
    });
  });

  group('ClienteAsistente', () {
    test('respuesta válida: devuelve el texto con tildes intactas', () async {
      late Map<String, dynamic> enviado;
      final cliente = _cliente((pedido) async {
        enviado = jsonDecode(pedido.body) as Map<String, dynamic>;
        return _json({'respuesta': 'Mañana habrá sol en Providencia.'});
      });

      final r = await cliente.consultar('hola', contexto: {'a': 1});

      expect(r, isA<ConsultaExitosa>());
      expect((r as ConsultaExitosa).texto, 'Mañana habrá sol en Providencia.');
      expect(enviado['mensaje'], 'hola');
      expect(enviado['contexto'], {'a': 1});
    });

    test('respuesta vacía → respuestaInvalida, sin reintento', () async {
      var llamadas = 0;
      final cliente = _cliente((_) async {
        llamadas++;
        return _json({'respuesta': '   '});
      });
      final r = await cliente.consultar('hola');
      expect((r as ConsultaFallida).tipo, TipoFallo.respuestaInvalida);
      expect(llamadas, 1);
    });

    test('respuesta null → respuestaInvalida', () async {
      final cliente = _cliente((_) async => _json({'respuesta': null}));
      final r = await cliente.consultar('hola');
      expect((r as ConsultaFallida).tipo, TipoFallo.respuestaInvalida);
    });

    test('JSON roto → respuestaInvalida', () async {
      final cliente = _cliente((_) async => http.Response('{"respuesta": ', 200));
      final r = await cliente.consultar('hola');
      expect((r as ConsultaFallida).tipo, TipoFallo.respuestaInvalida);
    });

    test('tiempo agotado → tiempoAgotado, sin reintento', () async {
      var llamadas = 0;
      final cliente = _cliente((_) {
        llamadas++;
        return Completer<http.Response>().future; // nunca responde
      }, tiempoEspera: const Duration(milliseconds: 50));
      final r = await cliente.consultar('hola');
      expect((r as ConsultaFallida).tipo, TipoFallo.tiempoAgotado);
      expect(llamadas, 1);
    });

    test('sin red → reintenta una vez y luego sinConexion', () async {
      var llamadas = 0;
      final cliente = _cliente((_) async {
        llamadas++;
        throw http.ClientException('Failed host lookup');
      });
      final r = await cliente.consultar('hola');
      expect((r as ConsultaFallida).tipo, TipoFallo.sinConexion);
      expect(llamadas, 2);
    });

    test('falla de red pasajera → el reintento responde', () async {
      var llamadas = 0;
      final cliente = _cliente((_) async {
        llamadas++;
        if (llamadas == 1) throw http.ClientException('Connection reset');
        return _json({'respuesta': 'Listo.'});
      });
      final r = await cliente.consultar('hola');
      expect((r as ConsultaExitosa).texto, 'Listo.');
      expect(llamadas, 2);
    });

    test('HTTP 503 se reintenta; HTTP 400 no', () async {
      var llamadas = 0;
      final con503 = _cliente((_) async {
        llamadas++;
        return http.Response('caído', 503);
      });
      expect(await con503.consultar('hola'), isA<ConsultaFallida>());
      expect(llamadas, 2);

      llamadas = 0;
      final con400 = _cliente((_) async {
        llamadas++;
        return http.Response('mal', 400);
      });
      expect(await con400.consultar('hola'), isA<ConsultaFallida>());
      expect(llamadas, 1);
    });

    test('doble toque: una sola llamada y el mismo resultado', () async {
      var llamadas = 0;
      final respuesta = Completer<http.Response>();
      final cliente = _cliente((_) {
        llamadas++;
        return respuesta.future;
      });

      final primero = cliente.consultar('hola');
      final segundo = cliente.consultar('hola');
      expect(identical(primero, segundo), isTrue);

      respuesta.complete(_json({'respuesta': 'Una vez.'}));
      expect(((await primero) as ConsultaExitosa).texto, 'Una vez.');
      expect(llamadas, 1);

      // Terminada la consulta, se puede preguntar de nuevo.
      final nuevo = Completer<http.Response>();
      final cliente2 = _cliente((_) {
        llamadas++;
        return nuevo.future;
      });
      final tercero = cliente2.consultar('otra');
      nuevo.complete(_json({'respuesta': 'Otra vez.'}));
      expect(await tercero, isA<ConsultaExitosa>());
    });
  });

  group('AsistentePopUp', () {
    Future<void> abrir(WidgetTester tester, MockClientHandler manejador) async {
      final servicio = AsistenteService(cliente: _cliente(manejador));
      // Estas pruebas usan el asistente con internet: se da el permiso.
      appState
        ..asistenteConsentimiento = true
        ..asistenteModoManual = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsistentePopUp(
              esPantallaCompleta: true,
              asistente: servicio,
              climaStream: const Stream<ClimaModel?>.empty(),
              feriadosStream: const Stream<List<EventoGlobalModel>>.empty(),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> preguntar(WidgetTester tester, String texto) async {
      await tester.enterText(find.byType(TextField), texto);
      await tester.tap(find.byTooltip('Enviar pregunta escrita'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('sin red: muestra el mensaje y "Intentar de nuevo"; '
        'al reintentar aparece la respuesta', (tester) async {
      var hayRed = false;
      await abrir(tester, (_) async {
        if (!hayRed) throw http.ClientException('sin red');
        return _json({'respuesta': 'Hola, aquí estoy.'});
      });

      await preguntar(tester, 'hola gatito');
      expect(
        find.text(
          'No tengo internet ahora. Revisa tu conexión e inténtalo de nuevo.',
        ),
        findsOneWidget,
      );
      final boton = find.widgetWithText(FilledButton, 'Intentar de nuevo');
      expect(boton, findsOneWidget);
      expect(tester.getSize(boton).height, greaterThanOrEqualTo(56));

      hayRed = true;
      await tester.tap(boton);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Hola, aquí estoy.'), findsOneWidget);
      expect(find.text('Escuchar'), findsOneWidget);
      expect(find.text('Intentar de nuevo'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('respuesta inválida nunca muestra "null"', (tester) async {
      await abrir(tester, (_) async => _json({'respuesta': 'null'}));
      await preguntar(tester, 'hola gatito');
      expect(find.text('null'), findsNothing);
      expect(
        find.text('No pude responder esta vez. ¿Lo intentamos otra vez?'),
        findsOneWidget,
      );
    });

    testWidgets('doble toque en un botón rápido hace una sola llamada', (
      tester,
    ) async {
      var llamadas = 0;
      await abrir(tester, (_) async {
        llamadas++;
        return _json({'respuesta': 'Ponte chaqueta.'});
      });
      final boton = find.text('¿Qué ropa me pongo hoy?');
      await tester.ensureVisible(boton);
      await tester.pump();
      await tester.tap(boton);
      await tester.tap(boton);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(llamadas, 1);
      expect(find.text('Ponte chaqueta.'), findsOneWidget);
    });

    testWidgets('si la voz falla, el texto igual se ve', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'),
            (_) async => throw PlatformException(code: 'tts'),
          );
      await abrir(tester, (_) async => _json({'respuesta': 'Todo bien.'}));
      await preguntar(tester, 'hola gatito');
      await tester.ensureVisible(find.text('Escuchar'));
      await tester.tap(find.text('Escuchar'));
      await tester.pump();
      expect(find.text('Todo bien.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'sin conexión muestra banner, no alucina clima en caché y responde datos del teléfono',
      (tester) async {
        final sinRed = ValueNotifier<bool>(false);
        addTearDown(sinRed.dispose);
        final servicio = AsistenteService(
          cliente: _cliente((_) async => throw http.ClientException('sin red')),
        );
        appState
          ..asistenteConsentimiento = true
          ..asistenteModoManual = false;

        final climaViejo = ClimaModel(
          comuna: 'Providencia',
          fecha: '2026-11-28',
          tempMin: 10,
          tempMax: 25,
          probLluvia: 0,
          mensaje: 'Soleado en caché',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AsistentePopUp(
                esPantallaCompleta: true,
                asistente: servicio,
                climaStream: Stream<ClimaModel?>.value(climaViejo),
                feriadosStream: const Stream<List<EventoGlobalModel>>.empty(),
                estadoConexion: sinRed,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('asistente_banner_sin_conexion')),
          findsOneWidget,
        );
        expect(find.text('Sin conexión a internet'), findsOneWidget);

        await preguntar(tester, '¿Cómo está el clima hoy?');
        expect(find.textContaining('Soleado en caché'), findsNothing);
        expect(
          find.text(
            'No tengo internet ahora. Revisa tu conexión e inténtalo de nuevo.',
          ),
          findsOneWidget,
        );

        await preguntar(tester, '¿Cómo voy con mi meta de agua?');
        expect(
          find.textContaining('Sin conexión (datos de tu teléfono):'),
          findsOneWidget,
        );
      },
    );
  });
}
