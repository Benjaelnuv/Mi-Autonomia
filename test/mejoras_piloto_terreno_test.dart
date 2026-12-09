import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/asistente/acciones_asistente.dart';
import 'package:itsmylife/features/juegos/logica_camino_numeros.dart';
import 'package:itsmylife/features/juegos/logica_rompecabezas.dart';
import 'package:itsmylife/features/juegos/pantalla_camino_numeros.dart';
import 'package:itsmylife/features/juegos/pantalla_rompecabezas.dart';
import 'package:itsmylife/features/mi_dia/mi_dia_logica.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';
import 'package:itsmylife/features/tasks/parser_voz_tarea.dart';
import 'package:itsmylife/models/actividad_model.dart';
import 'package:itsmylife/screens/entretenimiento.dart';
import 'package:itsmylife/services/actividades_cache_service.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:itsmylife/services/voz/limpiador_habla_disfluente.dart';
import 'package:itsmylife/services/voz/parser_numeros_es.dart';
import 'package:itsmylife/services/voz/stt_service.dart';
import 'package:itsmylife/shared/widgets/boton_dictado_input.dart';
import 'package:itsmylife/shared/widgets/editor_turno_semanal.dart';

class _SttFalsoManual extends SttService {
  _SttFalsoManual({required this.parciales});

  final List<String> parciales;
  String ultimoEntregado = '';
  void Function(String)? _onResult;

  @override
  Future<bool> escucharConVad(
    void Function(String texto) onResult, {
    void Function(String textoParcial)? onPartial,
    void Function(bool hablando, double nivelNormalizado)? onActividadVoz,
    VoidCallback? onFinalizadoSinTexto,
  }) async {
    _onResult = onResult;
    for (final p in parciales) {
      ultimoEntregado = p;
      onPartial?.call(p);
    }
    return true;
  }

  @override
  Future<String> finalizarYEntregar() async {
    _onResult?.call(ultimoEntregado);
    return ultimoEntregado;
  }

  @override
  Future<void> detener() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const homeWidgetChannel = MethodChannel('home_widget');
  const ttsChannel = MethodChannel('flutter_tts');
  final secureValues = <String, String>{};

