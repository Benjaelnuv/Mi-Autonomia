import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/features/settings/settings_controller.dart';
import 'package:itsmylife/screens/calendar.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';

Future<void> abrirDialogoDuracion(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      scaffoldMessengerKey: messengerKey,
      home: const PantallaCalendario(),
    ),
  );
  await tester.tap(find.text('Agregar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Un evento'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Elegir duración (opcional)'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Elegir otra duración'));
  await tester.pumpAndSettle();
}

/// Escribe como lo hace el teclado de Android: con región de "composing".
/// Al cerrarse el diálogo, el campo pierde el foco y llama clearComposing();
/// con el código anterior eso usaba un controlador ya liberado (BUG-01).
Future<void> escribirComoTecladoAndroid(
  WidgetTester tester,
  int campo,
  String texto,
) async {
  final field = find
      .descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(EditableText),
      )
      .at(campo);
  await tester.tap(field);
  await tester.pump();
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
      composing: TextRange(start: 0, end: texto.length),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('BUG-01: duración escrita con el teclado no hace caer la app', (
    tester,
  ) async {
    await abrirDialogoDuracion(tester);
    await escribirComoTecladoAndroid(tester, 0, '23');
    await escribirComoTecladoAndroid(tester, 1, '59');
    await tester.tap(find.text('Usar duración'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Duración: 23 h 59 min'), findsOneWidget);
  });

  testWidgets(
    'BUG-01/11: 24 y 25 horas muestran un mensaje y no cierran el diálogo',
    (tester) async {
      await abrirDialogoDuracion(tester);
      for (final horas in ['24', '25']) {
        await escribirComoTecladoAndroid(tester, 0, horas);
        await escribirComoTecladoAndroid(tester, 1, '0');
        await tester.tap(find.text('Usar duración'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.text('Un evento puede durar como máximo 23 horas y 59 minutos.'),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test('BUG-03: el PIN nuevo con espacio o signo se rechaza', () {
    final estado = EstadoAplicacion()..pin = '1234';
    final controlador = ControladorConfiguracion(estado);
    for (final pin in [' 123', '-123', '+123']) {
      expect(
        controlador.changePin(current: '1234', next: pin, confirmation: pin),
        ResultadoCambioPin.formatoInvalido,
      );
    }
    expect(estado.pin, '1234');
  });

  test('BUG-02: money() no lanza con montos infinitos', () {
    expect(money(double.infinity), r'$0');
    expect(money(double.nan), r'$0');
    expect(money(1500), r'$1.500');
    expect(money(-100), r'-$100');
    expect(money(-100000), r'-$100.000');
  });

  test('BUG-08: reiniciar la app borra los datos en memoria', () async {
    final estado = EstadoAplicacion();
    await estado.addCalendarEvent('Cita', DateTime(2026, 11, 20));
    estado.registerPeriodStart(DateTime(2026, 11, 1));
    estado.agregarSueldo(5000);
    await estado.resetApp();
    expect(estado.calendarEvents, isEmpty);
    expect(estado.periodStarts, isEmpty);
    expect(estado.saldoBilletera, 0);
    expect(estado.tasks, isEmpty);
  });
}
