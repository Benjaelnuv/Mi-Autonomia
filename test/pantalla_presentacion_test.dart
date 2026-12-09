import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/core/widgets.dart';
import 'package:itsmylife/screens/intro.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appState
      ..accessibilityReduceMotion = true
      ..accessibilityHighContrast = false;
  });

  testWidgets(
    'muestra el logo de la app (SpriteMoneda), ambos logos nuevos y sin SVG',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(),
          home: PantallaPresentacion(onFinished: () {}),
        ),
      );

      expect(find.byType(SpriteMoneda), findsOneWidget);
      expect(find.byType(SvgPicture), findsNothing);

      final imagenes = tester.widgetList<Image>(find.byType(Image)).toList();
      final rutasAssets = imagenes
          .map((img) => img.image)
          .whereType<AssetImage>()
          .map((asset) => asset.assetName)
          .toList();

      expect(rutasAssets, contains('assets/logos/uss_vcm.png'));
      expect(rutasAssets, contains('assets/logos/apm.png'));

      expect(
        find.bySemanticsLabel(
          'Universidad San Sebastián, Vinculación con el Medio',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('APM, Apertura Para el Mañana'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'muestra el logo de la app (SpriteMoneda), logos oscuros en modo oscuro y sin SVG',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(oscuro: true),
          home: PantallaPresentacion(onFinished: () {}),
        ),
      );

      expect(find.byType(SpriteMoneda), findsOneWidget);
      expect(find.byType(SvgPicture), findsNothing);

      final imagenes = tester.widgetList<Image>(find.byType(Image)).toList();
      final rutasAssets = imagenes
          .map((img) => img.image)
          .whereType<AssetImage>()
          .map((asset) => asset.assetName)
          .toList();

      expect(rutasAssets, contains('assets/logos/uss_vcm_dark.png'));
      expect(rutasAssets, contains('assets/logos/apm_dark.png'));

      expect(
        find.bySemanticsLabel(
          'Universidad San Sebastián, Vinculación con el Medio',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('APM, Apertura Para el Mañana'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('dispara onFinished al cumplir la duración de presentación', (
    tester,
  ) async {
    var terminado = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.construir(),
        home: PantallaPresentacion(onFinished: () => terminado = true),
      ),
    );

    expect(terminado, isFalse);
    await tester.pump(PantallaPresentacion.duracion);
    expect(terminado, isTrue);
  });

  for (final oscuro in [false, true]) {
    for (final ancho in [320.0, 360.0, 412.0]) {
      for (final escala in [1.0, 2.0]) {
        testWidgets(
          'sin desbordes en ${oscuro ? 'oscuro' : 'claro'} · '
          '${ancho.toInt()} dp · letra ${escala}x',
          (tester) async {
            tester.view.physicalSize = Size(ancho, 780);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

            final errores = <FlutterErrorDetails>[];
            final originalOnError = FlutterError.onError;
            FlutterError.onError = (details) {
              errores.add(details);
            };
            addTearDown(() => FlutterError.onError = originalOnError);

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.construir(oscuro: oscuro),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(escala)),
                  child: child!,
                ),
                home: PantallaPresentacion(onFinished: () {}),
              ),
            );
            await tester.pump();

            expect(
              errores,
              isEmpty,
              reason: 'Errores de layout: ${errores.map((e) => e.exception)}',
            );

            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  }

  testWidgets('MarcaInstitucional en claro usa logos claros y sin texto USS × APM', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.construir(),
        home: const Scaffold(body: MarcaInstitucional()),
      ),
    );

    final rutasAssets = tester
        .widgetList<Image>(find.byType(Image))
        .map((img) => img.image)
        .whereType<AssetImage>()
        .map((asset) => asset.assetName)
        .toList();

    expect(rutasAssets, contains('assets/logo.png'));
    expect(rutasAssets, contains('assets/logos/uss_vcm.png'));
    expect(rutasAssets, contains('assets/logos/apm.png'));
    expect(find.text('USS × APM'), findsNothing);
  });

  testWidgets('MarcaInstitucional en oscuro usa logos oscuros', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.construir(oscuro: true),
        home: const Scaffold(body: MarcaInstitucional()),
      ),
    );

    final rutasAssets = tester
        .widgetList<Image>(find.byType(Image))
        .map((img) => img.image)
        .whereType<AssetImage>()
        .map((asset) => asset.assetName)
        .toList();

    expect(rutasAssets, contains('assets/logo.png'));
    expect(rutasAssets, contains('assets/logos/uss_vcm_dark.png'));
    expect(rutasAssets, contains('assets/logos/apm_dark.png'));
  });
}
