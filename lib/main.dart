import 'dart:async';
import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/firebase_options.dart';
import 'models/clima_model.dart';
import 'features/pictogramas/pantalla_auxilio_sos.dart';
import 'features/pictogramas/pantalla_pictogramas.dart';
import 'screens/alarma_emergente_screen.dart';
import 'screens/home.dart';
import 'screens/intro.dart';
import 'screens/lock.dart';
import 'screens/register.dart';
import 'services/actualizacion_service.dart';
import 'services/agenda_widget_service.dart';
import 'services/alarma_rutinas_service.dart';
import 'services/display_refresh_service.dart';
import 'services/storage_service.dart';
import 'services/firestore_service.dart';
import 'services/phone_notification_service.dart';
import 'services/voz/tts_service.dart';
import 'shared/base/offline_status_banner.dart';
import 'shared/widgets/celebracion_logro.dart';
import 'core/state.dart';
import 'core/theme.dart';

/// Navegador raíz: permite abrir la alarma o el SOS encima de cualquier
/// pantalla (incluida la de bloqueo) cuando llega una notificación o se
/// toca el widget del escritorio.
final appNavigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> widgetBackgroundCallback(Uri? uri) async {
  if (uri?.host == 'toggle') {
    final index = int.tryParse(uri?.queryParameters['index'] ?? '');
    if (index == null) return;

    try {
      final rawTitles =
          await HomeWidget.getWidgetData<String>('widget_pending_titles') ??
          '[]';
      final rawDisplays =
          await HomeWidget.getWidgetData<String>('widget_pending_displays') ??
          '[]';
      final rawCompleted =
          await HomeWidget.getWidgetData<String>('widget_completed_titles') ??
          '[]';

      final List<dynamic> titles = jsonDecode(rawTitles);
      final List<dynamic> displays = jsonDecode(rawDisplays);
      final List<dynamic> completed = jsonDecode(rawCompleted);

      if (index >= 0 && index < titles.length) {
        completed.add(titles[index]);
        titles.removeAt(index);
        if (index < displays.length) displays.removeAt(index);

        await HomeWidget.saveWidgetData<String>(
          'widget_completed_titles',
          jsonEncode(completed),
        );
        await HomeWidget.saveWidgetData<String>(
          'widget_pending_titles',
          jsonEncode(titles),
        );
        await HomeWidget.saveWidgetData<String>(
          'widget_pending_displays',
          jsonEncode(displays),
        );
        await HomeWidget.saveWidgetData<int>(
          'widget_pending_count',
          titles.length,
        );

        await HomeWidget.saveWidgetData<String>(
          'widget_task_0',
          displays.isNotEmpty ? displays[0] : '',
        );
        await HomeWidget.saveWidgetData<String>(
          'widget_task_1',
          displays.length > 1 ? displays[1] : '',
        );
        await HomeWidget.saveWidgetData<String>(
          'widget_task_2',
          displays.length > 2 ? displays[2] : '',
        );

        await HomeWidget.updateWidget(androidName: 'AgendaWidgetProvider');
      }
    } catch (e) {
      debugPrint('Error en callback de widget: $e');
    }
  }
}

/// Botones de notificación tocados con la app cerrada o en segundo plano.
/// Corre en un isolate aparte: no hay `appState` ni pantallas, solo disco.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  try {
    if (response.actionId == PhoneNotificationService.accionBeberAgua) {
      // "¡Sí, tomé agua! 💧": suma el vaso sin obligar a abrir la app.
      final prefs = await SharedPreferences.getInstance();
      final vasos = await PhoneNotificationService.registrarVasoEnPreferencias(
        prefs,
      );
      await PhoneNotificationService.instance.mostrarConfirmacionAgua(vasos);
    } else if (response.actionId == AlarmaRutinasService.accionPosponer) {
      final datos = DatosAlarma.desdePayload(
        response.payload,
        notificationId: response.id,
      );
      if (datos != null) await AlarmaRutinasService.instance.posponer(datos);
    }
  } catch (e) {
    debugPrint('Acción de notificación en segundo plano: $e');
  }
}

