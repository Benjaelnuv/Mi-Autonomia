import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/pictogramas/pantalla_pictogramas.dart';
import 'package:itsmylife/features/tasks/parser_voz_tarea.dart';
import 'package:itsmylife/screens/tasks.dart';
import 'package:itsmylife/services/asistente_service.dart';
import 'package:itsmylife/services/voz/stt_service.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:itsmylife/shared/base/base.dart';

class _SttFalso extends SttService {
  _SttFalso({this.textoSimulado = '', this.iniciarOk = true});

  final String textoSimulado;
  final bool iniciarOk;
  int llamadasVad = 0;
  int llamadasDetener = 0;

  @override
  Future<bool> escucharConVad(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) async {
    llamadasVad++;
    if (!iniciarOk) return false;
    onActividadVoz?.call(true, 0.8);
    if (textoSimulado.isNotEmpty) {
      onPartial?.call(textoSimulado);
      Future<void>.microtask(() => onResult(textoSimulado));
    } else {
      Future<void>.microtask(() => onFinalizadoSinTexto?.call());
    }
    return true;
  }

  @override
  Future<void> detener() async {
    llamadasDetener++;
  }
}

void _prepararAppState() {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'registered': true,
    'username': 'Sofía',
  });
  appState
    ..username = 'Sofía'
    ..pinEnabled = false
    ..pin = '';
  appState.tasks.clear();
  appState.calendarEvents.clear();
  appState.setAccessibilityHighContrast(false);
  appState.setAccessibilityReduceMotion(true);
  appState.setAccessibilityAutoRead(false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final canal in [
      'home_widget',
      'itsmylife/accesos',
      'flutter_tts',
      'plugins.it_nomads.com/flutter_secure_storage',
      'dexterous.com/flutter/local_notifications',
    ]) {
      mensajero.setMockMethodCallHandler(
        MethodChannel(canal),
        (call) async => canal == 'itsmylife/accesos' ? false : null,
      );
    }
    TtsService.hablarDePrueba = (_) async {};
    _prepararAppState();
  });

  tearDown(() {
    TtsService.hablarDePrueba = null;
  });

  group('Parser de voz para tareas', () {
    test('detecta título y hora explícita 24h', () {
      final res = extraerTareaYHoraDeVoz('comprar pan a las 10:30.');
      expect(res.titulo, 'Comprar pan');
      expect(res.hora, const TimeOfDay(hour: 10, minute: 30));
    });

    test('interpreta expresiones con de la tarde / mañana / noche', () {
      final tarde = extraerTareaYHoraDeVoz('ir al doctor a las 4 de la tarde');
      expect(tarde.titulo, 'Ir al doctor');
      expect(tarde.hora, const TimeOfDay(hour: 16, minute: 0));

      final manana = extraerTareaYHoraDeVoz('llamar a mamá a las 8 de la mañana');
      expect(manana.titulo, 'Llamar a mamá');
      expect(manana.hora, const TimeOfDay(hour: 8, minute: 0));

      final noche = extraerTareaYHoraDeVoz('cenar a las 9 de la noche');
      expect(noche.titulo, 'Cenar');
      expect(noche.hora, const TimeOfDay(hour: 21, minute: 0));

      final una = extraerTareaYHoraDeVoz('almorzar a la 1');
      expect(una.titulo, 'Almorzar');
      expect(una.hora, const TimeOfDay(hour: 13, minute: 0));
    });

    test('sin hora mantiene título capitalizado y hora null', () {
      final sinHora = extraerTareaYHoraDeVoz('ordenar la mochila');
      expect(sinHora.titulo, 'Ordenar la mochila');
      expect(sinHora.hora, isNull);

      final vacio = extraerTareaYHoraDeVoz('   ');
      expect(vacio.titulo, isEmpty);
      expect(vacio.hora, isNull);
    });
  });

  group('Reutilización de SttService entre Asistente y Tareas', () {
    test('AsistenteService delega escuchar y detenerEscucha en SttService', () async {
      final stt = _SttFalso(textoSimulado: 'qué hora es');
      final asistente = AsistenteService(stt: stt);
      String? captado;
      final ok = await asistente.escuchar((t) => captado = t);
      await Future<void>.delayed(Duration.zero);

      expect(ok, isTrue);
      expect(stt.llamadasVad, 1);
      expect(captado, 'qué hora es');

      await asistente.detenerEscucha();
      expect(stt.llamadasDetener, 1);

      final sttSinPermiso = _SttFalso(iniciarOk: false);
      final asistenteSinMic = AsistenteService(stt: sttSinPermiso);
      expect(await asistenteSinMic.escuchar((_) {}), isFalse);
    });
  });

  group('Creación de tareas inclusiva (no verbal y por voz)', () {
    testWidgets('flujo 100% no verbal con dibujos y momento rápido de hora', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(),
          scaffoldMessengerKey: messengerKey,
          home: Scaffold(
            body: Builder(
              builder: (context) => BotonArmonioso(
                texto: 'Abrir',
                alTocar: () => abrirHojaAgregarTarea(context),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      // Filtra por Comida (no verbal) y elige "Colación".
      await tester.tap(find.byKey(const Key('tarea_cat_comida')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Colación'));
      await tester.tap(find.text('Colación'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tarea_resumen_elegido')), findsOneWidget);

      // Elige chip de hora rápido "Mediodía 13:00" sin escribir.
      final chipHora = find.byKey(const Key('tarea_hora_13'));
      await tester.ensureVisible(chipHora);
      await tester.tap(chipHora);
      await tester.pump();

      final btnListo = find.text('Listo');
      await tester.ensureVisible(btnListo);
      await tester.tap(btnListo);
      await tester.pumpAndSettle();

      expect(appState.tasks, hasLength(1));
      expect(appState.tasks.first.title, 'Colación');
      expect(appState.tasks.first.time, const TimeOfDay(hour: 13, minute: 0));
    });

    testWidgets('flujo por voz reutiliza SttService y extrae tarea y hora', (
      tester,
    ) async {
      final stt = _SttFalso(textoSimulado: 'Comprar pan a las 10:30');
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(),
          scaffoldMessengerKey: messengerKey,
          home: Scaffold(
            body: Builder(
              builder: (context) => BotonArmonioso(
                texto: 'Abrir',
                alTocar: () => abrirHojaAgregarTarea(context, stt: stt),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tarea_modo_voz')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dictado_voz_btn')));
      await tester.pumpAndSettle();

      expect(stt.llamadasVad, 1);
      expect(find.text('Comprar pan'), findsOneWidget);

      final btnListo = find.text('Listo');
      await tester.ensureVisible(btnListo);
      await tester.tap(btnListo);
      await tester.pumpAndSettle();

      expect(appState.tasks, hasLength(1));
      expect(appState.tasks.first.title, 'Comprar pan');
      expect(appState.tasks.first.time, const TimeOfDay(hour: 10, minute: 30));
    });
  });

  group('Acceso rápido de Pictogramas y consistencia BotonArmonioso', () {
    testWidgets('PantallaPictogramas muestra botón de acceso rápido y hoja sin desborde en 320dp 2.0x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(),
          scaffoldMessengerKey: messengerKey,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: PantallaPictogramas(hablador: (_) async {}),
        ),
      );
      await tester.pumpAndSettle();

      final btnAcceso = find.byKey(const Key('pictogramas_acceso_rapido_btn'));
      expect(btnAcceso, findsOneWidget);
      await tester.tap(btnAcceso);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('hoja_acceso_rapido_pictogramas')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('BotonArmonioso renderiza todas las variantes en 320dp 2.0x y alto contraste', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.construir(altoContraste: true),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                BotonArmonioso(
                  texto: 'Primario',
                  icono: Icons.check_rounded,
                  color: AppTokens.azul,
                  variante: VarianteBoton.primario,
                  alTocar: () {},
                ),
                const SizedBox(height: 12),
                BotonArmonioso(
                  texto: 'Tonal',
                  icono: Icons.access_time_rounded,
                  color: AppTokens.verde,
                  variante: VarianteBoton.tonal,
                  alTocar: () {},
                ),
                const SizedBox(height: 12),
                BotonArmonioso(
                  texto: 'Contorno',
                  icono: Icons.close_rounded,
                  variante: VarianteBoton.contorno,
                  alTocar: () {},
                ),
                const SizedBox(height: 12),
                BotonArmonioso(
                  texto: 'Peligro',
                  icono: Icons.warning_rounded,
                  variante: VarianteBoton.peligro,
                  alTocar: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FilledButton), findsNWidgets(2));
      expect(find.byType(OutlinedButton), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
