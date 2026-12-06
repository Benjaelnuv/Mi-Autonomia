import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/features/mi_dia/mi_dia_logica.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';
import 'package:itsmylife/screens/tasks.dart';
import 'package:itsmylife/services/sonidos_notificacion.dart';
import 'package:itsmylife/services/voz/speech_text_normalizer.dart';
import 'package:itsmylife/services/voz/stt_service.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:itsmylife/shared/widgets/boton_dictado_input.dart';

class _SttFalsoInput extends SttService {
  _SttFalsoInput(this.respuesta);

  final String respuesta;

  @override
  Future<bool> escucharConVad(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) async {
    onPartial?.call(respuesta);
    onResult(respuesta);
    return true;
  }

  @override
  Future<void> detener() async {}
}

Widget _envolverApp(Widget child, {Size tamano = const Size(390, 844), double escalaTexto = 1.0}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: tamano,
        textScaler: TextScaler.linear(escalaTexto),
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appState.tasks.clear();
    appState.calendarEvents.clear();
    appState.routines.clear();
    appState.setAccessibilityReduceMotion(true);
    appState.setAccessibilityAutoRead(false);
  });

  group('TTS más natural y corrección de montos', () {
    test('evita leer "uno mil pesos" y normaliza unidades comunes', () {
      expect(SpeechTextNormalizer.normalizar(r'$1'), 'un peso.');
      expect(SpeechTextNormalizer.normalizar(r'$1.000'), 'mil pesos.');
      expect(SpeechTextNormalizer.normalizar('1.000 pesos'), 'mil pesos.');
      expect(SpeechTextNormalizer.normalizar('1 mil pesos'), 'mil pesos.');
      expect(SpeechTextNormalizer.normalizar(r'$21.000'), 'veintiún mil pesos.');
      expect(SpeechTextNormalizer.normalizar(r'$31.000'), 'treinta y un mil pesos.');
      expect(SpeechTextNormalizer.normalizar(r'$1.000.000'), 'un millón de pesos.');
      expect(SpeechTextNormalizer.normalizar('01:00'), 'una en punto.');
      expect(SpeechTextNormalizer.normalizar('1 h y 2 hrs'), 'una hora y 2 horas.');
      expect(SpeechTextNormalizer.normalizar('1 L y 2 L'), 'un litro y 2 litros.');
      expect(SpeechTextNormalizer.normalizar('1 km'), 'un kilómetro.');
      expect(SpeechTextNormalizer.normalizar('SOS y Wi-Fi'), 'S, O, S y uai fai.');
    });

    test('mantiene compatibilidad con frases existentes', () {
      expect(
        SpeechTextNormalizer.normalizar(r'💧 Tienes $12.500 a las 14:30'),
        'Tienes 12.500 pesos a las 14 y 30.',
      );
      expect(
        SpeechTextNormalizer.normalizar(r'Ahorraste $90.000'),
        'Ahorraste 90 mil pesos.',
      );
      expect(
        SpeechTextNormalizer.normalizar('Toma la L4A'),
        'Toma la Línea 4 A.',
      );
      expect(
        SpeechTextNormalizer.normalizar('Providencia · ~20 min · 24°C'),
        'Providencia, cerca de 20 minutos, 24 grados.',
      );
    });

    test('prioriza voces neuronales en español', () {
      final voces = TtsService.ordenarVocesNaturales(const [
        {'name': 'es-es-x-compact', 'locale': 'es-ES'},
        {'name': 'es-us-x-sfb-local', 'locale': 'es-US'},
        {'name': 'es-cl-hd-journey', 'locale': 'es-CL'},
      ]);
      expect(voces.first.nombre, 'es-cl-hd-journey');
      expect(voces.first.esNeural, isTrue);
      expect(voces.last.nombre, 'es-es-x-compact');
      expect(voces.last.esNeural, isFalse);
    });
  });

  group('Sonidos personalizados de notificación', () {
    test('infiere categoría correcta y mantiene canales únicos', () {
      expect(
        inferirSonidoNotificacion('Tomar pastilla', esRemedio: true),
        TipoSonidoNotificacion.remedios,
      );
      expect(
        inferirSonidoNotificacion('Vitamina D'),
        TipoSonidoNotificacion.remedios,
      );
      expect(
        inferirSonidoNotificacion('Tomar agua'),
        TipoSonidoNotificacion.comidaAgua,
      );
      expect(
        inferirSonidoNotificacion('Ir al taller de arte'),
        TipoSonidoNotificacion.trabajoTaller,
      );
      expect(
        inferirSonidoNotificacion('Siesta de la tarde'),
        TipoSonidoNotificacion.descanso,
      );
      expect(
        inferirSonidoNotificacion('Ordenar mi pieza'),
        TipoSonidoNotificacion.tarea,
      );

      final ids = TipoSonidoNotificacion.values.map((e) => e.channelId).toSet();
      final raw = TipoSonidoNotificacion.values.map((e) => e.recursoRaw).toSet();
      expect(ids.length, TipoSonidoNotificacion.values.length);
      expect(raw.length, TipoSonidoNotificacion.values.length);

      for (final tipo in TipoSonidoNotificacion.values) {
        expect(sonidoNotificacionDesdeClave(tipo.clave), tipo);
      }
    });

    testWidgets('selector de sonido aparece al agregar tarea y permite probar', (
      tester,
    ) async {
      String? recursoInvocado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('itsmylife/sonidos'),
        (call) async {
          if (call.method == 'reproducirPreview') {
            recursoInvocado = (call.arguments as Map)['recurso'] as String?;
            return true;
          }
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('itsmylife/sonidos'),
          null,
        ),
      );

      await tester.pumpWidget(
        _envolverApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => abrirHojaAgregarTarea(context),
              child: const Text('Abrir'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selector_sonido_notificacion')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('sonido_chip_remedios')));
      await tester.tap(find.byKey(const Key('sonido_chip_remedios')));
      await tester.pump();
      expect(recursoInvocado, 'sonido_remedios');

      await tester.tap(find.byKey(const Key('boton_probar_sonido')));
      await tester.pump();
      expect(recursoInvocado, 'sonido_remedios');
    });
  });

  group('Planificación multi-semana en Mi día', () {
    test('etiquetaSemana describe semana actual, próxima, pasada y futuras', () {
      final hoy = DateTime(2026, 6, 17);
      expect(etiquetaSemana(diasDeLaSemana(hoy), hoy), 'Esta semana');
      expect(
        etiquetaSemana(diasDeLaSemana(hoy.add(const Duration(days: 7))), hoy),
        startsWith('Próxima semana'),
      );
      expect(
        etiquetaSemana(
          diasDeLaSemana(hoy.subtract(const Duration(days: 7))),
          hoy,
        ),
        startsWith('Semana pasada'),
      );
      expect(
        etiquetaSemana(diasDeLaSemana(hoy.add(const Duration(days: 14))), hoy),
        startsWith('En 2 semanas'),
      );
    });

    testWidgets('navega semanas, vuelve a hoy y no desborda en 320dp 2.0x', (
      tester,
    ) async {
      final hoy = DateTime(2026, 6, 15, 10, 0);
      await appState.addCalendarEvent(
        'Control dental',
        hoy.add(const Duration(days: 7)),
        time: const TimeOfDay(hour: 11, minute: 0),
      );

      await tester.pumpWidget(
        _envolverApp(
          PantallaMiDia(ahora: () => hoy),
          tamano: const Size(320, 640),
          escalaTexto: 2.0,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Esta semana'), findsOneWidget);
      expect(find.byKey(const Key('mi_dia_volver_hoy')), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Agregar a mi día'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Agregar a mi día'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('mi_dia_semana_siguiente')),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('mi_dia_semana_siguiente')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(find.byKey(const Key('mi_dia_etiqueta_semana')))
            .data,
        startsWith('Próxima semana'),
      );
      expect(find.byKey(const Key('mi_dia_volver_hoy')), findsOneWidget);
      expect(
        find.byKey(const Key('mi_dia_banner_planificacion')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Agregar para este día'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Agregar para este día'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mi_dia_volver_hoy')));
      await tester.pumpAndSettle();
      expect(find.text('Esta semana'), findsOneWidget);
      expect(find.byKey(const Key('mi_dia_volver_hoy')), findsNothing);
    });
  });

  group('Dictado de voz en inputs', () {
    test('normalizarDigitosDeVoz convierte cifras habladas', () {
      expect(
        normalizarDigitosDeVoz('15 mil', formatoMiles: true),
        '15.000',
      );
      expect(
        normalizarDigitosDeVoz('veinte mil', formatoMiles: true),
        '20.000',
      );
      expect(
        normalizarDigitosDeVoz('nueve cuatro uno dos'),
        '9412',
      );
      expect(
        normalizarDigitosDeVoz('+56 9 1234 5678'),
        '56912345678',
      );
    });

    testWidgets('BotonDictadoInput rellena texto y montos mediante STT', (
      tester,
    ) async {
      final ctrlTexto = TextEditingController();
      final ctrlMonto = TextEditingController();
      addTearDown(() {
        ctrlTexto.dispose();
        ctrlMonto.dispose();
      });

      await tester.pumpWidget(
        _envolverApp(
          Column(
            children: [
              TextField(
                controller: ctrlTexto,
                decoration: InputDecoration(
                  suffixIcon: BotonDictadoInput(
                    key: const Key('dictado_texto'),
                    controller: ctrlTexto,
                    stt: _SttFalsoInput('Comprar pan'),
                  ),
                ),
              ),
              TextField(
                controller: ctrlMonto,
                decoration: InputDecoration(
                  suffixIcon: BotonDictadoInput(
                    key: const Key('dictado_monto'),
                    controller: ctrlMonto,
                    esMonto: true,
                    stt: _SttFalsoInput('cinco mil'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('dictado_texto')));
      await tester.pump();
      expect(ctrlTexto.text, 'Comprar pan');

      await tester.tap(find.byKey(const Key('dictado_monto')));
      await tester.pump();
      expect(ctrlMonto.text, '5.000');
    });
  });

  group('Layouts de widgets Android compatibles con RemoteViews', () {
    test('agenda, pictogramas y sos no usan vistas prohibidas en RemoteViews', () {
      const rutas = [
        'android/app/src/main/res/layout/agenda_widget.xml',
        'android/app/src/main/res/layout/pictogramas_widget.xml',
        'android/app/src/main/res/layout/sos_widget.xml',
      ];
      const prohibidas = [
        '<Space',
        '<View',
        '<androidx.constraintlayout',
        '<ConstraintLayout',
        '<androidx.cardview',
        '<CardView',
      ];
      const permitidas = {
        'LinearLayout',
        'RelativeLayout',
        'FrameLayout',
        'GridLayout',
        'TextView',
        'ImageView',
        'Button',
        'ProgressBar',
        'AnalogClock',
        'Chronometer',
        'ViewFlipper',
        'ListView',
        'GridView',
        'StackView',
        'AdapterViewFlipper',
        'ViewStub',
        'CheckBox',
        'Switch',
        'RadioButton',
        'RadioGroup',
      };

      final regexEtiquetas = RegExp(r'<([A-Za-z][A-Za-z0-9_.]*)');
      for (final ruta in rutas) {
        final contenido = File(ruta).readAsStringSync();
        for (final prohibida in prohibidas) {
          expect(
            contenido,
            isNot(contains(prohibida)),
            reason: '$ruta contiene $prohibida que rompe RemoteViews',
          );
        }
        for (final m in regexEtiquetas.allMatches(contenido)) {
          final tag = m.group(1)!;
          expect(
            permitidas,
            contains(tag),
            reason: '$ruta usa <$tag>, no compatible con RemoteViews',
          );
        }
      }
    });
  });
}