  setUp(() {
    secureValues.clear();
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(secureChannel, (call) async {
      switch (call.method) {
        case 'read':
          return secureValues[call.arguments['key'] as String];
        case 'write':
          secureValues[call.arguments['key'] as String] =
              call.arguments['value'] as String;
          return null;
        case 'delete':
          secureValues.remove(call.arguments['key'] as String);
          return null;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(homeWidgetChannel, (_) async => true);
    messenger.setMockMethodCallHandler(ttsChannel, (_) async => 1);
    appState
      ..accessibilityReduceMotion = true
      ..accessibilityHighContrast = false
      ..accessibilityAutoRead = false;
    appState.tasks.clear();
    appState.routines.clear();
    appState.calendarEvents.clear();
    appState.setWorkShift(null);
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(secureChannel, null);
    messenger.setMockMethodCallHandler(homeWidgetChannel, null);
    messenger.setMockMethodCallHandler(ttsChannel, null);
    appState.tasks.clear();
    appState.routines.clear();
    appState.calendarEvents.clear();
    appState.setWorkShift(null);
    appState.accessibilityReduceMotion = false;
  });

  group('Limpiador de habla disfluente y pausada', () {
    test('elimina repeticiones, muletillas y sílabas truncas sin dañar artículos', () {
      expect(
        limpiarHablaDisfluente(
          'Ya ahora voy a hacer la ta tarea de de de lavar lavar la ropa',
        ),
        'Ya ahora voy a hacer la tarea de lavar la ropa',
      );
      expect(
        limpiarHablaDisfluente('Yo vo-vo-voy a hacer la ca cama, cama'),
        'Yo voy a hacer la cama',
      );
      expect(
        limpiarHablaDisfluente('mmm eh comprar pan en enero y ver la lámpara'),
        'comprar pan en enero y ver la lámpara',
      );
      expect(
        limpiarHablaDisfluente('tomar re remedios de desayuno'),
        'tomar remedios de desayuno',
      );
      expect(
        limpiarHablaDisfluente('voy a ir voy a ir al taller'),
        'voy a ir al taller',
      );
    });

    test('combinarSegmentosVoz fusiona reenganches sin duplicar borde', () {
      expect(
        combinarSegmentosVoz('comprar pan', 'pan a las diez'),
        'comprar pan a las diez',
      );
      expect(
        combinarSegmentosVoz('voy a lavar', 'voy a lavar la ropa'),
        'voy a lavar la ropa',
      );
    });
  });

  group('Parser profesional de números hablados en español', () {
    test('extrae montos chilenos variados con palabras, dígitos y decimales', () {
      expect(extraerNumeroEspanol('10 mil pesos'), 10000);
      expect(extraerNumeroEspanol('diez mil pesos'), 10000);
      expect(extraerNumeroEspanol('10 mil 500'), 10500);
      expect(extraerNumeroEspanol('diez mil quinientos pesos'), 10500);
      expect(extraerNumeroEspanol(r'$10,000.00'), 10000);
      expect(extraerNumeroEspanol('10.000,00'), 10000);
      expect(extraerNumeroEspanol('diez lucas'), 10000);
      expect(extraerNumeroEspanol('dos lucas y media'), 2500);
      expect(extraerNumeroEspanol('luca y media'), 1500);
      expect(extraerNumeroEspanol('veintiún mil pesos'), 21000);
      expect(extraerNumeroEspanol('2 millones'), 2000000);
      expect(extraerNumeroEspanol('un millón doscientos mil pesos'), 1200000);
      expect(normalizarDigitosVozEs('diez mil pesos', formatoMiles: true), '10.000');
      expect(normalizarDigitosVozEs('10 mil 500', formatoMiles: true), '10.500');
    });

    test('Asistente y Tareas integran limpieza de habla y montos/horas habladas', () {
      final gasto = detectarAccionAsistente('Gasté diez mil pesos en almuerzo');
      expect(gasto, isA<AccionRegistrarGasto>());
      expect((gasto as AccionRegistrarGasto).monto, 10000);

      final ingreso = detectarAccionAsistente('Recibí 20 lucas de sueldo');
      expect(ingreso, isA<AccionRegistrarIngreso>());
      expect((ingreso as AccionRegistrarIngreso).monto, 20000);

      final t1 = extraerTareaYHoraDeVoz(
        'ya ahora voy a hacer la ta tarea de de lavar lavar la ropa',
      );
      expect(t1.titulo, 'Lavar la ropa');

      final t2 = extraerTareaYHoraDeVoz(
        'yo vo-vo-voy a hacer la ca cama cama a las ocho y media',
      );
      expect(t2.titulo, 'Hacer la cama');
      expect(t2.hora, const TimeOfDay(hour: 8, minute: 30));
    });

    testWidgets('BotonDictadoInput convierte "diez mil pesos" y rescata parcial al detener', (
      tester,
    ) async {
      final ctrl = TextEditingController();
      final stt = _SttFalsoManual(parciales: ['diez mil pesos']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                suffixIcon: BotonDictadoInput(
                  controller: ctrl,
                  esMonto: true,
                  stt: stt,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(ctrl.text, '10.000');

      // Tocar para detener no borra el monto ya captado.
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(ctrl.text, '10.000');
    });
  });

  group('Selección de idioma STT multi-dispositivo', () {
    test('elige español disponible con prioridad Chile -> Latam -> sistema', () {
      expect(elegirLocaleEspanol(['en_US', 'es_US', 'es_419']), 'es_419');
      expect(elegirLocaleEspanol(['es-CL', 'es-ES']), 'es-CL');
      expect(elegirLocaleEspanol(['en_US', 'fr_FR']), isNull);
    });
  });

  group('Turnos laborales flexibles por día', () {
    test('shiftsFor devuelve horario distinto para martes y jueves y persiste en JSON', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(
        prefs,
        secureStorage: const FlutterSecureStorage(),
      );
      final estado = EstadoAplicacion();
      await estado.configure(storage);

      estado.setWorkShift(
        TurnoLaboral(
          description: 'Mi trabajo',
          weekdays: const {DateTime.tuesday, DateTime.thursday},
          start: const TimeOfDay(hour: 8, minute: 0),
          end: const TimeOfDay(hour: 14, minute: 30),
          horariosPorDia: {
            DateTime.tuesday: const HorarioDiaTurno(
              inicio: TimeOfDay(hour: 8, minute: 0),
              fin: TimeOfDay(hour: 14, minute: 30),
            ),
            DateTime.thursday: const HorarioDiaTurno(
              inicio: TimeOfDay(hour: 13, minute: 10),
              fin: TimeOfDay(hour: 17, minute: 30),
            ),
          },
        ),
      );

      final martes = DateTime(2026, 12, 8); // martes
      final miercoles = DateTime(2026, 12, 9); // miércoles
      final jueves = DateTime(2026, 12, 10); // jueves

      expect(estado.shiftsFor(martes).single.start, const TimeOfDay(hour: 8, minute: 0));
      expect(estado.shiftsFor(martes).single.end, const TimeOfDay(hour: 14, minute: 30));
      expect(estado.shiftsFor(miercoles), isEmpty);
      expect(estado.shiftsFor(jueves).single.start, const TimeOfDay(hour: 13, minute: 10));
      expect(estado.shiftsFor(jueves).single.end, const TimeOfDay(hour: 17, minute: 30));

      // Recarga desde disco
      final estado2 = EstadoAplicacion();
      await estado2.configure(storage);
      expect(estado2.workShift, isNotNull);
      expect(estado2.workShift!.tieneHorariosDistintos, isTrue);
      expect(
        estado2.shiftsFor(jueves).single.start,
        const TimeOfDay(hour: 13, minute: 10),
      );
      expect(
        estado2.shiftsFor(jueves).single.end,
        const TimeOfDay(hour: 17, minute: 30),
      );
    });

    testWidgets('EditorTurnoSemanal y selector :10 funcionan en 320 dp a 2.0x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final turno = TurnoLaboral(
        description: 'Mi turno',
        weekdays: {DateTime.tuesday, DateTime.thursday},
        start: const TimeOfDay(hour: 8, minute: 0),
        end: const TimeOfDay(hour: 14, minute: 30),
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => EditorTurnoSemanal(
                  shift: turno,
                  alCambiar: () => setState(() {}),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(const Key('turno_modo_por_dia')));
      await tester.tap(find.byKey(const Key('turno_modo_por_dia')));
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('turno_dia_chip_4')));
      await tester.tap(find.byKey(const Key('turno_dia_chip_4')));
      await tester.pump();

      await tester.ensureVisible(find.byKey(const Key('turno_tocar_Entro')));
      await tester.tap(find.byKey(const Key('turno_tocar_Entro')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('digital_min_10')));
      await tester.tap(find.byKey(const Key('digital_min_10')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('digital_hora_confirmar')));
      await tester.pumpAndSettle();

      expect(turno.inicioParaDia(DateTime.thursday)?.minute, 10);
      expect(tester.takeException(), isNull);
    });
  });

  group('Tareas no completadas: sin arrastre infinito y con feedback', () {
    test('tarea de hace 2 días NO se repite en aviso de hoy pero sigue en su día', () {
      final lunes = DateTime(2026, 12, 7);
      final martes = DateTime(2026, 12, 8, 10, 0);
      final miercoles = DateTime(2026, 12, 9, 10, 0);

      final tareaLunes = ElementoTarea(
        title: 'Regar el jardín',
        icon: Icons.park,
        color: Colors.green,
        fecha: lunes,
        done: false,
      );
      appState.tasks.add(tareaLunes);

      // Martes (día siguiente): sí aparece en aviso de ayer.
      expect(appState.tareasNoCompletadasAnteriores(ahora: martes), hasLength(1));
      // Miércoles (hace 2 días): ya no se sigue arrastrando infinito.
      expect(appState.tareasNoCompletadasAnteriores(ahora: miercoles), isEmpty);
      // Pero en el historial del lunes sigue visible como No completada.
      final itemsLunes = itemsDelDia(
        dia: lunes,
        ahora: miercoles,
        tareas: appState.tasks,
        rutinas: const [],
        eventos: const [],
      );
      expect(itemsLunes, hasLength(1));
      expect(estadoDe(itemsLunes.single, miercoles, esDiaPasado: true), EstadoItem.noCompletado);
    });

    testWidgets('botón "Ya la hice" marca completada la tarea de ayer y quita el aviso', (
      tester,
    ) async {
      final ahora = DateTime(2026, 12, 9, 10, 0);
      final ayer = DateTime(2026, 12, 8);
      final tareaAyer = ElementoTarea(
        title: 'Doblar ropa',
        icon: Icons.checkroom,
        color: Colors.blue,
        fecha: ayer,
        done: false,
      );
      appState.tasks.add(tareaAyer);

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: messengerKey,
          home: PantallaMiDia(ahora: () => ahora, hablar: (_) async {}),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('tarea_anterior_hecha_Doblar ropa')));
      await tester.pump();

      expect(tareaAyer.done, isTrue);
      expect(tareaAyer.avisoDescartado, isTrue);
      expect(find.byKey(const Key('mi_dia_no_completadas_anteriores')), findsNothing);
    });
  });

  group('Minijuegos de rompecabezas accesibles', () {
    test('todos los niveles de Camino de Números tienen solución hamiltoniana válida', () {
      for (final nivel in kNivelesCaminoNumeros) {
        final estado = EstadoCaminoNumeros(nivel);
        expect(estado.camino.single, nivel.solucion.first);
        for (var i = 1; i < nivel.solucion.length; i++) {
          expect(
            estado.tocarCelda(nivel.solucion[i]),
            isTrue,
            reason: 'Paso $i falló en nivel ${nivel.id}',
          );
        }
        expect(estado.resuelto, isTrue, reason: 'Nivel ${nivel.id} no resuelto');
        expect(estado.deshacer(), isTrue);
        expect(estado.resuelto, isFalse);
        expect(estado.siguientePista(), nivel.solucion.last);
      }
    });

    test('Rompecabezas permite resolver con pista y 2 toques sin arrastre', () {
      final estado = EstadoRompecabezas(kEscenasRompecabezas.first, semilla: 2);
      expect(estado.resuelto, isFalse);
      var guard = 0;
      while (!estado.resuelto && guard < 20) {
        final pista = estado.obtenerPista()!;
        estado.tocarPosicion(pista.origen);
        estado.tocarPosicion(pista.destino);
        guard++;
      }
      expect(estado.resuelto, isTrue);
    });

    testWidgets('Camino de números y Rompecabezas sin overflow en 320 dp a 2.0x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final pantalla in const [
        PantallaCaminoNumeros(),
        PantallaRompecabezas(),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: pantalla,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'Mi tiempo libre abre directo en En casa con minijuegos arriba de recomendaciones',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const MaterialApp(home: PantallaEntretenimiento()),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('seccion_minijuegos_inicio')), findsOneWidget);
        expect(find.byKey(const Key('juego_camino_numeros_btn')), findsOneWidget);
        expect(find.byKey(const Key('juego_rompecabezas_btn')), findsOneWidget);
        expect(find.text('Minecraft (Modo Creativo)'), findsOneWidget);

        final topMinijuegos = tester
            .getTopLeft(find.byKey(const Key('seccion_minijuegos_inicio')))
            .dy;
        final topMinecraft = tester
            .getTopLeft(find.text('Minecraft (Modo Creativo)'))
            .dy;
        expect(topMinijuegos, lessThan(topMinecraft));
      },
    );

    testWidgets(
      'Catálogo mensual separa películas, videojuegos y actividades sin solapar géneros',
      (tester) async {
        ActividadesCacheService.actividadesDePrueba = const [
          ActividadModel(
            id: 'a1',
            titulo: 'Taller de cerámica',
            descripcion: 'Actividad creativa guiada.',
            categoria: 'actividades',
            costo: 'gratis',
            duracionMin: 45,
            verificada: true,
            fuente: 'Municipalidad',
          ),
          ActividadModel(
            id: 'p1',
            titulo: 'Intensamente',
            descripcion: 'Película sobre emociones.',
            categoria: 'peliculas',
            costo: 'bajo',
            duracionMin: 95,
            verificada: true,
            fuente: 'iTunes Chile',
          ),
          ActividadModel(
            id: 'j1',
            titulo: 'Unpacking',
            descripcion: 'Juego tranquilo de ordenar cajas.',
            categoria: 'videojuegos',
            costo: 'bajo',
            duracionMin: 30,
            verificada: true,
            fuente: 'Can I Play That?',
          ),
        ];
        addTearDown(() => ActividadesCacheService.actividadesDePrueba = null);

        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const MaterialApp(home: PantallaEntretenimiento()),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('catalogo_genero_peliculas')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('catalogo_genero_peliculas')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('catalogo_genero_videojuegos')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('catalogo_genero_videojuegos')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('catalogo_genero_actividades')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byKey(const Key('catalogo_genero_actividades')), findsOneWidget);

        // El orden visual de bloques separados debe ser Películas < Videojuegos < Actividades.
        final dyPeliculas = tester
            .getTopLeft(find.byKey(const Key('catalogo_genero_peliculas')))
            .dy;
        final dyVideojuegos = tester
            .getTopLeft(find.byKey(const Key('catalogo_genero_videojuegos')))
            .dy;
        final dyActividades = tester
            .getTopLeft(find.byKey(const Key('catalogo_genero_actividades')))
            .dy;
        expect(dyPeliculas, lessThan(dyVideojuegos));
        expect(dyVideojuegos, lessThan(dyActividades));

        await tester.scrollUntilVisible(
          find.text('Actividades'),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Actividades'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('catalogo_genero_actividades')), findsOneWidget);
        expect(find.byKey(const Key('catalogo_genero_peliculas')), findsNothing);
        expect(find.byKey(const Key('catalogo_genero_videojuegos')), findsNothing);
        expect(find.text('Taller de cerámica'), findsOneWidget);
        expect(find.text('Intensamente'), findsNothing);
      },
    );
  });
}