/// Toques en notificaciones con la app abierta (o que la abren).
void _alResponderNotificacion(NotificationResponse response) {
  if (response.actionId == PhoneNotificationService.accionBeberAgua) {
    final meta = appState.registrarVasoDeAgua();
    final overlay = appNavigatorKey.currentState?.overlay;
    if (meta && overlay != null) {
      CelebracionLogro.mostrarEn(overlay, mensaje: '¡Meta de agua lograda!');
    }
    return;
  }
  final datos = DatosAlarma.desdePayload(
    response.payload,
    notificationId: response.id,
  );
  if (datos == null) return;
  if (response.actionId == AlarmaRutinasService.accionPosponer) {
    unawaited(AlarmaRutinasService.instance.posponer(datos));
    return;
  }
  _abrirAlarma(datos, comenzarDirecto: response.actionId != null);
}

void _abrirAlarma(DatosAlarma datos, {bool comenzarDirecto = false}) {
  final navegador = appNavigatorKey.currentState;
  if (navegador == null) return;
  if (comenzarDirecto) {
    unawaited(AlarmaRutinasService.instance.detener(datos.notificationId));
    navegador.push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaPasosRutina(
          rutinaId: datos.rutinaId,
          tituloRespaldo: datos.titulo,
        ),
      ),
    );
    return;
  }
  navegador.push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => AlarmaEmergenteScreen(datos: datos),
    ),
  );
}

