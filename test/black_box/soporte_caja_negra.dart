import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anchos de pantalla que exige el estándar (dp) y escalas de letra.
const List<double> kAnchos = [320, 360, 412];
const List<double> kEscalas = [1.0, 1.35, 1.75, 2.0];

/// Canales nativos que las pantallas tocan al abrirse. En pruebas responden
/// "ok" para que nada dependa del teléfono.
const List<String> _canales = [
  'flutter_tts',
  'home_widget',
  'plugins.flutter.io/local_auth',
  'github.com/aaassseee/screen_brightness',
  'dexterous.com/flutter/local_notifications',
  'plugins.flutter.io/url_launcher_android',
  'plugin.csdcorp.com/speech_to_text',
  'itsmylife/sos',
];

/// Deja la app en un estado limpio y conocido antes de cada prueba.
void prepararCajaNegra() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TtsService.hablarDePrueba = (_) async {};
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in _canales) {
      mensajero.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    appState
      ..username = 'Pamela'
      ..sex = Sexo.mujer
      ..pin = ''
      ..pinEnabled = false
      ..escalaTexto = 1.0
      ..metaVasos = 8
      ..accessibilityReduceMotion = true
      ..accessibilityHighContrast = false
      ..asistenteConsentimiento = false
      ..asistenteModoManual = false
      ..emergencyPhone = null;
    appState.tasks.clear();
    appState.meals.clear();
    appState.routines.clear();
  });
  tearDown(() {
    TtsService.hablarDePrueba = null;
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in _canales) {
      mensajero.setMockMethodCallHandler(MethodChannel(c), null);
    }
  });
}

/// Abre [pantalla] con un ancho de [ancho] dp (alto 780) y letra [escala].
Future<void> abrirPantalla(
  WidgetTester tester,
  Widget pantalla, {
  double ancho = 360,
  double alto = 780,
  double escala = 1.0,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(escala),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: pantalla,
    ),
  );
  // Varios cuadros cortos: no se usa pumpAndSettle porque hay animaciones
  // infinitas (avatar del asistente, ondas del agua).
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Recorre toda la lista de la pantalla (si tiene) para construir y medir
/// también lo que está abajo.
Future<void> recorrerHastaAbajo(WidgetTester tester) async {
  final listas = find.byType(Scrollable);
  if (listas.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    await tester.drag(listas.first, const Offset(0, -500), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Palabras partidas entre dos líneas en cualquier texto visible.
/// Devuelve una lista como `"autonomía" en "Mi autonomía es…"`.
List<String> palabrasPartidas(WidgetTester tester) {
  final partidas = <String>[];
  final palabra = RegExp(r'[^\s]{2,}');
  for (final p in tester.allRenderObjects.whereType<RenderParagraph>()) {
    if (!p.attached || !p.hasSize || p.size.isEmpty) continue;
    final texto = p.text.toPlainText(includeSemanticsLabels: false);
    for (final m in palabra.allMatches(texto)) {
      final cajas = p.getBoxesForSelection(
        TextSelection(baseOffset: m.start, extentOffset: m.end),
      );
      if (cajas.length < 2) continue;
      final primera = cajas.first.top;
      final otraLinea = cajas.any((c) => (c.top - primera).abs() > 1.0);
      if (otraLinea) partidas.add('"${m[0]}" en "$texto"');
    }
  }
  return partidas;
}

/// Junta todos los errores de dibujo (desbordes incluidos) de la prueba.
List<String> erroresDeDibujo(WidgetTester tester) {
  final errores = <String>[];
  Object? e;
  while ((e = tester.takeException()) != null) {
    errores.add(e.toString().split('\n').first);
  }
  return errores;
}
