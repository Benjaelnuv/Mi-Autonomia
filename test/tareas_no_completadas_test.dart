import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/mi_dia/mi_dia_logica.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';
import 'package:itsmylife/services/phone_notification_service.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const homeWidgetChannel = MethodChannel('home_widget');
  final secureValues = <String, String>{};

  setUp(() {
    secureValues.clear();
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(secureChannel, (call) async {
      switch (call.method) {
        case 'read':
          return secureValues[call.arguments['key'] as String];
        case 'write':
          secureValues[call.arguments['key'] as String] =
              call.arguments['value'] as String;
          return null;
        case 'delete':
          secureValues.remove(call.arguments['key'] as String);
          return null;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(homeWidgetChannel, (_) async => true);
    appState
      ..accessibilityReduceMotion = true
      ..accessibilityHighContrast = false;
    appState.tasks.clear();
    appState.routines.clear();
    appState.calendarEvents.clear();
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(secureChannel, null);
    messenger.setMockMethodCallHandler(homeWidgetChannel, null);
    appState.tasks.clear();
    appState.routines.clear();
    appState.calendarEvents.clear();
    appState.accessibilityReduceMotion = false;
  });

  test('tarea de ayer no completada no se repite hoy y muestra "No completada" ayer', () {
    final ahora = DateTime(2026, 11, 22, 10, 0);
    final ayer = DateTime(2026, 11, 21);
    final tareaAyer = ElementoTarea(
      title: 'Ordenar mi pieza',
      icon: Icons.cleaning_services,
      color: Colors.green,
      time: const TimeOfDay(hour: 16, minute: 0),
      fecha: ayer,
      done: false,
    );

    final itemsHoy = itemsDelDia(
      dia: DateTime(ahora.year, ahora.month, ahora.day),
      ahora: ahora,
      tareas: [tareaAyer],
      rutinas: const [],
      eventos: const [],
    );
    expect(itemsHoy, isEmpty);

    final itemsAyer = itemsDelDia(
      dia: ayer,
      ahora: ahora,
      tareas: [tareaAyer],
      rutinas: const [],
      eventos: const [],
    );
    expect(itemsAyer, hasLength(1));
    expect(
      estadoDe(itemsAyer.single, ahora, esDiaPasado: true),
      EstadoItem.noCompletado,
    );
    expect(
      textoFila(itemsAyer.single, ahora, esHoy: false, esDiaPasado: true),
      '16:00 · No completada',
    );
  });

  testWidgets(
    'PantallaMiDia muestra aviso de días anteriores, permite Ocultar y Pasar a hoy',
    (tester) async {
      final ahora = DateTime(2026, 11, 22, 10, 0);
      final ayer = DateTime(2026, 11, 21);
      final tareaOcultable = ElementoTarea(
        title: 'Regar plantas',
        icon: Icons.star,
        color: Colors.green,
        time: const TimeOfDay(hour: 11, minute: 0),
        fecha: ayer,
        done: false,
      );
      final tareaMovible = ElementoTarea(
        title: 'Llamar a mamá',
        icon: Icons.phone,
        color: Colors.blue,
        fecha: ayer,
        done: false,
      );
      appState.tasks.addAll([tareaOcultable, tareaMovible]);

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: messengerKey,
          home: PantallaMiDia(ahora: () => ahora, hablar: (_) async {}),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('mi_dia_no_completadas_anteriores')),
        findsOneWidget,
      );
      expect(find.text('No completadas de días anteriores'), findsOneWidget);
      expect(find.text('Regar plantas'), findsOneWidget);
      expect(find.text('Llamar a mamá'), findsOneWidget);
      expect(find.textContaining('Ayer · 11:00 · No completada'), findsOneWidget);

      // Ocultar la primera tarea del aviso de hoy.
      await tester.tap(find.text('Ocultar').first);
      await tester.pump();
      expect(tareaOcultable.avisoDescartado, isTrue);
      expect(find.text('Regar plantas'), findsNothing);
      expect(find.text('Llamar a mamá'), findsOneWidget);

      // Al mirar el día anterior, la tarea oculta sigue viéndose como "No completada".
      await tester.tap(find.bySemanticsLabel('sábado 21, con actividades'));
      await tester.pump();
      expect(find.text('Resumen de sábado 21 de noviembre'), findsOneWidget);
      expect(find.text('Regar plantas'), findsOneWidget);
      expect(find.text('11:00 · No completada'), findsOneWidget);
      expect(find.text('Agregar para este día'), findsNothing);

      // Volver a hoy y pasar la segunda tarea a hoy.
      await tester.tap(find.byKey(const Key('mi_dia_volver_hoy')));
      await tester.pump();
      await tester.tap(find.text('Pasar a hoy'));
      await tester.pump();

      expect(tareaMovible.fecha, DateTime(ahora.year, ahora.month, ahora.day));
      expect(
        find.byKey(const Key('mi_dia_no_completadas_anteriores')),
        findsNothing,
      );
      expect(find.text('Llamar a mamá'), findsOneWidget);
    },
  );

  testWidgets(
    'sin desbordes en 320 dp a 2.0x con aviso en hoy y viendo día pasado',
    (tester) async {
      final ahora = DateTime(2026, 11, 22, 10, 0);
      final ayer = DateTime(2026, 11, 21);
      appState.tasks.add(
        ElementoTarea(
          title: 'Comprar pan',
          icon: Icons.storefront,
          color: Colors.orange,
          time: const TimeOfDay(hour: 18, minute: 30),
          fecha: ayer,
          done: false,
        ),
      );

      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: messengerKey,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: PantallaMiDia(ahora: () => ahora, hablar: (_) async {}),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('mi_dia_no_completadas_anteriores')),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('sábado 21, con actividades'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('18:30 · No completada'), findsOneWidget);
    },
  );

  test('persistencia JSON preserva fecha/avisoDescartado y migra tareas legadas', () async {
    final ayer = DateTime.now().subtract(const Duration(days: 1));
    final hoy = DateTime.now();
    final ayerSoloFecha = DateTime(ayer.year, ayer.month, ayer.day);
    final hoySoloFecha = DateTime(hoy.year, hoy.month, hoy.day);

    SharedPreferences.setMockInitialValues({
      'tasks':
          '[{"title":"Legada sin fecha","icon":57922,"color":4280391411,"done":false},'
          '{"title":"De ayer","icon":57922,"color":4280391411,"done":false,'
          '"fecha":"${ayerSoloFecha.toIso8601String()}","avisoDescartado":true}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(
      prefs,
      secureStorage: const FlutterSecureStorage(),
    );
    final estado = EstadoAplicacion();
    await estado.configure(storage);

    final legada = estado.tasks.firstWhere((t) => t.title == 'Legada sin fecha');
    final deAyer = estado.tasks.firstWhere((t) => t.title == 'De ayer');
    expect(legada.fecha, hoySoloFecha);
    expect(deAyer.fecha, ayerSoloFecha);
    expect(deAyer.avisoDescartado, isTrue);

    // Recargar en una instancia nueva para verificar que todo se re-guardó bien.
    final estado2 = EstadoAplicacion();
    await estado2.configure(storage);
    final deAyer2 = estado2.tasks.firstWhere((t) => t.title == 'De ayer');
    expect(deAyer2.fecha, ayerSoloFecha);
    expect(deAyer2.avisoDescartado, isTrue);
  });

  test('tasksDone, tasksTodayCount y resumenProximaActividad ignoran días anteriores', () {
    final hoyReal = DateTime.now();
    final ayerReal = hoyReal.subtract(const Duration(days: 1));

    final estado = EstadoAplicacion();
    estado.tasks.addAll([
      ElementoTarea(
        title: 'Ayer incompleta',
        icon: Icons.star,
        color: Colors.red,
        time: const TimeOfDay(hour: 23, minute: 50),
        fecha: ayerReal,
        done: false,
      ),
      ElementoTarea(
        title: 'Ayer hecha',
        icon: Icons.star,
        color: Colors.green,
        fecha: ayerReal,
        done: true,
      ),
      ElementoTarea(
        title: 'Hoy hecha',
        icon: Icons.star,
        color: Colors.blue,
        fecha: hoyReal,
        done: true,
      ),
      ElementoTarea(
        title: 'Hoy pendiente',
        icon: Icons.star,
        color: Colors.blue,
        time: const TimeOfDay(hour: 15, minute: 30),
        fecha: hoyReal,
        done: false,
      ),
    ]);

    expect(estado.tasksTodayCount, 2);
    expect(estado.tasksDone, 1);

    final ahoraFijo = DateTime(hoyReal.year, hoyReal.month, hoyReal.day, 10, 0);
    final resumen = PhoneNotificationService.resumenProximaActividad(
      estado,
      ahora: ahoraFijo,
    );
    expect(resumen, isNotNull);
    expect(resumen!.detalle, contains('Hoy pendiente'));
    expect(resumen.detalle, isNot(contains('Ayer incompleta')));
  });
}
