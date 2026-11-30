import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/models/clima_model.dart';
import 'package:itsmylife/models/evento_global_model.dart';
import 'package:itsmylife/features/asistente/acciones_asistente.dart';
import 'package:itsmylife/features/economia/calculadora_vuelto.dart';
import 'package:itsmylife/features/economia/hoja_calculadora_vuelto.dart';
import 'package:itsmylife/features/pictogramas/guia_viaje_metro.dart';
import 'package:itsmylife/features/pictogramas/pantalla_guia_viaje.dart';
import 'package:itsmylife/features/salud/remedios_model.dart';
import 'package:itsmylife/features/salud/tarjeta_remedios.dart';
import 'package:itsmylife/screens/actualizacion_screen.dart';
import 'package:itsmylife/screens/settings.dart';
import 'package:itsmylife/services/actualizacion_service.dart';
import 'package:itsmylife/shared/widgets/easter_egg_pixel_art.dart';
import 'package:itsmylife/shared/widgets/selector_horario_turno.dart';
import 'package:itsmylife/services/display_refresh_service.dart';
import 'package:itsmylife/services/phone_notification_service.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:itsmylife/services/voz/speech_text_normalizer.dart';
import 'package:itsmylife/services/voz/tts_service.dart';

void main() {
  group('Guía de viaje Metro de Santiago', () {
    test('calcula ruta en una sola línea sin combinaciones', () {
      final ruta = calcularRutaMetro('Escuela Militar', 'Baquedano');
      expect(ruta, isNotNull);
      expect(ruta!.totalCombinaciones, 0);
      expect(ruta.tramos.length, 1);
      expect(ruta.tramos.first.linea.id, 'metro_l1');
      expect(ruta.tramos.first.desde, 'Escuela Militar');
      expect(ruta.tramos.first.hasta, 'Baquedano');
      expect(ruta.resumenHablado, contains('Paso 1'));
    });

    test('calcula ruta con combinación entre Línea 1 y Línea 2', () {
      final ruta = calcularRutaMetro('Escuela Militar', 'El Llano');
      expect(ruta, isNotNull);
      expect(ruta!.totalCombinaciones, 1);
      expect(ruta.tramos.length, 2);
      expect(ruta.tramos[0].linea.id, 'metro_l1');
      expect(ruta.tramos[0].hasta, 'Los Héroes');
      expect(ruta.tramos[1].linea.id, 'metro_l2');
      expect(ruta.tramos[1].desde, 'Los Héroes');
      expect(ruta.tramos[1].hasta, 'El Llano');
    });

    test('maneja mismo origen y destino', () {
      final ruta = calcularRutaMetro('Tobalaba', 'Tobalaba');
      expect(ruta, isNotNull);
      expect(ruta!.tramos, isEmpty);
      expect(ruta.totalEstaciones, 0);
    });

    testWidgets('PantallaGuiaViajeMetro muestra instrucciones paso a paso', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PantallaGuiaViajeMetro(origenInicial: 'Escuela Militar'),
        ),
      );
      expect(find.text('Cómo llegar en Metro'), findsOneWidget);
      expect(find.text('Escuela Militar'), findsOneWidget);

      await tester.tap(find.byKey(const Key('guia_metro_destino')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Baquedano');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('guia_metro_escuchar')), findsOneWidget);
      expect(find.textContaining('Paso 1'), findsOneWidget);
    });
  });

  group('Calculadora visual de vuelto CLP', () {
    test('desglosa vuelto en billetes y monedas chilenos', () {
      final res = calcularVueltoClp(precio: 6500, pagado: 10000);
      expect(res.alcanza, isTrue);
      expect(res.vuelto, 3500);
      expect(res.desglose.length, 3);
      expect(res.desglose[0].denominacion.valor, 2000);
      expect(res.desglose[0].cantidad, 1);
      expect(res.desglose[1].denominacion.valor, 1000);
      expect(res.desglose[1].cantidad, 1);
      expect(res.desglose[2].denominacion.valor, 500);
      expect(res.desglose[2].cantidad, 1);
    });

    test('informa cuando falta dinero', () {
      final res = calcularVueltoClp(precio: 5000, pagado: 2000);
      expect(res.alcanza, isFalse);
      expect(res.falta, 3000);
      expect(res.explicacionLecturaFacil, contains('faltan'));
    });

    test('informa pago exacto sin vuelto', () {
      final res = calcularVueltoClp(precio: 1500, pagado: 1500);
      expect(res.alcanza, isTrue);
      expect(res.vuelto, 0);
      expect(res.explicacionLecturaFacil, contains('justo'));
    });

    testWidgets('HojaCalculadoraVuelto suma billetes al tocar', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: HojaCalculadoraVuelto()),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '3500');
      await tester.pump();
      await tester.tap(find.text('+\$5.000'));
      await tester.pump();
      expect(find.text('Pagas con: \$5.000'), findsOneWidget);
      expect(find.textContaining('\$1.500'), findsWidgets);
    });
  });

  group('Módulo Mis remedios', () {
    test('persiste, ordena por hora y registra toma diaria sin duplicar', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create();
      final almacen = AlmacenRemedios(storage);

      await almacen.agregar(
        Remedio(id: 'r2', nombre: 'Vitamina D', hora: 20, minuto: 0),
      );
      await almacen.agregar(
        Remedio(id: 'r1', nombre: 'Eutirox', hora: 8, minuto: 30),
      );

      final cargados = almacen.cargar();
      expect(cargados.length, 2);
      expect(cargados.first.nombre, 'Eutirox');
      expect(cargados.first.tomadoHoy, isFalse);

      final hoy = DateTime(2026, 11, 25);
      final trasToma = await almacen.alternarTomaHoy('r1', hoy: hoy);
      expect(trasToma.first.tomadoEnDia(hoy), isTrue);
      expect(
        trasToma.first.tomadoEnDia(DateTime(2026, 11, 26)),
        isFalse,
      );

      final trasEliminar = await almacen.eliminar('r2');
      expect(trasEliminar.length, 1);
    });

    test('tolera JSON corrupto devolviendo lista vacía', () async {
      SharedPreferences.setMockInitialValues({
        AlmacenRemedios.clave: '{corrupto',
      });
      final storage = await StorageService.create();
      expect(AlmacenRemedios(storage).cargar(), isEmpty);
    });
  });

  group('Acciones directas del Asistente', () {
    test('detecta registro de agua', () {
      final a1 = detectarAccionAsistente('Anota que tomé agua');
      expect(a1, isA<AccionAgregarAgua>());
      expect((a1! as AccionAgregarAgua).vasos, 1);

      final a2 = detectarAccionAsistente('Tomé 2 vasos de agua');
      expect(a2, isA<AccionAgregarAgua>());
      expect((a2! as AccionAgregarAgua).vasos, 2);
    });

    test('no confunde preguntas informativas con acciones', () {
      expect(
        detectarAccionAsistente('Dime cuántos vasos de agua tomé hoy'),
        isNull,
      );
      expect(
        detectarAccionAsistente('¿Cómo voy con mi meta de agua?'),
        isNull,
      );
    });

    test('detecta nueva tarea con hora', () {
      final accion = detectarAccionAsistente(
        'Agrega tarea comprar pan a las 17:30',
      );
      expect(accion, isA<AccionAgregarTarea>());
      final tarea = accion! as AccionAgregarTarea;
      expect(tarea.titulo, 'Comprar pan');
      expect(tarea.hora, const TimeOfDay(hour: 17, minute: 30));
    });

    test('detecta gasto e ingreso con formato chileno', () {
      final gasto = detectarAccionAsistente('Gasté 3.000 en colación');
      expect(gasto, isA<AccionRegistrarGasto>());
      final g = gasto! as AccionRegistrarGasto;
      expect(g.monto, 3000);
      expect(g.motivo, 'Colación');

      final ingreso = detectarAccionAsistente('Recibí 20.000 de sueldo');
      expect(ingreso, isA<AccionRegistrarIngreso>());
      final ing = ingreso! as AccionRegistrarIngreso;
      expect(ing.monto, 20000);
      expect(ing.motivo, 'Sueldo');
    });

    test('modularización app_state mantiene métodos de economía y salud', () {
      final estado = EstadoAplicacion();
      estado.agregarSueldo(10000, 'Prueba');
      expect(estado.saldoBilletera, 10000);
      expect(estado.retirarDinero(3000, 'Pan'), isTrue);
      expect(estado.saldoBilletera, 7000);
      estado.registrarVasoDeAgua();
      expect(estado.waterGlassesToday, 1);
    });
  });

  group('Compatibilidad 60 Hz y 120 Hz', () {
    test('elige 120 Hz en pantallas comerciales 60/120 Hz y 60 Hz al reducir animaciones', () {
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [60.0, 120.0],
          preferirAltaFrecuencia: true,
        ),
        120.0,
      );
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [60.0, 120.0],
          preferirAltaFrecuencia: false,
        ),
        60.0,
      );
    });

    test('respeta pantallas de 60 Hz, 90 Hz y topa a 120 Hz en paneles de 144 Hz', () {
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [60.0],
          preferirAltaFrecuencia: true,
        ),
        60.0,
      );
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [60.0, 90.0],
          preferirAltaFrecuencia: true,
        ),
        90.0,
      );
      expect(
        DisplayRefreshService.elegirFrecuenciaObjetivo(
          const [60.0, 90.0, 120.0, 144.0],
          preferirAltaFrecuencia: true,
        ),
        120.0,
      );
    });
  });

  group('Límite diario de agua y precaución', () {
    test('activa precaución desde 10 vasos y bloquea al llegar a 12 vasos', () {
      final estado = EstadoAplicacion();
      for (var i = 0; i < 9; i++) {
        estado.registrarVasoDeAgua();
      }
      expect(estado.waterGlassesToday, 9);
      expect(estado.precaucionMuchaAgua, isFalse);
      expect(estado.limiteAguaAlcanzado, isFalse);

      estado.registrarVasoDeAgua(); // 10
      expect(estado.precaucionMuchaAgua, isTrue);
      expect(estado.limiteAguaAlcanzado, isFalse);

      estado.registrarVasoDeAgua(); // 11
      estado.registrarVasoDeAgua(); // 12
      expect(estado.waterGlassesToday, EstadoAplicacion.maxWaterGlasses);
      expect(estado.limiteAguaAlcanzado, isTrue);

      // Intentos extra no superan el límite seguro de 12 vasos.
      expect(estado.registrarVasoDeAgua(), isFalse);
      expect(estado.waterGlassesToday, EstadoAplicacion.maxWaterGlasses);
    });
  });

  group('Ajustes reactivos al instante', () {
    testWidgets(
      'cambiar modo oscuro, tamaño de letra y alto contraste aplica en el acto',
      (tester) async {
        appState.setDarkMode(false);
        appState.setEscalaTexto(1.0);
        appState.setAccessibilityHighContrast(false);

        await tester.pumpWidget(
          ListenableBuilder(
            listenable: appState,
            builder: (context, _) => MaterialApp(
              themeMode: appState.darkMode ? ThemeMode.dark : ThemeMode.light,
              theme: ThemeData.light(),
              darkTheme: ThemeData.dark(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(appState.escalaTexto),
                ),
                child: child!,
              ),
              home: const PantallaConfiguracion(),
            ),
          ),
        );

        expect(appState.darkMode, isFalse);
        await tester.tap(find.text('Modo oscuro'));
        await tester.pump();
        expect(appState.darkMode, isTrue);
        expect(find.text('Tema oscuro activado'), findsOneWidget);

        await tester.tap(find.byKey(const Key('escala_Grande')));
        await tester.pump();
        expect(appState.escalaTexto, 1.35);

        await tester.tap(find.text('Colores con más contraste'));
        await tester.pump();
        expect(appState.accessibilityHighContrast, isTrue);

        // Contacto de emergencia guardado se refleja al instante.
        appState.setEmergencyContact(name: 'Mamá', phone: '+56 9 1234 5678');
        await tester.pump();
        expect(appState.emergencyContactName, 'Mamá');
        expect(appState.emergencyPhone, '+56912345678');

        // Restaura estado por defecto.
        appState.setDarkMode(false);
        appState.setEscalaTexto(1.0);
        appState.setAccessibilityHighContrast(false);
        appState.setEmergencyContact(name: null, phone: null);
      },
    );
  });

  group('Notificación de próxima actividad', () {
    test('muestra día y hora de la siguiente tarea o evento futuro', () async {
      final estado = EstadoAplicacion();
      final ahora = DateTime(2026, 11, 27, 10, 0);

      expect(
        PhoneNotificationService.resumenProximaActividad(estado, ahora: ahora),
        isNull,
      );

      await estado.addCalendarEvent(
        'Taller Café Bienestar',
        DateTime(2026, 11, 28),
        time: const TimeOfDay(hour: 9, minute: 30),
      );
      final resManana = PhoneNotificationService.resumenProximaActividad(
        estado,
        ahora: ahora,
      );
      expect(resManana, isNotNull);
      expect(resManana!.detalle, 'Taller Café Bienestar · Mañana a las 09:30');

      estado.addTask(
        ElementoTarea(
          title: 'Tomar remedio',
          icon: Icons.medication,
          color: Colors.red,
          time: const TimeOfDay(hour: 14, minute: 0),
        ),
      );
      final resHoy = PhoneNotificationService.resumenProximaActividad(
        estado,
        ahora: ahora,
      );
      expect(resHoy, isNotNull);
      expect(resHoy!.detalle, 'Tomar remedio · Hoy a las 14:00');
    });
  });

  group('Feriados oficiales sin desfase horario', () {
    test('Timestamp UTC de medianoche mantiene el día calendario exacto', () {
      // 8 de diciembre de 2026 (Inmaculada Concepción) es martes.
      final tsUtc = Timestamp.fromDate(DateTime.utc(2026, 12, 8, 0, 0, 0));
      final fechaDesdeTs = EventoGlobalModel.parsearFechaSoloDia(tsUtc);
      expect(fechaDesdeTs, DateTime(2026, 12, 8));
      expect(fechaDesdeTs.weekday, DateTime.tuesday);

      final fechaDesdeIso = EventoGlobalModel.parsearFechaSoloDia(
        '2026-12-08T00:00:00Z',
      );
      expect(fechaDesdeIso, DateTime(2026, 12, 8));
      expect(fechaDesdeIso.weekday, DateTime.tuesday);
    });

    test('pronóstico de hoy y mañana coincide por fecha calendario real (nunca ayer)', () {
      // Escenario real de medianoche: domingo 29 nov 00:15 con documento Firestore del viernes 27.
      final ahora = DateTime(2026, 11, 29, 0, 15);
      final clima = ClimaModel(
        comuna: 'Santiago',
        fecha: '2026-11-27',
        probLluvia: 0,
        tempMax: 25,
        tempMin: 11,
        mensaje: 'Soleado',
        pronostico: const [
          PronosticoClima(
            fecha: '2026-11-27',
            probLluvia: 0,
            tempMax: 25,
            tempMin: 11,
            mensaje: 'Viernes',
            recomendacion: 'Polera',
          ),
          PronosticoClima(
            fecha: '2026-11-28',
            probLluvia: 0,
            tempMax: 26,
            tempMin: 12,
            mensaje: 'Sábado',
            recomendacion: 'Polera',
          ),
          PronosticoClima(
            fecha: '2026-11-29',
            probLluvia: 5,
            tempMax: 27,
            tempMin: 13,
            mensaje: 'Domingo',
            recomendacion: 'Polera',
          ),
          PronosticoClima(
            fecha: '2026-11-30',
            probLluvia: 10,
            tempMax: 28,
            tempMin: 14,
            mensaje: 'Lunes soleado',
            recomendacion: 'Polera y gorro',
          ),
        ],
      );

      expect(clima.pronosticoHoy(ahora: ahora)?.fecha, '2026-11-29');
      expect(clima.pronosticoManana(ahora: ahora)?.fecha, '2026-11-30');
      final futuros = clima.proximosDiasDesde(ahora: ahora);
      expect(futuros.map((d) => d.fecha).toList(), ['2026-11-30']);
    });
  });

  group('TTS humano y eficiente (sin sobrecalentamiento)', () {
    test('prioriza voces locales neurales en español sobre red o antiguas', () {
      final voces = TtsService.ordenarVocesNaturales([
        {'name': 'en-us-x-sfg-local', 'locale': 'en-US'},
        {'name': 'es-es-x-compact', 'locale': 'es-ES'},
        {
          'name': 'es-us-x-sfb-network',
          'locale': 'es-US',
          'networkConnectionRequired': true,
        },
        {'name': 'es-us-x-sfb-local', 'locale': 'es-US'},
        {'name': 'es-cl-x-esd-local', 'locale': 'es-CL'},
      ]);

      expect(voces.length, 4);
      expect(voces.first.nombre, 'es-cl-x-esd-local');
      expect(voces.first.esLocal, isTrue);
      expect(voces.first.esNeural, isTrue);
      expect(voces.first.etiqueta, contains('Chile'));
      expect(voces[1].nombre, 'es-us-x-sfb-local');
      expect(voces.last.nombre, 'es-es-x-compact');
    });

    test('inserta pausas naturales y lee unidades de forma humana', () {
      expect(
        SpeechTextNormalizer.normalizar('Providencia · ~20 min · 24°C'),
        'Providencia, cerca de 20 minutos, 24 grados.',
      );
    });
  });

  group('Actualizaciones por GitHub Releases (APK directo)', () {
    test('compara versiones SemVer y pre-releases correctamente', () {
      expect(
        ActualizacionService.esVersionMasNueva('0.9.0-beta.3', 'v0.9.0-beta.4'),
        isTrue,
      );
      expect(
        ActualizacionService.esVersionMasNueva('0.9.0-beta.3', '0.9.0-beta.10'),
        isTrue,
      );
      expect(
        ActualizacionService.esVersionMasNueva('0.9.0-beta.9', 'v0.9.0'),
        isTrue,
      );
      expect(
        ActualizacionService.esVersionMasNueva('0.9.0-beta.3', 'v0.9.0-beta.3'),
        isFalse,
      );
      expect(
        ActualizacionService.esVersionMasNueva('0.9.0', 'v0.9.0-beta.9'),
        isFalse,
      );
    });

    test('elige únicamente el asset .apk e ignora borradores o .zip', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          '''
          [
            {
              "tag_name": "v0.9.0-beta.5",
              "draft": true,
              "html_url": "https://github.com/Benjaelnuv/Mi-Autonomia/releases/tag/v0.9.0-beta.5",
              "assets": [
                {"name": "Mi-Autonomia.apk", "browser_download_url": "https://example.com/draft.apk"}
              ]
            },
            {
              "tag_name": "v0.9.0-beta.4",
              "draft": false,
              "prerelease": true,
              "html_url": "https://github.com/Benjaelnuv/Mi-Autonomia/releases/tag/v0.9.0-beta.4",
              "body": "Mejoras de voz y calendario",
              "assets": [
                {"name": "source.zip", "browser_download_url": "https://example.com/source.zip"},
                {"name": "Mi-Autonomia-v0.9.0-beta.4.apk", "browser_download_url": "https://github.com/Benjaelnuv/Mi-Autonomia/releases/download/v0.9.0-beta.4/Mi-Autonomia-v0.9.0-beta.4.apk"}
              ]
            }
          ]
          ''',
          200,
        );
      });

      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: mockClient,
        versionInstalada: '0.9.0-beta.3',
      );
      expect(info, isNotNull);
      expect(info!.version, '0.9.0-beta.4');
      expect(info.nombreArchivoApk, 'Mi-Autonomia-v0.9.0-beta.4.apk');
      expect(info.urlDescargaApk.toString(), endsWith('.apk'));

      final sinCambio = await ActualizacionService.instancia.buscarActualizacion(
        cliente: mockClient,
        versionInstalada: '0.9.0-beta.4',
      );
      expect(sinCambio, isNull);
    });

    testWidgets(
      'PantallaActualizacionGuiada muestra progreso en tiempo real, guía de permiso e instalación nativa en 320px/1.75x',
      (tester) async {
        final falso = _InstaladorFalso(puedeInstalar: false);
        addTearDown(falso.dispose);

        final info = InfoActualizacion(
          version: '0.9.0-beta.7',
          urlDescargaApk: Uri.parse(
            'https://github.com/Benjaelnuv/Mi-Autonomia/releases/download/v0.9.0-beta.7/Mi-Autonomia.apk',
          ),
          urlPaginaRelease: Uri.parse(
            'https://github.com/Benjaelnuv/Mi-Autonomia/releases/tag/v0.9.0-beta.7',
          ),
          tamanoBytes: 22 * 1024 * 1024,
        );

        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 720),
                textScaler: TextScaler.linear(1.75),
              ),
              child: PantallaActualizacionGuiada(
                info: info,
                instalador: falso,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Hay una mejora lista'), findsOneWidget);
        expect(find.text('Actualizar ahora'), findsOneWidget);

        // Inicia descarga nativa in-app
        await tester.ensureVisible(
          find.byKey(const Key('actualizacion_guiada_iniciar')),
        );
        await tester.tap(find.byKey(const Key('actualizacion_guiada_iniciar')));
        await tester.pump();

        falso.emitir(
          const ProgresoActualizacion(
            fase: FaseActualizacion.descargando,
            porcentaje: 0.45,
            descargados: 10 * 1024 * 1024,
            total: 22 * 1024 * 1024,
          ),
        );
        await tester.pump();
        expect(find.text('45%'), findsOneWidget);
        expect(
          find.byKey(const Key('actualizacion_barra_progreso')),
          findsOneWidget,
        );

        // Termina descarga sin permiso aún → muestra guía SENADIS de 3 pasos
        falso.emitir(
          const ProgresoActualizacion(
            fase: FaseActualizacion.listoParaInstalar,
            porcentaje: 1.0,
            descargados: 22 * 1024 * 1024,
            total: 22 * 1024 * 1024,
            rutaApk: '/cache/actualizaciones/mi_autonomia_update.apk',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Falta un permiso del teléfono'), findsOneWidget);

        // Usuario activa el permiso y confirma → lanza instalador nativo
        falso.puedeInstalar = true;
        await tester.ensureVisible(
          find.byKey(const Key('actualizacion_guiada_ya_active')),
        );
        await tester.tap(
          find.byKey(const Key('actualizacion_guiada_ya_active')),
        );
        await tester.pumpAndSettle();

        expect(find.text('¡Descarga lista!'), findsOneWidget);
        expect(
          falso.rutasInstaladas,
          ['/cache/actualizaciones/mi_autonomia_update.apk'],
        );
      },
    );
  });

  group('Validación de remedios (SAL-006) y Easter Egg Pixel Art', () {
    testWidgets(
      'guardar un remedio vacío muestra aviso visible dentro del formulario',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: SeccionRemedios()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Agregar remedio'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('remedio_guardar_btn')));
        await tester.tap(find.byKey(const Key('remedio_guardar_btn')));
        await tester.pump();

        expect(find.text('Escribe el nombre del remedio.'), findsOneWidget);
      },
    );

    testWidgets('Easter Egg Pixel Art renderiza animación 8-bit y responde', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: DialogoEasterEggPixelArt()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('★ MODO SECRETO 8-BIT ★'), findsOneWidget);
      await tester.tap(find.byKey(const Key('easter_egg_celebrar_btn')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('easter_egg_pixel_art_dialog')), findsOneWidget);
    });
  });

  group('Selector moderno de horario de turno laboral (SENADIS)', () {
    test('calcula duración, momento del día y rechaza salida <= entrada', () {
      expect(
        HorarioTurnoHelper.duracionLegible(
          const TimeOfDay(hour: 9, minute: 0),
          const TimeOfDay(hour: 13, minute: 30),
        ),
        '4 horas y 30 min',
      );
      expect(
        HorarioTurnoHelper.momentoDelDia(const TimeOfDay(hour: 8, minute: 30)),
        'mañana',
      );
      expect(
        HorarioTurnoHelper.momentoDelDia(const TimeOfDay(hour: 18, minute: 0)),
        'tarde',
      );
      expect(
        HorarioTurnoHelper.rangoValido(
          const TimeOfDay(hour: 18, minute: 0),
          const TimeOfDay(hour: 16, minute: 0),
        ),
        isFalse,
      );
    });

    testWidgets(
      'permite elegir preset 1-toque, ajustar ±30 min y avisa rango inválido en 320dp',
      (tester) async {
        var inicio = const TimeOfDay(hour: 9, minute: 0);
        var fin = const TimeOfDay(hour: 13, minute: 0);

        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => SelectorHorarioTurnoSenadis(
                    inicio: inicio,
                    fin: fin,
                    onCambiar: (i, f) => setState(() {
                      inicio = i;
                      fin = f;
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Duración: 4 horas'), findsOneWidget);

        // Preset 1 toque: Tarde (14:00 - 18:00)
        await tester.tap(find.byKey(const Key('turno_preset_tarde')));
        await tester.pump();
        expect(inicio, const TimeOfDay(hour: 14, minute: 0));
        expect(fin, const TimeOfDay(hour: 18, minute: 0));

        // Ajuste +30m en salida -> 18:30
        await tester.ensureVisible(find.byKey(const Key('turno_mas_Salgo')));
        await tester.tap(find.byKey(const Key('turno_mas_Salgo')));
        await tester.pump();
        expect(fin, const TimeOfDay(hour: 18, minute: 30));
        expect(find.text('Duración: 4 horas y 30 min'), findsOneWidget);
      },
    );

    testWidgets(
      'selector digital de hora (Mi día / Rutinas / Eventos) ajusta +1h, :15 y ±5m sin desborde en 320dp',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        TimeOfDay? resultado;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      resultado = await mostrarSelectorHoraDigitalSenadis(
                        context,
                        titulo: 'Hora de la tarea',
                        horaInicial: const TimeOfDay(hour: 9, minute: 0),
                      );
                    },
                    child: const Text('Abrir selector'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir selector'));
        await tester.pumpAndSettle();

        expect(find.text('09:00'), findsOneWidget);
        expect(find.text('En la mañana'), findsOneWidget);

        await tester.tap(find.byKey(const Key('digital_hora_mas')));
        await tester.pump();
        expect(find.text('10:00'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('digital_min_15')));
        await tester.tap(find.byKey(const Key('digital_min_15')));
        await tester.pump();
        expect(find.text('10:15'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('digital_min_mas_5')));
        await tester.tap(find.byKey(const Key('digital_min_mas_5')));
        await tester.pump();
        expect(find.text('10:20'), findsOneWidget);

        await tester.tap(find.byKey(const Key('digital_hora_confirmar')));
        await tester.pumpAndSettle();

        expect(resultado, const TimeOfDay(hour: 10, minute: 20));
      },
    );
  });

  group('Calendario limpio (turnos únicos) y Asistente sin conexión', () {
    test('turno cubierto es evento único de 1 día y reemplaza turno fijo solo ese día', () async {
      final estado = EstadoAplicacion();
      // Turno fijo Lun a Vie 09:00-13:00
      estado.setWorkShift(
        TurnoLaboral(
          description: 'Mi trabajo',
          weekdays: const {1, 2, 3, 4, 5},
          start: const TimeOfDay(hour: 9, minute: 0),
          end: const TimeOfDay(hour: 13, minute: 0),
        ),
      );

      final lunes = DateTime(2026, 11, 30); // lunes
      final martes = DateTime(2026, 12, 1); // martes

      // Antes: lunes tiene turno fijo, sin turnos puntuales.
      expect(estado.punctualShiftsFor(lunes), isEmpty);
      expect(estado.shiftsFor(lunes).length, 1);
      expect(estado.shiftsFor(lunes).first.origen, OrigenDato.perfil);

      // Agrega turno cubierto solo para el lunes
      await estado.addCalendarShift(
        TurnoCalendario(
          title: 'Turno cubierto',
          date: lunes,
          start: const TimeOfDay(hour: 14, minute: 0),
          end: const TimeOfDay(hour: 18, minute: 0),
          esTurnoCubierto: true,
        ),
      );

      // Lunes: solo 1 turno (el cubierto, sin duplicar el fijo).
      expect(estado.punctualShiftsFor(lunes).length, 1);
      expect(estado.shiftsFor(lunes).length, 1);
      expect(estado.shiftsFor(lunes).first.esTurnoCubierto, isTrue);

      // Martes: sigue sin turnos puntuales (no llenó otros días).
      expect(estado.punctualShiftsFor(martes), isEmpty);
      expect(estado.shiftsFor(martes).length, 1);
      expect(estado.shiftsFor(martes).first.origen, OrigenDato.perfil);
    });
  });
}

class _InstaladorFalso implements InstaladorNativoApk {
  _InstaladorFalso({required this.puedeInstalar});

  bool puedeInstalar;
  final rutasInstaladas = <String>[];
  final _ctrl = StreamController<ProgresoActualizacion>.broadcast();

  void emitir(ProgresoActualizacion p) => _ctrl.add(p);
  void dispose() => _ctrl.close();

  @override
  bool get disponibleEnPlataforma => true;

  @override
  Stream<ProgresoActualizacion> get flujoProgreso => _ctrl.stream;

  @override
  Future<bool> puedeInstalarPaquetes() async => puedeInstalar;

  @override
  Future<bool> abrirPermisoInstalar() async => true;

  @override
  Future<bool> iniciarDescarga(InfoActualizacion info) async => true;

  @override
  Future<void> cancelarDescarga() async {}

  @override
  Future<bool> instalarApk(String ruta) async {
    rutasInstaladas.add(ruta);
    return true;
  }

  @override
  Future<void> limpiarCacheApk() async {}
}
