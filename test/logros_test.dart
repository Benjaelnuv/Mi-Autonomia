import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/features/logros/datos_logros.dart';
import 'package:itsmylife/features/logros/logica_logros.dart';
import 'package:itsmylife/features/logros/pantalla_logros.dart';
import 'package:itsmylife/features/logros/trofeo.dart';
import 'package:itsmylife/features/mi_dia/mi_dia_logica.dart' show razonContraste;

InstantaneaDia dia({
  int vasos = 0,
  bool comidas = false,
  List<({String titulo, String? sprite, bool hecha})> tareas = const [],
  List<String> rutinas = const [],
}) => InstantaneaDia(
  vasos: vasos,
  metaVasos: 8,
  comidasCompletas: comidas,
  tareas: tareas,
  rutinasExitosas: rutinas,
);

Logro logro(String id) => catalogoLogros.firstWhere((l) => l.id == id);

void main() {
  group('catálogo', () {
    test('al menos 10 logros, cada uno con 3 umbrales crecientes', () {
      expect(catalogoLogros.length, greaterThanOrEqualTo(10));
      expect(catalogoLogros.map((l) => l.id).toSet().length,
          catalogoLogros.length);
      for (final l in catalogoLogros) {
        expect(l.umbrales, hasLength(3), reason: l.id);
        for (var i = 1; i < 3; i++) {
          expect(l.umbrales[i], greaterThan(l.umbrales[i - 1]), reason: l.id);
        }
      }
      expect(catalogoLogros.any((l) => l.id == 'tomo_agua'), isTrue);
    });

    test('cada nivel tiene estrellas, número y palabra propias', () {
      expect(Tier.values.map((t) => t.estrellas), [1, 2, 3]);
      expect(Tier.values.map((t) => t.numero),
          ['Nivel 1', 'Nivel 2', 'Nivel 3']);
      expect(Tier.values.map((t) => t.palabra),
          ['Primeros pasos', 'Buena racha', 'Hábito logrado']);
    });

    test('colores de tier con contraste ≥ 3:1 en claro y oscuro', () {
      for (final t in Tier.values) {
        expect(razonContraste(t.colorClaro, Colors.white),
            greaterThanOrEqualTo(3), reason: '${t.palabra} claro');
        expect(razonContraste(t.colorOscuro, const Color(0xFF0F172A)),
            greaterThanOrEqualTo(3), reason: '${t.palabra} oscuro');
      }
    });
  });

  group('tiers y liga', () {
    test('tierDesdeProgreso en cada borde', () {
      const u = [3, 14, 30];
      expect(tierDesdeProgreso(u, 0), isNull);
      expect(tierDesdeProgreso(u, 2), isNull);
      expect(tierDesdeProgreso(u, 3), Tier.primerosPasos);
      expect(tierDesdeProgreso(u, 13), Tier.primerosPasos);
      expect(tierDesdeProgreso(u, 14), Tier.buenaRacha);
      expect(tierDesdeProgreso(u, 29), Tier.buenaRacha);
      expect(tierDesdeProgreso(u, 30), Tier.habitoLogrado);
      expect(tierDesdeProgreso(u, 9999), Tier.habitoLogrado);
    });

    test('ligaDesdePuntos en cada borde', () {
      for (var i = 0; i < kUmbralesLiga.length; i++) {
        expect(ligaDesdePuntos(kUmbralesLiga[i] - 1),
            i == 0 ? isNull : Tier.values[i - 1]);
        expect(ligaDesdePuntos(kUmbralesLiga[i]), Tier.values[i]);
      }
    });

    test('textos de progreso y resumen', () {
      final agua = logro('tomo_agua');
      expect(textoProgreso(agua, 12), '12 de 14 días para Buena racha');
      expect(textoProgreso(agua, 30), 'Completado');
      expect(textoProgreso(agua, 0), '0 de 3 días para Primeros pasos');
      expect(resumenLiga(kUmbralesLiga[1]),
          'Estás en Buena racha. Tienes ${kUmbralesLiga[1]} puntos. '
          'Te faltan ${kUmbralesLiga[2] - kUmbralesLiga[1]} para Hábito logrado.');
      expect(fraseFelicitacion(agua, Tier.buenaRacha),
          'Llegaste a Buena racha en Tomo agua. Sigue así.');
    });
  });

  group('registro de hechos', () {
    test('una vez por día, nunca baja y no cuenta dos veces', () {
      final r = RegistroLogros();
      expect(r.registrarDia('2026-11-22', dia(vasos: 8)), isTrue);
      expect(r.registrarDia('2026-11-22', dia(vasos: 8)), isFalse);
      expect(r.valores()['tomo_agua'], 1);

      // El contador del día baja (por ejemplo, se reinicia la app): no resta.
      r.registrarDia('2026-11-22', dia(vasos: 0));
      expect(r.valores()['tomo_agua'], 1);
      expect(r.valores()['vaso_a_vaso'], 8);
    });

    test('Vaso a vaso suma los máximos diarios', () {
      final r = RegistroLogros()
        ..registrarDia('d1', dia(vasos: 3))
        ..registrarDia('d1', dia(vasos: 5))
        ..registrarDia('d1', dia(vasos: 2))
        ..registrarDia('d2', dia(vasos: 4));
      expect(r.valores()['vaso_a_vaso'], 9);
    });

    test('tareas, remedios, rutinas y eventos', () {
      final r = RegistroLogros()
        ..registrarDia(
          'd1',
          dia(
            comidas: true,
            tareas: [
              (titulo: 'Tomar mis remedios', sprite: 'remedios', hecha: true),
              (titulo: 'Hacer ejercicio', sprite: 'ejercicio', hecha: true),
              (titulo: 'Ir a dormir', sprite: 'dormir', hecha: false),
              (titulo: 'Lavarme los dientes', sprite: 'dientes', hecha: true),
            ],
            rutinas: ['r1'],
          ),
        )
        ..registrarDia('d1', dia(rutinas: ['r1']))
        ..registrarEvento('frase_transporte')
        ..registrarEvento('llamar_familia');
      final v = r.valores();
      expect(v['remedios'], 1);
      expect(v['me_muevo'], 1);
      expect(v['duermo'], 0);
      expect(v['higiene'], 1);
      expect(v['como_bien'], 1);
      expect(v['constancia'], 1);
      expect(v['rutina_perfecta'], 1);
      expect(v['explorador'], 1);
      expect(v['contacto'], 1);
    });

    test('remedios: el día cuenta solo con todos marcados', () {
      final r = RegistroLogros()
        ..registrarDia(
          'd1',
          dia(tareas: [
            (titulo: 'Tomar mis remedios', sprite: 'remedios', hecha: true),
            (titulo: 'Remedio de la noche', sprite: null, hecha: false),
          ]),
        );
      expect(r.valores()['remedios'], 0);
    });

    test('varios umbrales a la vez: un aviso con el más alto, sin repetir',
        () {
      final r = RegistroLogros();
      for (var i = 0; i < 14; i++) {
        r.registrarDia('d$i', dia(vasos: 8));
      }
      final avisos = r.tomarAvisos();
      final agua = avisos.where((a) => a.$1.id == 'tomo_agua').toList();
      expect(agua, hasLength(1));
      expect(agua.single.$2, Tier.buenaRacha);

      final recargado = RegistroLogros.desdeJson(jsonEncode(r.toJson()));
      expect(recargado.tomarAvisos().where((a) => a.$1.id == 'tomo_agua'),
          isEmpty);
      expect(recargado.valores()['tomo_agua'], 14);
    });

    test('los puntos solo suben', () {
      final r = RegistroLogros();
      var antes = 0;
      for (var i = 0; i < 20; i++) {
        r.registrarDia('d$i', dia(vasos: i.isEven ? 8 : 0));
        final ahora = puntosTotales(r.valores());
        expect(ahora, greaterThanOrEqualTo(antes));
        antes = ahora;
      }
    });

    test('JSON dañado parte de cero sin fallar', () {
      expect(RegistroLogros.desdeJson('{roto').valores()['tomo_agua'], 0);
      expect(RegistroLogros.desdeJson('[1,2]').valores()['tomo_agua'], 0);
    });
  });

  group('pantalla', () {
    for (final oscuro in [false, true]) {
      for (final alto in [false, true]) {
        testWidgets('trofeos sin empezar y alcanzados '
            '(${oscuro ? 'oscuro' : 'claro'}, alto contraste: $alto)', (
          tester,
        ) async {
          appState.accessibilityHighContrast = alto;
          addTearDown(() => appState.accessibilityHighContrast = false);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                brightness: oscuro ? Brightness.dark : Brightness.light,
              ),
              home: Scaffold(
                body: Wrap(
                  children: [
                    const Trofeo(tier: null),
                    for (final t in Tier.values) Trofeo(tier: t),
                  ],
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(Trofeo), findsNWidgets(Tier.values.length + 1));
        });
      }
    }

    testWidgets('tarjeta: Semantics correcto y Duration.zero con reduceMotion',
        (tester) async {
      appState.accessibilityReduceMotion = true;
      addTearDown(() => appState.accessibilityReduceMotion = false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TarjetaLogro(logro: logro('tomo_agua'), valor: 12, onTap: () {}),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(
          'Tomo agua, tier Primeros pasos, 12 de 14 días para Buena racha',
        ),
        findsOneWidget,
      );
      final anim = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(anim.duration, Duration.zero);
    });

    testWidgets('Vitrina vacía invita a empezar con agua', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: PantallaLogros(hablar: (_) async {})),
      );
      expect(
        find.text('Aún no tienes trofeos. ¿Empezamos con un vaso de agua?'),
        findsOneWidget,
      );
      expect(find.text('Mi nivel: Sin empezar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