/// Widgets del escritorio y accesos directos.
/// - `itsmylife://sos`: abre auxilio SOS sin pedir PIN (emergencia).
/// - `itsmylife://pictogramas[?id=...]`: abre Mis pictogramas sin PIN para
///   comunicación rápida verbal y no verbal.
void _manejarUriWidget(Uri? uri) {
  if (uri == null) return;
  final navegador = appNavigatorKey.currentState;
  if (navegador == null) return;
  if (uri.host == 'sos') {
    navegador.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const PantallaAuxilioSos(),
      ),
    );
    return;
  }
  if (uri.host == 'pictogramas') {
    final pictoId = uri.queryParameters['id'];
    navegador.push(
      MaterialPageRoute<void>(
        builder: (_) => PantallaPictogramas(
          pictogramaInicialId:
              (pictoId == null || pictoId.isEmpty) ? null : pictoId,
        ),
      ),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Suaviza el muestreo táctil en pantallas de 60 Hz y 120 Hz.
  GestureBinding.instance.resamplingEnabled = true;

  // Antes de cualquier initialize() del plugin de notificaciones.
  PhoneNotificationService.instance.configurarRespuestas(
    alTocar: _alResponderNotificacion,
    enSegundoPlano: notificationTapBackground,
  );

  try {
    HomeWidget.registerInteractivityCallback(widgetBackgroundCallback);
  } catch (e) {
    debugPrint('HomeWidget registration: $e');
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    await FirestoreService().signInAnonymously();
  } on FirebaseAuthException catch (error) {
    debugPrint(
      'No se pudo iniciar la autenticación anónima '
      '(${error.code}): ${error.message}',
    );
  }

  await appState.configure(await StorageService.create());

  // ¿La app se abrió desde la alarma de una rutina o desde el widget SOS?
  DatosAlarma? alarmaInicial;
  var comenzarDirecto = false;
  final lanzamiento = await PhoneNotificationService.instance
      .detallesDeLanzamiento();
  final respuesta = lanzamiento?.notificationResponse;
  if (lanzamiento?.didNotificationLaunchApp == true && respuesta != null) {
    alarmaInicial = DatosAlarma.desdePayload(
      respuesta.payload,
      notificationId: respuesta.id,
    );
    comenzarDirecto = respuesta.actionId == AlarmaRutinasService.accionComenzar;
  }
  Uri? uriWidget;
  try {
    uriWidget = await HomeWidget.initiallyLaunchedFromHomeWidget();
  } catch (e) {
    debugPrint('HomeWidget launch: $e');
  }

  StreamSubscription<ClimaModel?>? climaNotifSub;
  String? comunaNotifActual;
  void suscribirClimaNotificaciones() {
    final comuna = appState.comuna;
    if (comuna == comunaNotifActual) return;
    comunaNotifActual = comuna;
    climaNotifSub?.cancel();
    climaNotifSub = FirestoreService().streamClima(comuna).listen((clima) {
      if (clima != null) {
        PhoneNotificationService.instance.scheduleWeatherNotifications(clima);
      }
    });
  }

  String? ultimaFirmaCiclo;
  String? ultimaFirmaAgenda;
  Timer? debounceNotifAgenda;

  String firmaCiclo() {
    final c = appState.cycle;
    final fechas = c.inicios.map((d) => d.millisecondsSinceEpoch).join(',');
    return '$fechas|${c.duracionRegla}';
  }

  String firmaAgenda() {
    final t = appState.tasks
        .map(
          (e) =>
              '${e.title}:${e.done}:${e.time?.hour}:${e.time?.minute}:'
              '${e.fecha?.millisecondsSinceEpoch}',
        )
        .join(';');
    final r = appState.routines
        .map(
          (e) =>
              '${e.id}:${e.title}:${e.time?.hour}:${e.time?.minute}:${e.specialDate?.millisecondsSinceEpoch}',
        )
        .join(';');
    final ev = appState.calendarEvents
        .map(
          (e) =>
              '${e.title}:${e.date.millisecondsSinceEpoch}:${e.time?.hour}:${e.time?.minute}',
        )
        .join(';');
    return '$t|$r|$ev';
  }

  ultimaFirmaCiclo = firmaCiclo();
  ultimaFirmaAgenda = firmaAgenda();

  appState.addListener(() {
    final cicloActual = firmaCiclo();
    if (cicloActual != ultimaFirmaCiclo) {
      ultimaFirmaCiclo = cicloActual;
      PhoneNotificationService.instance.scheduleCycleReminder(appState.cycle);
    }
    suscribirClimaNotificaciones();
    final agendaActual = firmaAgenda();
    if (agendaActual != ultimaFirmaAgenda) {
      ultimaFirmaAgenda = agendaActual;
      debounceNotifAgenda?.cancel();
      debounceNotifAgenda = Timer(const Duration(milliseconds: 400), () {
        unawaited(
          PhoneNotificationService.instance
              .actualizarNotificacionProximaActividad(appState),
        );
      });
    }
    unawaited(
      DisplayRefreshService.instance.configurarFrecuencia(
        preferirAltaFrecuencia: !appState.accessibilityReduceMotion,
      ),
    );
  });
  unawaited(
    PhoneNotificationService.instance.actualizarNotificacionProximaActividad(
      appState,
    ),
  );
  unawaited(
    DisplayRefreshService.instance.configurarFrecuencia(
      preferirAltaFrecuencia: !appState.accessibilityReduceMotion,
    ),
  );
  PhoneNotificationService.instance.scheduleCycleReminder(appState.cycle);
  PhoneNotificationService.instance.scheduleWaterReminders();
  suscribirClimaNotificaciones();

  // Despertador de rutinas: se reprograma cada vez que cambian las rutinas.
  appState.alCambiarRutinas = AlarmaRutinasService.instance.reprogramarTodas;
  unawaited(AlarmaRutinasService.instance.reprogramarTodas(appState.routines));

  // Sincronización inicial del widget de Android
  await AgendaWidgetService.instance.sincronizarDesdeWidget(appState);
  await AgendaWidgetService.instance.actualizarWidget(appState);

  // Verifica al abrir la app si hay una nueva versión APK disponible.
  unawaited(ActualizacionService.instancia.revisarAlAbrir());

  runApp(
    AplicacionItsMyLife(
      alarmaInicial: alarmaInicial,
      comenzarRutinaDirecto: comenzarDirecto,
      sosInicial: uriWidget?.host == 'sos',
      uriInicialWidget: uriWidget,
    ),
  );
}

class AplicacionItsMyLife extends StatefulWidget {
  const AplicacionItsMyLife({
    super.key,
    this.alarmaInicial,
    this.comenzarRutinaDirecto = false,
    this.sosInicial = false,
    this.uriInicialWidget,
  });

  final DatosAlarma? alarmaInicial;
  final bool comenzarRutinaDirecto;
  final bool sosInicial;
  final Uri? uriInicialWidget;

  @override
  State<AplicacionItsMyLife> createState() => _EstadoAplicacionItsMyLife();
}

class _EstadoAplicacionItsMyLife extends State<AplicacionItsMyLife>
    with WidgetsBindingObserver {
  bool _unlocked = false;
  late bool _showIntro =
      widget.alarmaInicial == null &&
      !widget.sosInicial &&
      widget.uriInicialWidget?.host != 'pictogramas';
  StreamSubscription<Uri?>? _clicsWidget;

  // Instantánea de las únicas 6 propiedades que afectan al MaterialApp raíz:
  // evita reconstruir todo el árbol de la app al cambiar tareas, agua o gastos.
  late bool _darkMode = appState.darkMode;
  late bool _highContrast = appState.accessibilityHighContrast;
  late bool _reduceMotion = appState.accessibilityReduceMotion;
  late double _escalaTexto = appState.escalaTexto;
  late bool _registered = appState.registered;
  late bool _pinEnabled = appState.pinEnabled;

  void _alCambiarEstadoRaiz() {
    if (!mounted) return;
    final cambio = _darkMode != appState.darkMode ||
        _highContrast != appState.accessibilityHighContrast ||
        _reduceMotion != appState.accessibilityReduceMotion ||
        _escalaTexto != appState.escalaTexto ||
        _registered != appState.registered ||
        _pinEnabled != appState.pinEnabled;
    if (!cambio) return;
    setState(() {
      _darkMode = appState.darkMode;
      _highContrast = appState.accessibilityHighContrast;
      _reduceMotion = appState.accessibilityReduceMotion;
      _escalaTexto = appState.escalaTexto;
      _registered = appState.registered;
      _pinEnabled = appState.pinEnabled;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appState.addListener(_alCambiarEstadoRaiz);
    try {
      _clicsWidget = HomeWidget.widgetClicked.listen(_manejarUriWidget);
    } catch (e) {
      debugPrint('HomeWidget clicks: $e');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final alarma = widget.alarmaInicial;
      if (alarma != null) {
        _abrirAlarma(alarma, comenzarDirecto: widget.comenzarRutinaDirecto);
      } else if (widget.uriInicialWidget != null) {
        _manejarUriWidget(widget.uriInicialWidget);
      } else if (widget.sosInicial) {
        _manejarUriWidget(Uri(scheme: 'itsmylife', host: 'sos'));
      }
    });
  }

  @override
  void dispose() {
    appState.removeListener(_alCambiarEstadoRaiz);
    _clicsWidget?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Libera el sintetizador de voz y pausa pings DNS en segundo plano
      // para evitar consumo innecesario de batería, módem y temperatura.
      unawaited(TtsService.instancia.detener());
      EstadoConexion.instancia.pausar();
    } else if (state == AppLifecycleState.resumed) {
      EstadoConexion.instancia.reanudar();
      AgendaWidgetService.instance.sincronizarDesdeWidget(appState);
      // Un vaso pudo anotarse desde la notificación con la app en segundo
      // plano: se relee el disco para no pisarlo.
      appState.recargarComidasDesdeDisco();
      // Si la app se abrió sin conexión, reintenta una única vez al volver.
      if (ActualizacionService.instancia.necesitaReintentoRevision) {
        unawaited(ActualizacionService.instancia.revisarAlAbrir());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "It's my life",
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'CL'),
      supportedLocales: const [
        Locale('es', 'CL'),
        Locale('es'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      navigatorKey: appNavigatorKey,
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(highContrast: _highContrast),
      darkTheme: buildTheme(
        dark: true,
        highContrast: _highContrast,
      ),
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: _reduceMotion,
          // Letra del sistema × nivel elegido en Ajustes, máximo 2,0x.
          textScaler: TextScaler.linear(
            (MediaQuery.textScalerOf(context).scale(1) * _escalaTexto)
                .clamp(1.0, 2.0)
                .toDouble(),
          ),
        ),
        child: child!,
      ),
      home: _showIntro
          ? PantallaPresentacion(
              onFinished: () => setState(() => _showIntro = false),
            )
          : !_registered
          ? PantallaRegistro(onDone: () => setState(() => _unlocked = true))
          : !_pinEnabled
          ? PantallaInicio(onLock: () {})
          : _unlocked
          ? PantallaInicio(onLock: () => setState(() => _unlocked = false))
          : PantallaBloqueo(
              onUnlock: () => setState(() => _unlocked = true),
              onReset: () => setState(() => _unlocked = false),
            ),
    );
  }
}
