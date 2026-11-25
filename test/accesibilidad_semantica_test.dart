import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/screens/calendar.dart';
import 'package:itsmylife/screens/health.dart';
import 'package:itsmylife/screens/settings.dart';
import 'package:itsmylife/screens/wishlist.dart';
import 'package:itsmylife/services/voz/tts_service.dart';

import 'black_box/soporte_caja_negra.dart';

void main() {
  prepararCajaNegra();

  final frasesHabladas = <String>[];

  setUp(() {
    appState.setVelocidadVoz(0.50); // 100%
    frasesHabladas.clear();
    TtsService.hablarDePrueba = (texto) async => frasesHabladas.add(texto);
  });

  tearDown(() {
    TtsService.hablarDePrueba = null;
  });

  testWidgets('WCAG 2.5.7: botones -5% y +5% cambian velocidad de voz sin arrastrar', (
    tester,
  ) async {
    await abrirPantalla(tester, const PantallaConfiguracion());
    final btnMas = find.byKey(const Key('voz_mas'));
    await tester.scrollUntilVisible(
      btnMas,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(btnMas);
    await tester.pump();
    await tester.tap(btnMas);
    await tester.pump();
    expect(find.text('Velocidad actual: 105%'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    final btnMenos = find.byKey(const Key('voz_menos'));
    await tester.ensureVisible(btnMenos);
    await tester.pump();
    await tester.tap(btnMenos);
    await tester.pump();
    expect(find.text('Velocidad actual: 100%'), findsOneWidget);
  });

  testWidgets('W3C COGA: botón Escuchar resumen funciona en Ahorros, Salud y Calendario', (
    tester,
  ) async {
    appState.agregarSueldo(50000, 'Mi sueldo');
    await abrirPantalla(tester, const PantallaDeseos());
    await tester.tap(find.byKey(const Key('ahorros_escuchar_resumen')));
    await tester.pump();
    expect(frasesHabladas.last, contains('billetera'));

    await abrirPantalla(tester, const PantallaSalud());
    await tester.tap(find.byKey(const Key('salud_escuchar_resumen')));
    await tester.pump();
    expect(frasesHabladas.last, contains('vasos de agua'));

    await abrirPantalla(tester, const PantallaCalendario());
    await tester.tap(find.byKey(const Key('calendario_escuchar_resumen')));
    await tester.pump();
    expect(frasesHabladas.last, contains('Día'));
  });

  testWidgets('WCAG 1.1.1 y TalkBack: gráficos con Semantics y botones etiquetados', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      appState.agregarSueldo(100000, 'Sueldo');
      await abrirPantalla(tester, const PantallaDeseos());
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(
        find.bySemanticsLabel(RegExp('Resumen gráfico de mi dinero')),
        findsOneWidget,
      );

      await abrirPantalla(tester, const PantallaConfiguracion());
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await abrirPantalla(tester, const PantallaSalud());
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  });
}
