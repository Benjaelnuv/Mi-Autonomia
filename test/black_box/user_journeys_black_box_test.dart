// Caja negra: recorridos completos como los haría una persona usuaria.
// Solo se toca lo que se ve en pantalla (textos, botones) y se revisa el
// resultado visible o guardado.
//
// Correr: flutter test test/black_box/user_journeys_black_box_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/features/asistente/cliente_asistente.dart';
import 'package:itsmylife/features/logros/datos_logros.dart';
import 'package:itsmylife/features/pictogramas/pantalla_auxilio_sos.dart';
import 'package:itsmylife/models/clima_model.dart';
import 'package:itsmylife/models/evento_global_model.dart';
import 'package:itsmylife/screens/asistente_screen.dart';
import 'package:itsmylife/screens/home.dart';
import 'package:itsmylife/screens/lock.dart';
import 'package:itsmylife/screens/register.dart';
import 'package:itsmylife/screens/settings.dart';
import 'package:itsmylife/services/asistente_service.dart';
import 'package:itsmylife/services/sos/sos_hardware_service.dart';
import 'package:itsmylife/services/voz/speech_text_normalizer.dart';

import 'soporte_caja_negra.dart';

/// "Pedir ayuda" sin teléfono real: anota lo que se pidió.
class SosDePrueba implements SosHardwareService {
  final llamadas = <String?>[];
  final mensajes = <String>[];
  var brillo = false;

  @override
  Future<bool> llamar(String? numero) async {
    llamadas.add(SosHardwareService.numeroValido(numero) ??
        SosHardwareService.numeroEmergencia);
    return true;
  }

  @override
  Future<bool> enviarSms(String? numero, String mensaje) async {
    mensajes.add(mensaje);
    return true;
  }

  @override
  Future<void> brilloMaximo() async => brillo = true;

  @override
  Future<void> restaurarBrillo() async => brillo = false;
}

