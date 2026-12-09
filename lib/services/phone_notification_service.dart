import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/state.dart';
import '../core/theme.dart';
import '../features/mi_dia/mi_dia_logica.dart' show rutinaAplicaEn;
import '../models/clima_model.dart';
import 'sonidos_notificacion.dart';

class PhoneNotificationService {
  PhoneNotificationService._();

  static final instance = PhoneNotificationService._();
  static const pillReminderId = 1;
  static const weatherTomorrowId = 2001;
  static const weatherTodayId = 2002;
  static const cycleReminderId = 3001;
  static const waterReminderMorningId = 4001;
  static const waterReminderAfternoonId = 4002;
  static const waterReminderEveningId = 4003;
  static const waterConfirmationId = 4010;
  static const nextActivityId = 4020;

  /// Botón de la notificación de agua: registra un vaso sin abrir la app.
  static const accionBeberAgua = 'ACTION_BEBER_AGUA';
  static const etiquetaBeberAgua = '¡Sí, tomé agua! 💧';

  /// Canal propio para los avisos de agua (llevan el botón accionable).
  static const canalAgua = 'hidratacion_v3';
  static const _canalAguaConfirmacion = 'hidratacion_confirmacion_v1';
  static const canalProximaActividad = 'proxima_actividad_v1';

  /// Clave de SharedPreferences donde se guarda la fecha del aviso del ciclo
  /// ya programado (evita cancelar y reprogramar en cada cambio de estado).
  static const _claveAvisoCiclo = 'avisoCicloProgramado';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Random _random = Random.secure();
  bool _initialized = false;
  String? _ultimoResumenProximo;

  DidReceiveNotificationResponseCallback? _alTocar;
  DidReceiveBackgroundNotificationResponseCallback? _enSegundoPlano;

  /// Plugin compartido con [AlarmaRutinasService].
  FlutterLocalNotificationsPlugin get plugin => _plugin;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Debe llamarse antes del primer [initialize] (lo hace `main.dart`).
  void configurarRespuestas({
    DidReceiveNotificationResponseCallback? alTocar,
    DidReceiveBackgroundNotificationResponseCallback? enSegundoPlano,
  }) {
    _alTocar = alTocar;
    _enSegundoPlano = enSegundoPlano;
  }

