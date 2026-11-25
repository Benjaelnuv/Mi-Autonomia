import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/mi_dia/adaptivo.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';
import 'package:itsmylife/screens/home.dart';

final DateTime kAhora = DateTime(2026, 11, 22, 20, 14);

ElementoTarea _tarea(String titulo, int hora, int minuto) => ElementoTarea(
  title: titulo,
  icon: Icons.star,
  color: Colors.blue,
  time: TimeOfDay(hour: hora, minute: minuto),
);

/// Datos del boceto, sin sprites (los assets no se cargan en estas pruebas).
void _cargarBoceto() {
  appState.tasks
    ..clear()
    ..addAll([
      _tarea('Tomar mis remedios', 20, 0),
      _tarea('Cenar', 20, 30),
      _tarea('Lavarme los dientes', 22, 0),
      _tarea('Ir a dormir', 22, 30),
    ]);
  appState.routines.clear();
}

Future<void> _abrir(
  WidgetTester tester, {
  required Size tamano,
  double escala = 1,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      scaffoldMessengerKey: messengerKey,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(escala)),
        child: child!,
      ),
      home: PantallaMiDia(ahora: () => kAhora, hablar: (_) async {}),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // El widget de Android se actualiza al marcar tareas.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('home_widget'),
          (_) async => true,
        );
    appState.accessibilityReduceMotion = false;
    _cargarBoceto();
  });

  tearDown(() {
    appState.tasks.clear();
    appState.accessibilityReduceMotion = false;
  });

  for (final tamano in const [Size(320, 568), Size(360, 640), Size(412, 915)]) {
    testWidgets('Mi día a ${tamano.width.toInt()}x${tamano.height.toInt()} '
        'con texto 2.0x: sin errores ni desbordes', (tester) async {
      await _abrir(tester, tamano: tamano, escala: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Mi día'), findsOneWidget);
      // "Tomar mis remedios" es un remedio por su título.
      expect(find.text('Ya los tomé'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Agregar a mi día'), 200);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tableta 800x1280 sin errores', (tester) async {
    await _abrir(tester, tamano: const Size(800, 1280));
    expect(tester.takeException(), isNull);
  });

  testWidgets('el contador del bloque incluye el ítem urgente', (
    tester,
  ) async {
    await _abrir(tester, tamano: const Size(412, 915));
    expect(find.text('0 de 4 completadas'), findsOneWidget);
    expect(find.textContaining('listas'), findsNothing);
  });

  testWidgets('con texto grande los botones pasan a columna', (tester) async {
    await _abrir(tester, tamano: const Size(412, 915));
    final hecho1 = tester.getTopLeft(find.text('Ya los tomé'));
    final posponer1 = tester.getTopLeft(find.text('En 10 min'));
    expect((hecho1.dy - posponer1.dy).abs(), lessThan(20)); // misma fila

    await _abrir(tester, tamano: const Size(412, 915), escala: 2);
    final hecho2 = tester.getTopLeft(find.text('Ya los tomé'));
    final posponer2 = tester.getTopLeft(find.text('En 10 min'));
    expect(posponer2.dy, greaterThan(hecho2.dy + 40)); // uno bajo el otro
  });

  testWidgets('tamaños táctiles mínimos', (tester) async {
    await _abrir(tester, tamano: const Size(360, 640));
    final principal = find.ancestor(
      of: find.text('Ya los tomé'),
      matching: find.byType(FilledButton),
    );
    expect(tester.getSize(principal).height, greaterThanOrEqualTo(56));

    final escuchar = find.ancestor(
      of: find.text('Escuchar'),
      matching: find.byType(OutlinedButton),
    );
    expect(tester.getSize(escuchar).height, greaterThanOrEqualTo(48));

    final check = find.bySemanticsLabel('Marcar Cenar como hecha');
    expect(tester.getSize(check).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(check).height, greaterThanOrEqualTo(48));
  });

  testWidgets('"Ya los tomé" marca, y "Deshacer" desmarca', (tester) async {
    await _abrir(tester, tamano: const Size(412, 915));
    final remedio = appState.tasks.first;

    await tester.tap(find.text('Ya los tomé'));
    await tester.pump();
    expect(remedio.done, isTrue);
    expect(find.text('Deshacer'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pump();
    expect(remedio.done, isFalse);
    expect(find.text('Deshacer'), findsNothing);
  });

  testWidgets('"En 10 min" saca el ítem de la tarjeta urgente', (
    tester,
  ) async {
    await _abrir(tester, tamano: const Size(412, 915));
    expect(find.text('Atrasado 14 minutos'), findsOneWidget);
    await tester.tap(find.text('En 10 min'));
    await tester.pump();
    expect(find.text('Atrasado 14 minutos'), findsNothing);
    // Cenar (20:30) no está dentro de los 15 min: no hay otra urgente.
    expect(find.text('Ya los tomé'), findsNothing);
  });

  testWidgets('reducir movimiento fuerza Duration.zero', (tester) async {
    appState.accessibilityReduceMotion = true;
    await _abrir(tester, tamano: const Size(412, 915));
    final animaciones = tester.widgetList<AnimatedSize>(
      find.byType(AnimatedSize),
    );
    expect(animaciones, isNotEmpty);
    for (final a in animaciones) {
      expect(a.duration, Duration.zero);
    }
  });

  testWidgets('otro día: sin tareas ni tarjeta urgente', (tester) async {
    await _abrir(tester, tamano: const Size(412, 915));
    await tester.tap(find.bySemanticsLabel('sábado 21'));
    await tester.pump();
    expect(find.text('Ya los tomé'), findsNothing);
    expect(find.text('Cenar'), findsNothing);
    expect(find.text('Este día no tienes rutinas ni eventos.'), findsOneWidget);
  });

  testWidgets('textoGrande sigue la escala de texto', (tester) async {
    late bool normal;
    late bool grande;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Builder(
              builder: (c) {
                normal = textoGrande(c);
                return const SizedBox();
              },
            ),
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Builder(
                builder: (c) {
                  grande = textoGrande(c);
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
    expect(normal, isFalse);
    expect(grande, isTrue);
  });

  test('la firma de PantallaInicio no cambia', () {
    void bloquear() {}
    final inicio = PantallaInicio(onLock: bloquear);
    expect(inicio.onLock, same(bloquear));
  });
}