Future<void> cuadros(WidgetTester tester, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  prepararCajaNegra();

  group('Recorrido 1: crear cuenta', () {
    testWidgets('sin PIN entra directo y no queda un PIN 1234', (tester) async {
      appState
        ..username = null
        ..sex = null;
      var listo = false;
      await abrirPantalla(tester, PantallaRegistro(onDone: () => listo = true));

      await tester.enterText(find.byType(TextField).first, 'Pamela');
      await tester.tap(find.text('Mujer'));
      await tester.pump();
      await tester.tap(find.text('Usar PIN para entrar'));
      await tester.pump();
      await tester.ensureVisible(find.text('Crear mi cuenta'));
      await tester.tap(find.text('Crear mi cuenta'));
      await cuadros(tester);

      expect(listo, isTrue);
      expect(appState.username, 'Pamela');
      expect(appState.pin, isEmpty);
      expect(appState.pinEnabled, isFalse);
      // Activar el bloqueo sin un PIN propio no hace nada.
      appState.setPinHabilitado(true);
      expect(appState.pinEnabled, isFalse);
    });

    testWidgets('con PIN propio se puede bloquear y desbloquear',
        (tester) async {
      expect(appState.crearPin('4821'), isTrue);
      expect(appState.pinEnabled, isTrue);
      var abierto = false;
      await abrirPantalla(
        tester,
        PantallaBloqueo(onUnlock: () => abierto = true, onReset: () {}),
        ancho: 320,
      );
      for (final d in ['4', '8', '2', '1']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      expect(abierto, isTrue);
    });
  });

  group('Recorrido 2: el Inicio', () {
    testWidgets('muestra los 6 bloques y el asistente', (tester) async {
      await abrirPantalla(tester, PantallaInicio(onLock: () {}), ancho: 320);
      for (final bloque in [
        'Mis tareas',
        'Mi dinero',
        'Mi salud',
        'Mi calendario',
        'Mis pictogramas',
        'Mi tiempo libre',
      ]) {
        await tester.scrollUntilVisible(
          find.text(bloque),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(bloque), findsOneWidget);
      }
      await tester.scrollUntilVisible(
        find.text('¡Tócame para hablar!'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('¡Tócame para hablar!'), findsOneWidget);
      expect(find.textContaining('gatito'), findsNothing);
    });
  });

  group('Recorrido 3: Ajustes', () {
    testWidgets('elige letra "Muy grande" y ajusta la meta de agua',
        (tester) async {
      await abrirPantalla(tester, const PantallaConfiguracion());
      await tester.tap(find.byKey(const Key('escala_Muy grande')));
      await tester.pump();
      expect(appState.escalaTexto, 1.75);

      final mas = find.byKey(const Key('meta_agua_mas'));
      await tester.scrollUntilVisible(mas, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(mas);
      await tester.pump();
      await tester.tap(mas);
      await tester.tap(mas); // doble toque sin querer
      await tester.pump();
      expect(appState.metaVasos, 9);
      expect(find.text('9 vasos al día'), findsOneWidget);
    });
  });

  group('Recorrido 4: Asistente sin internet', () {
    testWidgets('en modo manual (desde Ajustes) nada sale del teléfono',
        (tester) async {
      var llamadasRemotas = 0;
      final servicio = AsistenteService(
        cliente: ClienteAsistente(
          endpoint: Uri.parse('https://ejemplo.invalid/'),
          cliente: MockClient((_) async {
            llamadasRemotas++;
            return http.Response('{"respuesta":"remoto"}', 200);
          }),
          esperaReintento: Duration.zero,
        ),
      );
      appState.setAsistenteModoManual(true);
      appState.setAsistenteConsentimiento(false);
      appState.tasks.add(
        ElementoTarea(title: 'Ordenar mi pieza', icon: Icons.bed, color: Colors.blue),
      );
      await abrirPantalla(
        tester,
        Scaffold(
          body: AsistentePopUp(
            esPantallaCompleta: true,
            asistente: servicio,
            climaStream: const Stream<ClimaModel?>.empty(),
            feriadosStream: const Stream<List<EventoGlobalModel>>.empty(),
          ),
        ),
      );

      // El interruptor de internet ya no se duplica dentro del asistente.
      expect(find.byKey(const Key('asistente_modo_manual')), findsNothing);
      expect(find.text('Pronóstico de hoy'), findsNothing);

      await tester.enterText(find.byType(TextField), '¿Qué tareas tengo?');
      await tester.tap(find.byTooltip('Enviar pregunta escrita'));
      await cuadros(tester);

      expect(find.textContaining('Ordenar mi pieza'), findsWidgets);
      expect(llamadasRemotas, 0);
      expect(find.text('Escribe tu pregunta aquí'), findsOneWidget);
      expect(find.textContaining('Miau'), findsNothing);
    });
  });

  group('Recorrido 5: Pedir ayuda', () {
    testWidgets('sin contacto llama al 133 y sube el brillo', (tester) async {
      final sos = SosDePrueba();
      await abrirPantalla(
        tester,
        PantallaAuxilioSos(hablar: (_) async {}, sos: sos),
        ancho: 320,
        escala: 2.0,
      );
      expect(sos.brillo, isTrue);
      expect(find.text(PantallaAuxilioSos.frasePrincipal), findsOneWidget);
      await tester.tap(find.text('Llamar al 133'));
      await tester.pump();
      expect(sos.llamadas, ['133']);
      expect(find.text('Enviar un mensaje'), findsNothing);
    });

    testWidgets('con contacto llama a esa persona y ofrece mensaje',
        (tester) async {
      appState.emergencyPhone = '+56 9 1234 5678';
      final sos = SosDePrueba();
      await abrirPantalla(
        tester,
        PantallaAuxilioSos(hablar: (_) async {}, sos: sos),
      );
      await tester.tap(find.text('Llamar a mi contacto de emergencia'));
      await tester.pump();
      expect(sos.llamadas, ['+56912345678']);

      await tester.ensureVisible(find.text('Enviar un mensaje'));
      await tester.tap(find.text('Enviar un mensaje'));
      await tester.pump();
      expect(sos.mensajes.single, contains('Pamela'));

      await tester.pumpWidget(const SizedBox());
      expect(sos.brillo, isFalse);
    });
  });

  group('Reglas de contenido', () {
    test('la voz no lee emojis y dice bien plata y horas', () {
      expect(
        SpeechTextNormalizer.normalizar(r'💧 Tienes $12.500 a las 14:30'),
        'Tienes 12.500 pesos a las 14 y 30.',
      );
      expect(SpeechTextNormalizer.normalizar('Toma la L4A'), 'Toma la Línea 4 A.');
      expect(SpeechTextNormalizer.normalizar(r'Ahorraste $90.000'),
          'Ahorraste 90 mil pesos.');
      expect(SpeechTextNormalizer.normalizar('Llama al 133'),
          'Llama al uno, tres, tres.');
    });

    test('logros en 3 niveles con nombres descriptivos', () {
      expect(Tier.values.map((t) => t.palabra),
          ['Primeros pasos', 'Buena racha', 'Hábito logrado']);
    });

    test('la meta de agua la elige la persona (0 = solo contar)', () {
      appState.setMetaVasos(0);
      for (var i = 0; i < 10; i++) {
        appState.registrarVasoDeAgua();
      }
      expect(appState.ahorroYSaludHoy, isFalse);
      appState.setMetaVasos(6);
      expect(appState.metaVasos, 6);
    });
  });
}
