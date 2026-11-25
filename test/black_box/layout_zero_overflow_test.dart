// Caja negra: cada pantalla se abre en 320, 360 y 412 dp con letra 1,0x a
// 2,0x. Falla si algo se desborda (franjas amarillas/negras) o si alguna
// palabra queda partida entre dos líneas.
//
// Correr: flutter test test/black_box/layout_zero_overflow_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:itsmylife/features/asistente/cliente_asistente.dart';
import 'package:itsmylife/features/logros/pantalla_logros.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';
import 'package:itsmylife/features/pictogramas/pantalla_auxilio_sos.dart';
import 'package:itsmylife/features/pictogramas/pantalla_pictogramas.dart';
import 'package:itsmylife/models/clima_model.dart';
import 'package:itsmylife/models/evento_global_model.dart';
import 'package:itsmylife/screens/asistente_screen.dart';
import 'package:itsmylife/screens/calendar.dart';
import 'package:itsmylife/screens/entretenimiento.dart';
import 'package:itsmylife/screens/health.dart';
import 'package:itsmylife/screens/home.dart';
import 'package:itsmylife/screens/lock.dart';
import 'package:itsmylife/screens/profile.dart';
import 'package:itsmylife/screens/register.dart';
import 'package:itsmylife/screens/settings.dart';
import 'package:itsmylife/screens/tasks.dart';
import 'package:itsmylife/screens/wishlist.dart';
import 'package:itsmylife/services/asistente_service.dart';
import 'package:itsmylife/shared/base/base.dart';

import 'soporte_caja_negra.dart';

AsistenteService _asistenteSinRed() => AsistenteService(
  cliente: ClienteAsistente(
    endpoint: Uri.parse('https://ejemplo.invalid/'),
    cliente: MockClient((_) async => http.Response('{}', 500)),
    esperaReintento: Duration.zero,
  ),
);

/// Pantallas que se revisan. Cada una se arma de nuevo en cada tamaño.
final Map<String, Widget Function()> kPantallas = {
  'Inicio': () => PantallaInicio(onLock: () {}),
  'Registro': () => PantallaRegistro(onDone: () {}),
  'Bloqueo': () => PantallaBloqueo(onUnlock: () {}, onReset: () {}),
  'Mis tareas': () => const PantallaTareas(),
  'Mi dinero': () => const PantallaDeseos(),
  'Mi salud': () => const PantallaSalud(),
  'Mi calendario': () => const PantallaCalendario(),
  'Mis pictogramas': () => PantallaPictogramas(hablador: (_) async {}),
  'Mi tiempo libre': () => const PantallaEntretenimiento(),
  'Pedir ayuda': () => PantallaAuxilioSos(hablar: (_) async {}),
  'Mi día': () => PantallaMiDia(
    ahora: () => DateTime(2026, 11, 23, 9, 0),
    hablar: (_) async {},
  ),
  'Logros': () => PantallaLogros(hablar: (_) async {}),
  'Mi perfil': () => const PantallaPerfil(),
  'Ajustes': () => const PantallaConfiguracion(),
  'Asistente': () => Scaffold(
    body: AsistentePopUp(
      esPantallaCompleta: true,
      asistente: _asistenteSinRed(),
      climaStream: const Stream<ClimaModel?>.empty(),
      feriadosStream: const Stream<List<EventoGlobalModel>>.empty(),
    ),
  ),
};

void main() {
  prepararCajaNegra();

  for (final entrada in kPantallas.entries) {
    group(entrada.key, () {
      for (final ancho in kAnchos) {
        for (final escala in kEscalas) {
          testWidgets('$ancho dp · letra ${escala}x: sin desbordes ni '
              'palabras partidas', (tester) async {
            await abrirPantalla(
              tester,
              entrada.value(),
              ancho: ancho,
              escala: escala,
            );
            final errores = erroresDeDibujo(tester);
            final partidas = palabrasPartidas(tester);
            await recorrerHastaAbajo(tester);
            errores.addAll(erroresDeDibujo(tester));
            partidas.addAll(palabrasPartidas(tester));

            expect(errores, isEmpty, reason: 'Errores al dibujar: $errores');
            expect(
              partidas.toSet(),
              isEmpty,
              reason: 'Palabras partidas: ${partidas.toSet()}',
            );
          });
        }
      }
    });
  }

  group('Componentes base', () {
    testWidgets('ResponsiveButtonPair se apila en 320 dp y con letra > 1,25x',
        (tester) async {
      Widget par() => const Padding(
        padding: EdgeInsets.all(16),
        child: ResponsiveButtonPair(
          principal: Text('Sí, acepto', key: Key('principal')),
          secundario: Text('Usar sin internet', key: Key('secundario')),
        ),
      );
      Future<bool> apilado(double ancho, double escala) async {
        await abrirPantalla(
          tester,
          Scaffold(body: par()),
          ancho: ancho,
          escala: escala,
        );
        final a = tester.getTopLeft(find.byKey(const Key('principal')));
        final b = tester.getTopLeft(find.byKey(const Key('secundario')));
        return (a.dy - b.dy).abs() > 1;
      }

      expect(await apilado(320, 1.0), isTrue);
      expect(await apilado(412, 1.0), isFalse);
      expect(await apilado(412, 1.35), isTrue);
    });

    testWidgets('NoSplitText achica una palabra larga en vez de partirla',
        (tester) async {
      await abrirPantalla(
        tester,
        const Scaffold(
          body: SizedBox(
            width: 120,
            child: NoSplitText(
              'Desoxirribonucleico',
              style: TextStyle(fontSize: 30),
            ),
          ),
        ),
        ancho: 320,
        escala: 2.0,
      );
      expect(palabrasPartidas(tester), isEmpty);
      expect(erroresDeDibujo(tester), isEmpty);
    });

    testWidgets('SafeScaffoldWithFab deja espacio bajo el botón flotante',
        (tester) async {
      await abrirPantalla(
        tester,
        SafeScaffoldWithFab(
          titulo: 'Prueba',
          mostrarAvisoSinInternet: false,
          fab: FloatingActionButton.extended(
            onPressed: () {},
            label: const Text('Agregar'),
          ),
          children: [
            for (var i = 0; i < 30; i++) Text('Fila $i', key: Key('fila_$i')),
          ],
        ),
      );
      await recorrerHastaAbajo(tester);
      final ultima = tester.getRect(find.byKey(const Key('fila_29')));
      final fab = tester.getRect(find.byType(FloatingActionButton));
      expect(ultima.bottom, lessThanOrEqualTo(fab.top));
    });

    testWidgets('DebouncedButton ignora el segundo toque dentro de 600 ms',
        (tester) async {
      var toques = 0;
      await abrirPantalla(
        tester,
        Scaffold(
          body: Center(
            child: DebouncedButton(texto: 'Anotar', alTocar: () => toques++),
          ),
        ),
      );
      await tester.tap(find.text('Anotar'));
      await tester.tap(find.text('Anotar'));
      expect(toques, 1);
    });

    testWidgets('Todos los botones miden al menos 48 × 48 dp', (tester) async {
      await abrirPantalla(tester, PantallaInicio(onLock: () {}), ancho: 320);
      for (final tipo in [FilledButton, OutlinedButton, TextButton, IconButton]) {
        for (final e in find.byType(tipo).evaluate()) {
          final tam = tester.getSize(find.byWidget(e.widget));
          expect(tam.width, greaterThanOrEqualTo(48), reason: '$tipo');
          expect(tam.height, greaterThanOrEqualTo(48), reason: '$tipo');
        }
      }
    });
  });
}
