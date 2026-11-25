import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/features/pictogramas/catalogo_pictogramas.dart';
import 'package:itsmylife/features/pictogramas/datos_opciones.dart';
import 'package:itsmylife/features/pictogramas/estaciones_frecuentes.dart';
import 'package:itsmylife/features/pictogramas/metro_lineas.dart';
import 'package:itsmylife/features/pictogramas/opciones_pictograma.dart';
import 'package:itsmylife/features/pictogramas/pantalla_pictogramas.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Voz falsa: anota cada frase que se habla.
class VozFalsa {
  final List<String> frases = [];
  Future<void> call(String frase) async => frases.add(frase);
}

Future<StorageService> _almacen([Map<String, Object> valores = const {}]) {
  SharedPreferences.setMockInitialValues(valores);
  return StorageService.create();
}

Future<VozFalsa> _abrir(
  WidgetTester tester, {
  CategoriaPictograma? categoria,
  String? inicial,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final voz = VozFalsa();
  final almacen = await _almacen();
  await tester.pumpWidget(
    MaterialApp(
      home: PantallaPictogramas(
        categoriaInicial: categoria,
        pictogramaInicialId: inicial,
        hablador: voz.call,
        obtenerAlmacen: () async => almacen,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return voz;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('datos', () {
    test('cada línea tiene sus estaciones, sin duplicados ni vacíos', () {
      const esperado = {
        'metro_l1': 27,
        'metro_l2': 26,
        'metro_l3': 21,
        'metro_l4': 23,
        'metro_l4a': 6,
        'metro_l5': 30,
        'metro_l6': 10,
      };
      for (final e in esperado.entries) {
        final g = grupoDePictograma(e.key)!;
        final titulos = g.opciones.map((o) => o.titulo).toList();
        expect(titulos.length, e.value, reason: e.key);
        expect(titulos.toSet().length, titulos.length, reason: e.key);
        expect(titulos.every((t) => t.trim().isNotEmpty), isTrue);
        expect(g.opciones.map((o) => o.id).toSet().length, titulos.length);
      }
    });

    test('todo padre existe en el catálogo y las emergencias no tienen grupo',
        () {
      final ids = catalogoPictogramas.map((p) => p.id).toSet();
      for (final g in gruposOpciones) {
        expect(ids.contains(g.pictogramaPadreId), isTrue, reason: g.id);
      }
      for (final id in kPictogramasEmergencia) {
        expect(ids.contains(id), isTrue);
        expect(grupoDePictograma(id), isNull);
      }
    });

    test('frases con la gramática de cada línea', () {
      final l1 = grupoDePictograma('metro_l1')!;
      OpcionPictograma op(GrupoOpciones g, String t) =>
          g.opciones.firstWhere((o) => o.titulo == t);
      expect(l1.fraseCon(op(l1, 'Los Héroes')),
          'Voy a la estación Los Héroes, Línea 1.');
      expect(l1.fraseCon(op(l1, 'Estación Central')),
          'Voy a la Estación Central, Línea 1.');
      final l4a = grupoDePictograma('metro_l4a')!;
      expect(l4a.fraseCon(op(l4a, 'Santa Rosa')),
          'Voy a la estación Santa Rosa, Línea 4A.');
    });

    test('validarOpcionNueva: vacío, largo y duplicado', () {
      final existentes = grupoDePictograma('metro_l1')!.opciones;
      expect(validarOpcionNueva('   ', existentes), isNotNull);
      expect(validarOpcionNueva('x' * (kMaxLargoOpcion + 1), existentes),
          isNotNull);
      expect(validarOpcionNueva('  los héroes ', existentes), isNotNull);
      expect(validarOpcionNueva('Mi plaza', existentes), isNull);
    });

    test('las opciones propias persisten y el JSON dañado no rompe nada',
        () async {
      final almacen = AlmacenOpcionesPersonalizadas(await _almacen());
      await almacen.agregar('quiero_comer', '  un pan ');
      final propias = almacen.de('quiero_comer');
      expect(propias.single.titulo, 'un pan');
      expect(propias.single.esPersonalizada, isTrue);
      await almacen.quitar('quiero_comer', 'UN PAN');
      expect(almacen.de('quiero_comer'), isEmpty);

      final danado = AlmacenOpcionesPersonalizadas(
        await _almacen({kClaveOpcionesPictogramas: '{no es json'}),
      );
      expect(danado.de('quiero_comer'), isEmpty);
    });

    test('combinacionesDe y contrasteSobre cumplen accesibilidad por línea',
        () {
      final combLosHeroes = combinacionesDe('metro_l1', 'Los Héroes');
      expect(combLosHeroes.map((l) => l.insignia), contains('L2'));

      final combSanPablo = combinacionesDe('metro_l1', 'San Pablo');
      expect(combSanPablo.map((l) => l.insignia), contains('L5'));

      final l1 = lineaMetroDeGrupo('metro_l1')!;
      final l2 = lineaMetroDeGrupo('metro_l2')!;
      expect(contrasteSobre(l1.color), Colors.white);
      expect(contrasteSobre(l2.color), kTextoOscuroAccesible);
    });

    test('estaciones frecuentes persisten hasta kMaxFrecuentes y resisten JSON dañado',
        () async {
      final almacen = AlmacenEstacionesFrecuentes(await _almacen());
      expect(await almacen.alternar('metro_l1', 'San Pablo'), isTrue);
      expect(await almacen.alternar('metro_l1', 'Los Héroes'), isTrue);
      expect(await almacen.alternar('metro_l1', 'Baquedano'), isTrue);
      expect(await almacen.alternar('metro_l1', 'Tobalaba'), isTrue);
      // Quinta frecuente no cabe hasta quitar una.
      expect(await almacen.alternar('metro_l1', 'Escuela Militar'), isFalse);
      expect(almacen.de('metro_l1'), hasLength(kMaxFrecuentes));

      // Quitar una y volver a guardar.
      expect(await almacen.alternar('metro_l1', 'Tobalaba'), isTrue);
      expect(almacen.de('metro_l1'), hasLength(kMaxFrecuentes - 1));

      final danado = AlmacenEstacionesFrecuentes(
        await _almacen({kClaveEstacionesFrecuentes: '{roto'}),
      );
      expect(danado.de('metro_l1'), isEmpty);
    });
  });

  group('pantalla', () {
    testWidgets('tocar "Línea 1" no habla; tocar una estación habla una vez',
        (tester) async {
      final voz = await _abrir(tester, categoria: CategoriaPictograma.transporte);
      await tester.tap(find.text('Metro Línea 1'));
      await tester.pumpAndSettle();
      expect(voz.frases, isEmpty);
      expect(find.text('Línea 1'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Héroes');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Los Héroes'));
      await tester.pumpAndSettle();
      expect(voz.frases, ['Voy a la estación Los Héroes, Línea 1.']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Borrar quita el último paso', (tester) async {
      final voz = await _abrir(tester, inicial: 'metro_l4a');
      await tester.tap(find.text('Santa Rosa'));
      await tester.pumpAndSettle();
      expect(voz.frases, hasLength(1));

      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();
      expect(find.text('Voy a la estación Santa Rosa, Línea 4A.'), findsNothing);
      expect(find.text('Línea 4A'), findsOneWidget); // sigue en el panel

      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();
      expect(find.text('Toca un dibujo para escucharlo.'), findsOneWidget);
    });

    testWidgets('un pictograma de emergencia habla de inmediato', (
      tester,
    ) async {
      final voz = await _abrir(
        tester,
        categoria: CategoriaPictograma.emocionSalud,
      );
      await tester.tap(find.text('Necesito ayuda'));
      await tester.pumpAndSettle();
      expect(voz.frases, hasLength(1));
      expect(find.text('Hablar'), findsNothing); // no abrió panel
    });

    for (final (id, titulo) in const [
      ('metro_l1', 'Línea 1'),
      ('metro_l2', 'Línea 2'),
      ('metro_l3', 'Línea 3'),
      ('metro_l4', 'Línea 4'),
      ('metro_l4a', 'Línea 4A'),
      ('metro_l5', 'Línea 5'),
    ]) {
      testWidgets('enlace directo a $id abre el panel sin hablar', (
        tester,
      ) async {
        final voz = await _abrir(
          tester,
          categoria: CategoriaPictograma.transporte,
          inicial: id,
        );
        expect(voz.frases, isEmpty);
        expect(find.text(titulo), findsOneWidget);
        expect(find.text('Hablar'), findsOneWidget);
      });
    }

    testWidgets('agregar una opción propia y quitarla con Deshacer', (
      tester,
    ) async {
      await _abrir(tester, inicial: 'quiero_comer');
      expect(find.byType(Slider), findsNothing);
      await tester.tap(find.byTooltip('Editar mis opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agregar opción'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'un pan');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      // En grilla paginada 2x3, la nueva opción puede estar en la última página.
      while (find.text('un pan').evaluate().isEmpty &&
          find.text('Más opciones').evaluate().isNotEmpty) {
        await tester.tap(find.text('Más opciones'));
        await tester.pumpAndSettle();
      }
      expect(find.text('un pan'), findsOneWidget);

      await tester.tap(find.byTooltip('Editar mis opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quitar opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('un pan'));
      await tester.pumpAndSettle();
      expect(find.text('Deshacer'), findsOneWidget);
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(find.text('un pan'), findsOneWidget);
    });

    testWidgets('Metro: sin Slider, fuente única de verdad y frecuentes en 1 toque', (
      tester,
    ) async {
      final voz = await _abrir(tester, inicial: 'metro_l1');
      expect(find.byType(Slider), findsNothing);
      expect(find.text('Toca una estación para elegirla.'), findsOneWidget);
      // Combinación L5 visible en San Pablo (primera estación de L1).
      expect(find.text('L5'), findsWidgets);

      // Fijar San Pablo como frecuente.
      await tester.tap(find.byTooltip('Guardar San Pablo en mis frecuentes'));
      await tester.pumpAndSettle();
      expect(find.text('Mis frecuentes'), findsOneWidget);

      // Tocar San Pablo actualiza la frase superior y habla una vez.
      await tester.tap(find.text('San Pablo').first);
      await tester.pumpAndSettle();
      expect(find.text('Voy a la estación San Pablo, Línea 1.'), findsOneWidget);
      expect(voz.frases, ['Voy a la estación San Pablo, Línea 1.']);
    });
  });
}
