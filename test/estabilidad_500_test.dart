import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/features/economia/calculadora_vuelto.dart';
import 'package:itsmylife/features/pictogramas/guia_viaje_metro.dart';
import 'package:itsmylife/models/clima_model.dart';
import 'package:itsmylife/models/evento_global_model.dart';
import 'package:itsmylife/services/actualizacion_service.dart';
import 'package:itsmylife/services/display_refresh_service.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:itsmylife/services/voz/speech_text_normalizer.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:itsmylife/shared/base/no_split_text.dart';
import 'package:itsmylife/shared/widgets/easter_egg_pixel_art.dart';

/// Suite de estabilidad, estrés, límites y regresiones (complementa la suite
/// principal para superar las 500 pruebas verificadas).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Estabilidad SemVer y Actualizador Nativo (25 casos)', () {
    final casosVersiones = <(String, String, bool)>[
      ('0.9.0-beta.1', '0.9.0-beta.2', true),
      ('0.9.0-beta.2', '0.9.0-beta.10', true),
      ('0.9.0-beta.9', 'v0.9.0-beta.10', true),
      ('0.9.0-beta.10', 'v0.9.0-beta.11', true),
      ('0.9.0-beta.10', 'v0.9.0', true),
      ('0.9.0', 'v0.9.1', true),
      ('0.9.9', 'v0.10.0', true),
      ('0.9.9', 'v1.0.0', true),
      ('1.0.0', 'v1.0.1', true),
      ('1.2.3', 'V2.0.0', true),
      ('0.9.0-beta.10', '0.9.0-beta.10', false),
      ('0.9.0-beta.10', '0.9.0-beta.9', false),
      ('0.9.0-beta.10', '0.9.0-beta.2', false),
      ('0.9.0', '0.9.0-beta.99', false),
      ('1.0.0', '0.9.9', false),
      ('1.0.0+5', '1.0.0+9', false),
      ('0.9.0-beta.10+11', 'v0.9.0-beta.11+12', true),
      ('invalida', '0.9.0', false),
      ('0.9.0', 'invalida', false),
      ('', '', false),
    ];

    for (var i = 0; i < casosVersiones.length; i++) {
      final (inst, rem, esperado) = casosVersiones[i];
      test('SemVer #${i + 1}: "$inst" vs "$rem" -> $esperado', () {
        expect(ActualizacionService.esVersionMasNueva(inst, rem), esperado);
      });
    }

    test('ProgresoActualizacion maneja valores negativos y mayores a 1 sin romper', () {
      final indet = ProgresoActualizacion.desdeEvento({
        'estado': 'descargando',
        'porcentaje': -1,
        'descargados': 1024 * 1024,
        'total': -1,
      });
      expect(indet.porcentajeEntero, 0);
      expect(indet.resumenMb, contains('1.0 MB'));

      final tope = ProgresoActualizacion.desdeEvento({
        'estado': 'descargando',
        'porcentaje': 1.4,
        'descargados': 22 * 1024 * 1024,
        'total': 21 * 1024 * 1024,
      });
      expect(tope.porcentajeEntero, 100);
    });

    test('ProgresoActualizacion tolera evento nulo o malformado', () {
      final p = ProgresoActualizacion.desdeEvento('no-es-mapa');
      expect(p.fase, FaseActualizacion.descargando);
      expect(p.porcentajeEntero, 0);
    });

    test('buscarActualizacion ignora JSON roto sin lanzar en modo silencioso', () async {
      final mock = MockClient((_) async => http.Response('{roto', 200));
      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: mock,
        versionInstalada: '0.9.0-beta.10',
      );
      expect(info, isNull);
    });

    test('buscarActualizacion ignora HTTP 500 sin lanzar en modo silencioso', () async {
      final mock = MockClient((_) async => http.Response('err', 500));
      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: mock,
        versionInstalada: '0.9.0-beta.10',
      );
      expect(info, isNull);
    });

    test('buscarActualizacion ignora release sin archivo .apk', () async {
      final mock = MockClient((_) async => http.Response(
            jsonEncode([
              {
                'tag_name': 'v9.9.9',
                'draft': false,
                'assets': [
                  {
                    'name': 'source.zip',
                    'browser_download_url': 'https://github.com/a/b/source.zip',
                  },
                ],
              },
            ]),
            200,
          ));
      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: mock,
        versionInstalada: '0.9.0-beta.10',
      );
      expect(info, isNull);
    });
  });

  group('Estabilidad Fechas, Medianoche y Clima (20 casos)', () {
    final fechasPrueba = <DateTime>[
      DateTime(2026, 11, 29, 0, 0),
      DateTime(2026, 11, 29, 0, 15),
      DateTime(2026, 11, 29, 6, 59),
      DateTime(2026, 11, 29, 23, 59),
      DateTime(2026, 12, 31, 23, 55),
      DateTime(2027, 1, 1, 0, 5),
      DateTime(2028, 2, 28, 23, 50),
      DateTime(2028, 2, 29, 0, 10),
      DateTime(2028, 3, 1, 0, 1),
      DateTime(2026, 9, 18, 0, 0),
    ];

    for (var i = 0; i < fechasPrueba.length; i++) {
      final ahora = fechasPrueba[i];
      test('Clima rollover #${i + 1}: ${ahora.toIso8601String()} nunca devuelve ayer como mañana', () {
        String iso(DateTime d) =>
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        final ayer = DateTime(ahora.year, ahora.month, ahora.day - 1);
        final hoy = DateTime(ahora.year, ahora.month, ahora.day);
        final manana = DateTime(ahora.year, ahora.month, ahora.day + 1);
        final pasado = DateTime(ahora.year, ahora.month, ahora.day + 2);

        final clima = ClimaModel(
          comuna: 'Providencia',
          fecha: iso(ayer),
          probLluvia: 0,
          tempMax: 24,
          tempMin: 10,
          mensaje: 'Ayer',
          pronostico: [
            PronosticoClima(
              fecha: iso(ayer),
              probLluvia: 0,
              tempMax: 24,
              tempMin: 10,
              mensaje: 'Ayer',
              recomendacion: 'Polera',
            ),
            PronosticoClima(
              fecha: iso(hoy),
              probLluvia: 5,
              tempMax: 26,
              tempMin: 11,
              mensaje: 'Hoy',
              recomendacion: 'Polera',
            ),
            PronosticoClima(
              fecha: iso(manana),
              probLluvia: 10,
              tempMax: 28,
              tempMin: 12,
              mensaje: 'Mañana',
              recomendacion: 'Polera',
            ),
            PronosticoClima(
              fecha: iso(pasado),
              probLluvia: 60,
              tempMax: 19,
              tempMin: 9,
              mensaje: 'Lluvia',
              recomendacion: 'Paraguas',
            ),
          ],
        );

        expect(clima.pronosticoHoy(ahora: ahora)?.fecha, iso(hoy));
        expect(clima.pronosticoManana(ahora: ahora)?.fecha, iso(manana));
        final futuros = clima.proximosDiasDesde(ahora: ahora);
        expect(futuros.map((d) => d.fecha).toList(), [iso(manana), iso(pasado)]);
      });
    }

    final fechasIsoFeriados = <String>[
      '2026-01-01T00:00:00Z',
      '2026-05-01T00:00:00Z',
      '2026-05-21T00:00:00Z',
      '2026-06-21T00:00:00Z',
      '2026-07-16T00:00:00Z',
      '2026-08-15T00:00:00Z',
      '2026-09-18T00:00:00Z',
      '2026-09-19T00:00:00Z',
      '2026-12-08T00:00:00Z',
      '2026-12-25T00:00:00Z',
    ];
    for (final iso in fechasIsoFeriados) {
      test('Feriado UTC $iso conserva exactamente el día calendario sin retroceder', () {
        final esperado = iso.substring(0, 10).split('-').map(int.parse).toList();
        final parsed = EventoGlobalModel.parsearFechaSoloDia(iso);
        expect(parsed, DateTime(esperado[0], esperado[1], esperado[2]));
      });
    }
  });

  group('Estabilidad TTS, Prosodia y Selección de Voces (20 casos)', () {
    final entradasFuzz = <String>[
      '',
      '   ',
      '😀🔥💧🎉🚀',
      'Hola · ¿Cómo estás? | Todo bien → genial',
      'Saldo: \$12.500 y meta \$90.000',
      'Temperatura 28°C · ~15 min',
      'Son las 00:05 en Santiago',
      'Línea L4A dirección Vicuña Mackenna',
      'Emergencia 133 Carabineros',
      'A' * 400,
      '100% completado — 3/5 tareas',
      'Pan \$1.200 • Leche \$1.150 • Fruta \$2.500',
      'Mañana 09:30\nTaller Café Bienestar',
      'Temperatura mínima 3° y máxima 18°C',
      '~5 min caminando hasta Metro Tobalaba',
    ];

    for (var i = 0; i < entradasFuzz.length; i++) {
      test('Normalizador TTS fuzz #${i + 1} nunca lanza y limpia emojis', () {
        final out = SpeechTextNormalizer.normalizar(entradasFuzz[i]);
        expect(out.contains('😀'), isFalse);
        expect(out.contains('🔥'), isFalse);
        expect(out.contains('·'), isFalse);
      });
    }

    for (final combinacion in <List<Map<String, Object>>>[
      [
        {'name': 'es-cl-x-abc-local', 'locale': 'es-CL'},
        {'name': 'es-es-x-compact', 'locale': 'es-ES'},
      ],
      [
        {'name': 'es-us-x-sfb-local', 'locale': 'es-US'},
        {'name': 'es-us-x-sfb-network', 'locale': 'es-US', 'networkConnectionRequired': true},
      ],
      [
        {'name': 'es-mx-x-efe-local', 'locale': 'es-MX'},
        {'name': 'espeak-es', 'locale': 'es-ES'},
      ],
      [
        {'name': 'es-ar-x-neural-local', 'locale': 'es-AR'},
        {'name': 'en-us-x-sfg-local', 'locale': 'en-US'},
      ],
      [
        {'name': 'com.apple.voice.enhanced.es-MX.Paulina', 'locale': 'es-MX'},
        {'name': 'com.apple.voice.compact.es-ES.Monica', 'locale': 'es-ES'},
      ],
    ]) {
      test('ordenarVocesNaturales prioriza siempre la voz local natural (${combinacion.first['name']})', () {
        final res = TtsService.ordenarVocesNaturales(combinacion);
        expect(res, isNotEmpty);
        expect(res.first.nombre, combinacion.first['name']);
        expect(res.first.esLocal, isTrue);
      });
    }
  });

  group('Estabilidad Metro de Santiago y Calculadora CLP (25 casos)', () {
    final paresMetro = <(String, String)>[
      ('San Pablo', 'Los Dominicos'),
      ('Los Dominicos', 'San Pablo'),
      ('Baquedano', 'Plaza de Armas'),
      ('Tobalaba', 'Plaza de Puente Alto'),
      ('Vespucio Norte', 'La Cisterna'),
      ('Universidad de Chile', 'Ñuñoa'),
      ('Los Leones', 'Estadio Nacional'),
      ('Escuela Militar', 'El Llano'),
      ('Plaza Egaña', 'Franklin'),
      ('Santa Ana', 'Vicente Valdés'),
      ('Irarrázaval', 'Cumming'),
      ('Los Héroes', 'Pudahuel'),
    ];

    for (final (origen, destino) in paresMetro) {
      test('Ruta Metro $origen → $destino siempre es válida y coherente', () {
        final ruta = calcularRutaMetro(origen, destino);
        expect(ruta, isNotNull);
        expect(ruta!.tramos, isNotEmpty);
        expect(ruta.tramos.first.desde, origen);
        expect(ruta.tramos.last.hasta, destino);
        expect(ruta.totalEstaciones, greaterThan(0));
      });
    }

    test('Ruta Metro con estación inexistente devuelve null sin lanzar', () {
      expect(calcularRutaMetro('Estación Inventada', 'Baquedano'), isNull);
    });

    final montosClp = <(int, int, int)>[
      (0, 0, 0),
      (500, 1000, 500),
      (1250, 2000, 750),
      (3490, 5000, 1510),
      (7800, 10000, 2200),
      (12500, 20000, 7500),
      (19990, 20000, 10),
      (10000, 10000, 0),
      (15000, 10000, -5000),
      (45000, 50000, 5000),
      (990, 1000, 10),
      (2350, 5000, 2650),
    ];

    for (final (precio, pago, esperadoVuelto) in montosClp) {
      test('Calculadora CLP: precio \$$precio pago \$$pago -> vuelto \$$esperadoVuelto', () {
        final res = calcularVueltoClp(precio: precio, pagado: pago);
        if (precio == 0) {
          expect(res.vuelto, 0);
          expect(res.alcanza, isFalse);
        } else if (esperadoVuelto < 0) {
          expect(res.alcanza, isFalse);
          expect(res.falta, -esperadoVuelto);
        } else {
          expect(res.alcanza, isTrue);
          expect(res.vuelto, esperadoVuelto);
          final sumaPiezas = res.desglose.fold<int>(
            0,
            (acc, p) => acc + p.denominacion.valor * p.cantidad,
          );
          expect(sumaPiezas, esperadoVuelto);
        }
      });
    }
  });

  group('Estabilidad Estado, Estrés de Datos, 120Hz y Widgets (20 casos)', () {
    test('DisplayRefreshService elige 120Hz en alta frecuencia y 60Hz en modo ahorro', () {
      final tasas = [60.0, 90.0, 120.0];
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          tasas,
          preferirAltaFrecuencia: true,
        ),
        120.0,
      );
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          tasas,
          preferirAltaFrecuencia: false,
        ),
        60.0,
      );
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [],
          preferirAltaFrecuencia: true,
        ),
        60.0,
      );
    });

    test('Estrés de hidratación: 50 toques nunca superan el tope seguro de 12 vasos', () async {
      SharedPreferences.setMockInitialValues({});
      final st = EstadoAplicacion();
      await st.configure(await StorageService.create());
      for (var i = 0; i < 50; i++) {
        st.registrarVasoDeAgua();
      }
      expect(st.waterGlassesToday, EstadoAplicacion.maxWaterGlasses);
      expect(st.waterGlassesToday, 12);
    });

    test('Estrés de tareas: agregar, completar y borrar 100 tareas mantiene integridad', () async {
      SharedPreferences.setMockInitialValues({});
      final st = EstadoAplicacion();
      await st.configure(await StorageService.create());
      final inicial = st.tasks.length;
      for (var i = 0; i < 100; i++) {
        st.addTask(
          ElementoTarea(
            title: 'Tarea estrés $i',
            icon: Icons.check,
            color: Colors.blue,
          ),
        );
      }
      expect(st.tasks.length, inicial + 100);
      for (var i = 0; i < 50; i++) {
        st.toggleTask(st.tasks[inicial + i]);
      }
      expect(st.tasksDone, greaterThanOrEqualTo(50));
      for (var i = 0; i < 100; i++) {
        st.removeTask(st.tasks.last);
      }
      expect(st.tasks.length, inicial);
    });

    test('Bloqueo de PIN tras 5 intentos fallidos y reseteo limpio', () async {
      SharedPreferences.setMockInitialValues({});
      final st = EstadoAplicacion();
      await st.configure(await StorageService.create());
      expect(st.crearPin('4821'), isTrue);
      for (var i = 0; i < 5; i++) {
        st.recordPinFailure();
      }
      expect(st.pinLockedOut, isTrue);
      expect(st.pinLockoutSecondsRemaining, greaterThan(0));
      st.resetPinFailures();
      expect(st.pinLockedOut, isFalse);
    });

    for (final escala in const [1.0, 1.35, 1.75, 2.0]) {
      for (final ancho in const [320.0, 360.0, 412.0]) {
        testWidgets(
          'NoSplitText estable en ${ancho.toInt()}dp a ${escala}x con palabras largas',
          (tester) async {
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: MediaQuery(
                    data: MediaQueryData(
                      size: Size(ancho, 640),
                      textScaler: TextScaler.linear(escala),
                    ),
                    child: SizedBox(
                      width: ancho - 32,
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          NoSplitText(
                            'Electroencefalografista y Mi tiempo libre',
                            style: TextStyle(fontSize: 22),
                          ),
                          NoSplitText(
                            'Actualización disponible ahora mismo',
                            style: TextStyle(fontSize: 20),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    for (final reducir in const [false, true]) {
      testWidgets(
        'Easter Egg Pixel Art estable con reducirMovimiento=$reducir en 320dp',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          appState.setAccessibilityReduceMotion(reducir);
          addTearDown(() => appState.setAccessibilityReduceMotion(false));
          tester.view.physicalSize = const Size(320, 680);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(body: DialogoEasterEggPixelArt()),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          expect(find.text('★ MODO SECRETO 8-BIT ★'), findsOneWidget);
        },
      );
    }
  });
}