  Future<void> initialize() async {
    if (!isSupported || _initialized) return;

    tz_data.initializeTimeZones();
    try {
      final timeZone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZone.identifier));
    } on Object catch (e) {
      // Zona desconocida para el paquete timezone: se usa la de Chile.
      debugPrint('Zona horaria no reconocida ($e); se usa America/Santiago');
      tz.setLocalLocation(tz.getLocation('America/Santiago'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_assistant_notification'),
      ),
      onDidReceiveNotificationResponse: _alTocar,
      onDidReceiveBackgroundNotificationResponse: _enSegundoPlano,
    );
    _initialized = true;
  }

  /// Si la app se abrió desde una notificación (por ejemplo la alarma de una
  /// rutina a pantalla completa), devuelve sus datos.
  Future<NotificationAppLaunchDetails?> detallesDeLanzamiento() async {
    if (!isSupported) return null;
    try {
      await initialize();
      return await _plugin.getNotificationAppLaunchDetails();
    } on Object catch (e) {
      debugPrint('No se pudo leer cómo se abrió la app: $e');
      return null;
    }
  }

  int newNotificationId() {
    var id = _random.nextInt(0x7fffffff);
    if (id == pillReminderId) id++;
    return id;
  }

  Future<bool> scheduleCalendarEvents(
    Iterable<EventoCalendario> events, {
    TipoSonidoNotificacion? sonido,
  }) async {
    final timedEvents = events.where(
      (event) =>
          event.time != null && _eventDateTime(event).isAfter(DateTime.now()),
    );
    final eventList = timedEvents.toList();
    if (eventList.isEmpty || !isSupported) return true;
    // Cualquier error del sistema (permiso, zona horaria, límite de alarmas)
    // se informa como "no se pudo activar" en vez de cortar el guardado.
    try {
      if (!await _ensurePermission()) return false;
      for (final event in eventList) {
        final id = event.notificationId ?? newNotificationId();
        final fecha = _eventDateTime(event);
        final horaTxt =
            '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';
        final tono = sonido ?? inferirSonidoNotificacion(event.title);
        await _schedule(
          id: id,
          title: event.title,
          body: 'Es hora de tu actividad ($horaTxt).',
          scheduledDate: fecha,
          sonido: tono,
        );
        // Aviso anticipado 15 minutos antes si falta suficiente tiempo.
        final antes = fecha.subtract(const Duration(minutes: 15));
        if (antes.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
          await _schedule(
            id: (id ^ 0x15F0) & 0x7fffffff,
            title: 'En 15 minutos: ${event.title}',
            body: 'Tu próxima actividad empieza a las $horaTxt.',
            scheduledDate: antes,
            sonido: tono,
          );
        }
        event.notificationId = id;
      }
      return true;
    } on Object catch (e) {
      debugPrint('No se pudo programar la notificación: $e');
      return false;
    }
  }

  Future<int?> scheduleTaskReminder({
    required String title,
    required DateTime fecha,
    required TimeOfDay time,
    int? id,
    TipoSonidoNotificacion? sonido,
  }) async {
    if (!isSupported) return null;
    try {
      final now = DateTime.now();
      final scheduled = DateTime(
        fecha.year,
        fecha.month,
        fecha.day,
        time.hour,
        time.minute,
      );
      if (!scheduled.isAfter(now)) return null;
      if (!await _ensurePermission()) return null;
      final notificationId = id ?? newNotificationId();
      await _schedule(
        id: notificationId,
        title: title,
        body: 'Es hora de tu tarea.',
        scheduledDate: scheduled,
        sonido: sonido ?? inferirSonidoNotificacion(title),
      );
      return notificationId;
    } on Object catch (e) {
      debugPrint('No se pudo programar el recordatorio de tarea: $e');
      return null;
    }
  }

  Future<int?> scheduleDailyReminder({
    required String title,
    required TimeOfDay time,
    int? id,
    TipoSonidoNotificacion? sonido,
  }) async {
    if (!isSupported) return null;
    try {
      return await _scheduleDaily(
        title: title,
        time: time,
        id: id,
        sonido: sonido,
      );
    } on Object catch (e) {
      debugPrint('No se pudo programar el recordatorio diario: $e');
      return null;
    }
  }

  Future<bool> scheduleWeatherNotifications(ClimaModel clima) async {
    if (!isSupported || clima.pronostico.isEmpty) return true;

    try {
      if (!await _ensurePermission()) return false;

      final now = tz.TZDateTime.now(tz.local);
      final tomorrow = clima.pronostico.length > 1
          ? clima.pronostico[1]
          : clima.pronostico.first;
      final today = clima.pronostico.first;

      await _plugin.cancel(id: weatherTomorrowId);
      await _plugin.cancel(id: weatherTodayId);

      await _schedule(
        id: weatherTomorrowId,
        title: 'Gatito Asistente',
        body:
            'Mañana en ${clima.comuna}: ${tomorrow.mensaje} '
            'Te recomiendo: ${tomorrow.recomendacion}',
        scheduledDate: _nextOccurrence(now, 19),
      );
      await _schedule(
        id: weatherTodayId,
        title: 'Gatito Asistente',
        body:
            'Hoy en ${clima.comuna}: ${today.mensaje} '
            'Te recomiendo: ${today.recomendacion}',
        scheduledDate: _nextOccurrence(now, 8),
      );
      return true;
    } on Object catch (e) {
      debugPrint('No se pudieron programar avisos del clima: $e');
      return false;
    }
  }

  /// Fecha y hora del aviso previo del ciclo: 2 días antes de la fecha
  /// estimada, a las 08:30. `null` si no hay datos o si ya pasó.
  static DateTime? fechaAvisoCiclo(CicloMenstrual cycle, DateTime ahora) {
    final next = cycle.proximoInicioMostrado(hoy: ahora);
    if (next == null) return null;
    final aviso = DateTime(next.year, next.month, next.day - 2, 8, 30);
    return aviso.isAfter(ahora) ? aviso : null;
  }

  Future<bool> scheduleCycleReminder(CicloMenstrual cycle) async {
    if (!isSupported) return true;

    try {
      await initialize();
      final aviso = fechaAvisoCiclo(cycle, DateTime.now());
      final prefs = await SharedPreferences.getInstance();
      final clave = aviso?.toIso8601String() ?? '';
      // El estado de la app avisa muchos cambios por minuto: solo se toca la
      // notificación si la fecha calculada cambió de verdad.
      if (prefs.getString(_claveAvisoCiclo) == clave) return true;

      await _plugin.cancel(id: cycleReminderId);
      if (aviso == null) {
        await prefs.setString(_claveAvisoCiclo, clave);
        return true;
      }
      if (!await _ensurePermission()) return false;

      await _schedule(
        id: cycleReminderId,
        title: 'Gatito Asistente',
        body: 'Recuerda guardar toallitas en tu mochila 🎒',
        scheduledDate: tz.TZDateTime(
          tz.local,
          aviso.year,
          aviso.month,
          aviso.day,
          aviso.hour,
          aviso.minute,
        ),
      );
      await prefs.setString(_claveAvisoCiclo, clave);
      return true;
    } on Object catch (e) {
      debugPrint('No se pudo programar el aviso del ciclo menstrual: $e');
      return false;
    }
  }

  Future<bool> scheduleWaterReminders() async {
    if (!isSupported) return true;

    try {
      await initialize();
      if (!await _ensurePermission()) return false;

      final now = tz.TZDateTime.now(tz.local);

      await _plugin.cancel(id: waterReminderMorningId);
      await _plugin.cancel(id: waterReminderAfternoonId);
      await _plugin.cancel(id: waterReminderEveningId);

      // Mañana (10:30 AM)
      await _scheduleAgua(
        id: waterReminderMorningId,
        title: '¡Hora de tomar agua! 💧',
        body:
            'Tomar agua te da energía. ¿Te tomas un vaso ahora?',
        scheduledDate: _nextOccurrence(now, 10, 30),
      );

      // Tarde (15:30 PM)
      await _scheduleAgua(
        id: waterReminderAfternoonId,
        title: '¡Un vasito de agua fresca! 🥤💧',
        body:
            'Recuerda tu meta de vasos de agua de hoy.',
        scheduledDate: _nextOccurrence(now, 15, 30),
      );

      // Atardecer (19:00 PM)
      await _scheduleAgua(
        id: waterReminderEveningId,
        title: 'Gatito Asistente: ¡A hidratarse! 🐱💧',
        body:
            '¿Ya tomaste tu dosis recomendada de agua hoy? ¡Queda el último '
            'esfuerzo!',
        scheduledDate: _nextOccurrence(now, 19, 0),
      );

      return true;
    } on Object catch (e) {
      debugPrint('No se pudieron programar los avisos de agua: $e');
      return false;
    }
  }

  /// Aviso breve que confirma el vaso registrado desde la notificación.
  /// Calcula la próxima actividad con hora (tarea pendiente, evento o rutina)
  /// para mostrarla en la notificación silenciosa de "Próxima actividad".
  static ({String titulo, String detalle})? resumenProximaActividad(
    EstadoAplicacion state, {
    DateTime? ahora,
  }) {
    final now = ahora ?? DateTime.now();
    final hoy = DateTime(now.year, now.month, now.day);
    final candidatos = <({DateTime cuando, String titulo})>[];

    // 1. Tareas pendientes de hoy con hora.
    for (final t in state.tareasDeHoy(ahora: now)) {
      if (t.done || t.time == null) continue;
      final dt = DateTime(
        hoy.year,
        hoy.month,
        hoy.day,
        t.time!.hour,
        t.time!.minute,
      );
      if (dt.isAfter(now)) {
        candidatos.add((cuando: dt, titulo: t.title));
      }
    }

    // 2. Eventos del calendario (hoy o próximos 14 días).
    final limiteEventos = hoy.add(const Duration(days: 15));
    for (final e in state.calendarEvents) {
      if (e.time == null || e.origen == OrigenDato.rutina) continue;
      final dt = DateTime(
        e.date.year,
        e.date.month,
        e.date.day,
        e.time!.hour,
        e.time!.minute,
      );
      if (dt.isAfter(now) && dt.isBefore(limiteEventos)) {
        candidatos.add((cuando: dt, titulo: e.title));
      }
    }

    // 3. Rutinas con hora en los próximos 7 días.
    for (var offset = 0; offset < 7; offset++) {
      final dia = DateTime(hoy.year, hoy.month, hoy.day + offset);
      for (final r in state.routines) {
        if (r.time == null || !rutinaAplicaEn(r, dia)) continue;
        if (offset == 0 && r.diaPasos == dayKey(dia) && r.exitosa) continue;
        final dt = DateTime(
          dia.year,
          dia.month,
          dia.day,
          r.time!.hour,
          r.time!.minute,
        );
        if (dt.isAfter(now)) {
          candidatos.add((cuando: dt, titulo: r.title));
        }
      }
    }

    if (candidatos.isEmpty) return null;
    candidatos.sort((a, b) => a.cuando.compareTo(b.cuando));
    final proximo = candidatos.first;

    final diaProximo = DateTime(
      proximo.cuando.year,
      proximo.cuando.month,
      proximo.cuando.day,
    );
    final diffDias = diaProximo.difference(hoy).inDays;
    final horaTxt =
        '${proximo.cuando.hour.toString().padLeft(2, '0')}:'
        '${proximo.cuando.minute.toString().padLeft(2, '0')}';

    final etiquetaDia = switch (diffDias) {
      0 => 'Hoy',
      1 => 'Mañana',
      _ =>
        '${weekdayNames[diaProximo.weekday - 1][0].toUpperCase()}'
            '${weekdayNames[diaProximo.weekday - 1].substring(1)} '
            '${diaProximo.day}',
    };

    return (
      titulo: 'Próxima actividad',
      detalle: '${proximo.titulo} · $etiquetaDia a las $horaTxt',
    );
  }

  /// Muestra (sin sonido ni spam) una notificación con el día y la hora de la
  /// siguiente tarea/actividad programada. Solo actualiza si cambió el texto.
  Future<void> actualizarNotificacionProximaActividad(
    EstadoAplicacion state,
  ) async {
    if (!isSupported) return;
    final resumen = resumenProximaActividad(state);
    final clave = resumen?.detalle ?? '';
    if (_ultimoResumenProximo == clave) return;
    _ultimoResumenProximo = clave;

    try {
      await initialize();
      if (resumen == null) {
        await _plugin.cancel(id: nextActivityId);
        return;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (await android?.areNotificationsEnabled() != true) return;
      await _plugin.show(
        id: nextActivityId,
        title: resumen.titulo,
        body: resumen.detalle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            canalProximaActividad,
            'Próxima actividad',
            channelDescription:
                'Muestra en silencio el día y la hora de tu siguiente tarea o evento.',
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
            onlyAlertOnce: true,
          ),
        ),
      );
    } on Object catch (e) {
      debugPrint('No se pudo actualizar notificación de próxima actividad: $e');
    }
  }

  Future<void> mostrarConfirmacionAgua(int vasosHoy) async {
    if (!isSupported) return;
    try {
      await initialize();
      final litros = (vasosHoy * 0.25).toStringAsFixed(2);
      final meta = appState.metaVasos > 0 && vasosHoy >= appState.metaVasos;
      await _plugin.show(
        id: waterConfirmationId,
        title: meta ? '¡Meta lograda! 🌟' : '¡Anotado! 💧',
        body: meta
            ? 'Llevas $vasosHoy vasos ($litros L). ¡Cumpliste tu meta!'
            : 'Llevas $vasosHoy ${vasosHoy == 1 ? 'vaso' : 'vasos'} '
                  '($litros L) hoy. ¡Bien ahí!',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _canalAguaConfirmacion,
            'Confirmación de hidratación',
            channelDescription: 'Confirmaciones breves al registrar agua.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            playSound: false,
            enableVibration: false,
            timeoutAfter: 6000,
          ),
        ),
      );
    } on Object catch (e) {
      debugPrint('No se pudo mostrar la confirmación de agua: $e');
    }
  }

  // ----------------------------------------------------------------------
  // Registro de agua en segundo plano (sin abrir la app).
  // Es Dart puro sobre SharedPreferences para poder probarlo con tests.
  // ----------------------------------------------------------------------

  /// Agrega un "Vaso de agua" a la lista `meals` guardada en el teléfono y
  /// devuelve cuántos vasos lleva la persona hoy.
  static Future<int> registrarVasoEnPreferencias(
    SharedPreferences prefs, {
    DateTime? ahora,
  }) async {
    final momento = ahora ?? DateTime.now();
    final lista = _leerComidas(prefs.getString('meals'));
    lista.add({
      'name': 'Vaso de agua',
      'slot': slotComidaPorHora(momento),
      'sweet': false,
      'date': momento.toIso8601String(),
    });
    await prefs.setString('meals', jsonEncode(lista));
    return contarVasosDeHoy(prefs.getString('meals'), momento);
  }

  /// Cuenta los vasos de agua del día de [ahora] en el JSON de comidas.
  static int contarVasosDeHoy(String? rawMeals, DateTime ahora) {
    var vasos = 0;
    for (final comida in _leerComidas(rawMeals)) {
      final nombre = comida['name'];
      final rawFecha = comida['date'];
      final fecha = rawFecha is String ? DateTime.tryParse(rawFecha) : null;
      if (nombre is! String || fecha == null) continue;
      if (!nombre.toLowerCase().contains('agua')) continue;
      if (fecha.year == ahora.year &&
          fecha.month == ahora.month &&
          fecha.day == ahora.day) {
        vasos++;
      }
    }
    return vasos;
  }

  static List<Map<String, dynamic>> _leerComidas(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    } on FormatException {
      return [];
    }
  }

  // ----------------------------------------------------------------------

  Future<int?> _scheduleDaily({
    required String title,
    required TimeOfDay time,
    int? id,
    TipoSonidoNotificacion? sonido,
  }) async {
    if (!await _ensurePermission()) return null;

    final notificationId = id ?? newNotificationId();
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!scheduledDate.isAfter(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    await _schedule(
      id: notificationId,
      title: title,
      scheduledDate: scheduledDate,
      matchDateTimeComponents: DateTimeComponents.time,
      sonido: sonido ?? inferirSonidoNotificacion(title),
    );
    return notificationId;
  }

  Future<void> cancel(int? id) async {
    if (id == null || !isSupported) return;
    try {
      await initialize();
      await _plugin.cancel(id: id);
    } on Object catch (e) {
      debugPrint('No se pudo cancelar la notificación $id: $e');
    }
  }

  /// Borra todos los recordatorios programados (al reiniciar la app).
  Future<void> cancelAll() async {
    if (!isSupported) return;
    try {
      await initialize();
      await _plugin.cancelAll();
    } on Object catch (e) {
      debugPrint('No se pudieron cancelar las notificaciones: $e');
    }
  }

  Future<void> cancelCalendarEvents(Iterable<EventoCalendario> events) async {
    for (final event in events) {
      await cancel(event.notificationId);
      event.notificationId = null;
    }
  }

  /// Pide (una vez) el permiso de notificaciones de Android 13+.
  Future<bool> ensurePermission() async {
    if (!isSupported) return false;
    try {
      return await _ensurePermission();
    } on Object {
      return false;
    }
  }

  Future<bool> _ensurePermission() async {
    await initialize();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return false;

    final enabled = await android.areNotificationsEnabled();
    if (enabled == true) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  Future<void> _schedule({
    required int id,
    required String title,
    String? body,
    required DateTime scheduledDate,
    DateTimeComponents? matchDateTimeComponents,
    TipoSonidoNotificacion sonido = TipoSonidoNotificacion.tarea,
  }) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body ?? 'Es hora de tu recordatorio.',
      scheduledDate: scheduledDate is tz.TZDateTime
          ? scheduledDate
          : tz.TZDateTime.from(scheduledDate, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          sonido.channelId,
          sonido.channelName,
          channelDescription: sonido.channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound(sonido.recursoRaw),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }

  /// Recordatorio diario de agua con el botón "¡Sí, tomé agua! 💧".
  Future<void> _scheduleAgua({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
  }) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          canalAgua,
          'Hidratación',
          channelDescription: 'Recordatorios para tomar agua.',
          importance: Importance.high,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound('sonido_comida_agua'),
          actions: [
            AndroidNotificationAction(
              accionBeberAgua,
              etiquetaBeberAgua,
              // Sin abrir la app: lo atiende notificationTapBackground().
              showsUserInterface: false,
              cancelNotification: true,
            ),
          ],
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: jsonEncode({'tipo': 'agua'}),
    );
  }

  tz.TZDateTime _nextOccurrence(tz.TZDateTime now, int hour, [int minute = 0]) {
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  DateTime _eventDateTime(EventoCalendario event) => DateTime(
    event.date.year,
    event.date.month,
    event.date.day,
    event.time!.hour,
    event.time!.minute,
  );
}
