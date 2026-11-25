import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/features/pictogramas/pantalla_auxilio_sos.dart';
import 'package:itsmylife/screens/entretenimiento.dart';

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
}
