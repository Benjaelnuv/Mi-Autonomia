import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/features/calendario/cumpleanos_helper.dart';
import 'package:itsmylife/screens/calendar.dart';
import 'package:itsmylife/screens/home.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TtsService.hablarDePrueba = (_) async {};
    await appState.resetApp();
  });

  tearDown(() async {
    TtsService.hablarDePrueba = null;
    await appState.resetApp();
  });

  group('Lógica de cumpleaños (cumpleanos_helper)', () {
    test('detecta fecha normal y año bisiesto / no bisiesto para 29 feb', () {
      final nacimientoNormal = DateTime(1998, 12, 9);
      expect(
        esCumpleanosEnFecha(nacimientoNormal, DateTime(2026, 12, 9)),
        isTrue,
      );
      expect(
        esCumpleanosEnFecha(nacimientoNormal, DateTime(2026, 12, 10)),
        isFalse,
      );
      expect(esCumpleanosEnFecha(null, DateTime(2026, 12, 9)), isFalse);

      final nacimientoBisiesto = DateTime(2000, 2, 29);
      expect(
        esCumpleanosEnFecha(nacimientoBisiesto, DateTime(2028, 2, 29)),
        isTrue,
      );
      expect(
        esCumpleanosEnFecha(nacimientoBisiesto, DateTime(2026, 2, 28)),
        isTrue,
      );
      expect(
        esCumpleanosEnFecha(nacimientoBisiesto, DateTime(2028, 2, 28)),
        isFalse,
      );
    });

    test('calcula edad y genera mensajes respetuosos de felicitación', () {
      final nacimiento = DateTime(2001, 12, 9);
      final edad = edadEnFecha(nacimiento, DateTime(2026, 12, 9));
      expect(edad, 25);

      expect(
        tituloCumpleanos(nombre: 'Camila', esHoy: true),
        '¡Feliz cumpleaños, Camila!',
      );
      expect(
        tituloCumpleanos(nombre: '  ', esHoy: false),
        '¡Tu cumpleaños!',
      );

      final msgHoy = mensajeCumpleanosMotivacional(
        nombre: 'Camila',
        edad: edad,
        esHoy: true,
      );
      expect(msgHoy, contains('25 años'));
      expect(msgHoy, contains('autonomía'));
    });
  });

  group('Cumpleaños en Mi calendario e Inicio (320 dp a 2.0x)', () {
    testWidgets(
      'PantallaCalendario muestra evento especial y diálogo sin overflow',
      (tester) async {
        final hoy = DateTime.now();
        appState
          ..username = 'Camila'
          ..sex = Sexo.mujer
          ..birthday = DateTime(hoy.year - 25, hoy.month, hoy.day);

        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 740),
              textScaler: TextScaler.linear(2.0),
            ),
            child: const MaterialApp(home: PantallaCalendario()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('calendario_tarjeta_cumpleanos')),
          300,
          scrollable: find.byType(Scrollable).first,
        );

        expect(
          find.byKey(const Key('calendario_tarjeta_cumpleanos')),
          findsOneWidget,
        );
        expect(find.textContaining('Este día está libre'), findsNothing);
        expect(find.textContaining('¡Feliz cumpleaños, Camila!'), findsWidgets);
        expect(find.textContaining('25 años'), findsWidgets);

        await tester.scrollUntilVisible(
          find.byKey(const Key('calendario_cumpleanos_celebrar')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -140),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('calendario_cumpleanos_celebrar')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogo_celebracion_cumpleanos')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('cumpleanos_dialogo_cerrar')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogo_celebracion_cumpleanos')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PantallaInicio muestra banner y abre celebración especial una vez al año',
      (tester) async {
        final hoy = DateTime.now();
        appState
          ..username = 'Benjamín'
          ..sex = Sexo.hombre
          ..birthday = DateTime(hoy.year - 23, hoy.month, hoy.day);

        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 740),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(home: PantallaInicio(onLock: () {})),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('inicio_banner_cumpleanos')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('dialogo_celebracion_cumpleanos')),
          findsOneWidget,
        );
        expect(appState.ultimoAnioCumpleanosCelebrado, hoy.year);

        await tester.tap(find.byKey(const Key('cumpleanos_dialogo_cerrar')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogo_celebracion_cumpleanos')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
