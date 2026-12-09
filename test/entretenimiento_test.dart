import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itsmylife/features/pictogramas/pantalla_auxilio_sos.dart';
import 'package:itsmylife/models/actividad_model.dart';
import 'package:itsmylife/screens/entretenimiento.dart';
import 'package:itsmylife/services/actividades_cache_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final llamadasUrl = <MethodCall>[];
  final frases = <String>[];

  setUp(() {
    llamadasUrl.clear();
    frases.clear();
    hablarTiempoLibre = (texto) async => frases.add(texto);
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    mensajero.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => 1,
    );
    // Si algo intentara llamar por teléfono, pasaría por url_launcher.
    mensajero.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (llamada) async {
        llamadasUrl.add(llamada);
        return true;
      },
    );
  });

  Future<void> abrir(WidgetTester tester, Size tamano, double escala) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: child!,
        ),
        home: const PantallaEntretenimiento(),
      ),
    );
    await tester.pump();
  }

  for (final tamano in const [Size(320, 568), Size(360, 640), Size(412, 915)]) {
    testWidgets('Mi tiempo libre a ${tamano.width.toInt()} dp con texto 2.0x',
        (tester) async {
      await abrir(tester, tamano, 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Salir'), findsOneWidget);
      expect(find.text('En casa'), findsOneWidget);
      expect(find.text('Necesito ayuda'), findsOneWidget);
    });
  }

  testWidgets('"Necesito ayuda" abre la pantalla SOS y no llama', (
    tester,
  ) async {
    await abrir(tester, const Size(412, 915), 1);
    await tester.tap(find.text('Necesito ayuda'));
    await tester.pumpAndSettle();
    expect(find.byType(PantallaAuxilioSos), findsOneWidget);
    expect(llamadasUrl, isEmpty);
  });

  testWidgets('ya no hay un botón que llame con un solo toque', (
    tester,
  ) async {
    await abrir(tester, const Size(412, 915), 1);
    expect(find.text('Llamar apoyo'), findsNothing);
  });

  testWidgets('"En casa" muestra los juegos y "Escuchar" lee el texto', (
    tester,
  ) async {
    await abrir(tester, const Size(412, 915), 1);
    await tester.tap(find.text('En casa'));
    await tester.pump();
    expect(find.text('Minecraft (Modo Creativo)'), findsOneWidget);
    await tester.ensureVisible(find.text('Escuchar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escuchar').first);
    await tester.pump();
    expect(frases, isNotEmpty);
    expect(frases.single, startsWith('Minecraft (Modo Creativo).'));
  });

  testWidgets('tamaño táctil de las opciones', (tester) async {
    await abrir(tester, const Size(360, 640), 1);
    for (final texto in ['Salir', 'En casa', 'Necesito ayuda']) {
      final opcion = find.ancestor(
        of: find.text(texto),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(opcion.first).height, greaterThanOrEqualTo(56));
    }
  });

  test('ActividadesCacheService guarda en caché y actualiza con Firestore', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ActividadesCacheService.actividadesDePrueba = null;

    final inicial = [
      const ActividadModel(
        id: 'pelicula-1',
        titulo: 'Mi Vecino Totoro',
        descripcion: 'Película tranquila y familiar.',
        categoria: 'peliculas',
        costo: 'bajo',
        duracionMin: 86,
        verificada: true,
        fuente: 'iTunes Chile',
      ),
    ];
    await ActividadesCacheService.guardarCache(inicial, prefs: prefs);

    final actualizacionMensual = [
      ...inicial,
      const ActividadModel(
        id: 'cipt-42',
        titulo: 'Stardew Valley Accessibility Review',
        descripcion: 'Guía de accesibilidad (Can I Play That?).',
        categoria: 'videojuegos',
        costo: 'bajo',
        duracionMin: 45,
        verificada: true,
        fuente: 'Can I Play That?',
      ),
    ];

    final emisiones = await ActividadesCacheService.streamConCache(
      fuenteRemota: Stream.value(actualizacionMensual),
      prefs: prefs,
    ).toList();

    expect(emisiones.length, 2);
    expect(emisiones.first.length, 1);
    expect(emisiones.last.length, 2);

    final cacheFinal = await ActividadesCacheService.cargarCache(prefs: prefs);
    expect(cacheFinal.length, 2);
    expect(cacheFinal.last.fuente, 'Can I Play That?');
  });

  testWidgets('En casa integra el catálogo de actividades con filtros', (
    tester,
  ) async {
    ActividadesCacheService.actividadesDePrueba = const [
      ActividadModel(
        id: 'p1',
        titulo: 'Intensamente',
        descripcion: 'Película sobre las emociones.',
        categoria: 'peliculas',
        costo: 'bajo',
        duracionMin: 95,
        verificada: true,
        fuente: 'iTunes Chile',
      ),
      ActividadModel(
        id: 'j1',
        titulo: 'Juego Accesible Demo',
        descripcion: 'Guía de accesibilidad.',
        categoria: 'videojuegos',
        costo: 'gratis',
        duracionMin: 30,
        verificada: true,
        fuente: 'FreeToGame',
      ),
    ];
    addTearDown(() => ActividadesCacheService.actividadesDePrueba = null);

    await abrir(tester, const Size(412, 915), 1);
    await tester.tap(find.text('En casa'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Más películas, juegos y actividades'),
      300,
    );
    expect(find.text('Intensamente'), findsOneWidget);
    expect(find.text('Juego Accesible Demo'), findsOneWidget);

    await tester.tap(find.text('Películas'));
    await tester.pump();
    expect(find.text('Intensamente'), findsOneWidget);
    expect(find.text('Juego Accesible Demo'), findsNothing);
  });
}
