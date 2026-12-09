import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/pictogramas/catalogo_pictogramas.dart';
import 'package:itsmylife/features/pictogramas/datos_opciones.dart';
import 'package:itsmylife/features/pictogramas/pantalla_auxilio_sos.dart';
import 'package:itsmylife/screens/settings.dart';
import 'package:itsmylife/services/voz/speech_text_normalizer.dart';
import 'package:itsmylife/services/voz/tts_service.dart';
import 'package:itsmylife/services/voz/voces_pregrabadas.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    appState
      ..vozPreferida = null
      ..velocidadVoz = 0.50
      ..accessibilityReduceMotion = true
      ..accessibilityHighContrast = false;
    TtsService.hablarDePrueba = null;
    TtsService.reproducirPregrabadoDePrueba = null;
  });

  tearDown(() {
    appState.vozPreferida = null;
    appState.velocidadVoz = 0.50;
    TtsService.hablarDePrueba = null;
    TtsService.reproducirPregrabadoDePrueba = null;
  });

  test('todos los MP3 de Catalina y Lorenzo existen y superan 2 KB', () {
    for (final voz in kVocesPregrabadas) {
      for (final slug in kMapaFrasesPregrabadas.values) {
        final archivo = File('assets/voces/${voz.carpeta}/$slug.mp3');
        expect(
          archivo.existsSync(),
          isTrue,
          reason: 'Falta audio pregrabado: ${archivo.path}',
        );
        expect(
          archivo.lengthSync(),
          greaterThan(2048),
          reason: 'Audio demasiado pequeño: ${archivo.path}',
        );
      }
    }
  });

  test('todas las frases fijas de la app resuelven a un asset válido', () {
    final frases = <String>[
      for (final p in catalogoPictogramas) p.frase,
      for (final g in gruposOpciones)
        if (g.id == 'quiero_comer' || g.id == 'a_donde_voy')
          for (final o in g.opciones) g.fraseCon(o),
      for (final t in taskTemplates) t.title,
      '${PantallaAuxilioSos.frasePrincipal}. ${PantallaAuxilioSos.fraseSecundaria}',
      kFrasePruebaVozPregrabada,
    ];

    for (final voz in kVocesPregrabadas) {
      for (final f in frases) {
        final normalizada = SpeechTextNormalizer.normalizar(f);
        final asset = resolverAssetPregrabado(voz.id, normalizada);
        expect(
          asset,
          isNotNull,
          reason: 'Sin audio pregrabado (${voz.id}) para: "$normalizada"',
        );
        expect(File(asset!).existsSync(), isTrue);
      }
    }
  });

  test('Google TTS o frases dinámicas devuelven null en resolverAssetPregrabado', () {
    final picto = SpeechTextNormalizer.normalizar(catalogoPictogramas.first.frase);
    expect(resolverAssetPregrabado(null, picto), isNull);
    expect(resolverAssetPregrabado('es-cl-x-sfb-local', picto), isNull);
    expect(
      resolverAssetPregrabado(
        kVozCatalinaId,
        'Hola Pamela, hoy va a estar despejado en Providencia.',
      ),
      isNull,
    );
  });

  test('TtsService.hablar usa el reproductor pregrabado con velocidad mapeada', () async {
    String? assetRecibido;
    double? velocidadRecibida;
    TtsService.reproducirPregrabadoDePrueba = (asset, velocidad) async {
      assetRecibido = asset;
      velocidadRecibida = velocidad;
      return true;
    };

    appState
      ..vozPreferida = kVozLorenzoId
      ..velocidadVoz = 0.60;

    await TtsService.instancia.hablar('Voy a tomar el Metro, Línea 1, la roja.');
    expect(assetRecibido, 'assets/voces/lorenzo_cl/picto_metro_l1.mp3');
    expect(velocidadRecibida, closeTo(1.2, 0.001));
  });

  testWidgets('Ajustes muestra Catalina, Lorenzo y Google (Auto) y cambia vozPreferida', (
    tester,
  ) async {
    const ttsChannel = MethodChannel('flutter_tts');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ttsChannel, (call) async {
          if (call.method == 'getVoices') return <dynamic>[];
          if (call.method == 'getEngines') return <dynamic>[];
          return 1;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ttsChannel, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        theme: AppTheme.construir(),
        home: const PantallaConfiguracion(),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('voz_google_auto')),
      200,
    );
    await tester.pump();
    expect(find.text('Catalina (Chile)'), findsOneWidget);
    expect(find.text('Lorenzo (Chile)'), findsOneWidget);
    expect(find.text('Google (Auto)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('voz_pregrabada_catalina_cl')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voz_pregrabada_catalina_cl')));
    await tester.pump();
    expect(appState.vozPreferida, kVozCatalinaId);

    await tester.ensureVisible(find.byKey(const Key('voz_pregrabada_lorenzo_cl')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voz_pregrabada_lorenzo_cl')));
    await tester.pump();
    expect(appState.vozPreferida, kVozLorenzoId);

    await tester.ensureVisible(find.byKey(const Key('voz_google_auto')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('voz_google_auto')));
    await tester.pump();
    expect(appState.vozPreferida, isNull);
  });
}
