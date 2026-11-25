import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/state.dart';
import 'phone_notification_service.dart';

/// Cómo se repite una alarma ya calculada.
enum RepeticionAlarma { unaVez, diaria, semanal }

/// Una alarma calculada para una rutina (Dart puro, sin plugins: se prueba
/// en `test/alarma_rutinas_test.dart`).
@immutable
class AlarmaPlanificada {
  const AlarmaPlanificada({
    required this.id,
    required this.fecha,
    required this.repeticion,
    required this.rutinaId,
    required this.titulo,
  });

  final int id;
  final DateTime fecha;
  final RepeticionAlarma repeticion;
  final String rutinaId;
  final String titulo;

  String get payload => crearPayload(
    rutinaId: rutinaId,
    titulo: titulo,
    hora: fecha.hour,
    minuto: fecha.minute,
  );

  /// Datos que viajan dentro de la notificación hasta la pantalla de alarma.
  static String crearPayload({
    required String rutinaId,
    required String titulo,
    required int hora,
    required int minuto,
  }) => jsonEncode({
    'tipo': AlarmaRutinasService.tipoPayload,
    'rutinaId': rutinaId,
    'titulo': titulo,
    'h': hora,
    'm': minuto,
  });
}

/// Datos leídos desde el payload de una alarma.
@immutable
class DatosAlarma {
  const DatosAlarma({
    required this.rutinaId,
    required this.titulo,
    required this.hora,
    required this.minuto,
    this.notificationId,
  });

  final String rutinaId;
  final String titulo;
  final int hora;
  final int minuto;
  final int? notificationId;

  static DatosAlarma? desdePayload(String? payload, {int? notificationId}) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final json = jsonDecode(payload);
      if (json is! Map || json['tipo'] != AlarmaRutinasService.tipoPayload) {
        return null;
      }
      return DatosAlarma(
        rutinaId: json['rutinaId'] as String? ?? '',
        titulo: json['titulo'] as String? ?? 'Mi rutina',
        hora: (json['h'] as num?)?.toInt() ?? 0,
        minuto: (json['m'] as num?)?.toInt() ?? 0,
        notificationId: notificationId,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Despertador de rutinas: a la hora de cada rutina enciende la pantalla con
/// [AlarmaEmergenteScreen] (notificación `fullScreenIntent`).
class AlarmaRutinasService {
  AlarmaRutinasService._();

  static final AlarmaRutinasService instance = AlarmaRutinasService._();

  static const tipoPayload = 'alarma_rutina';
  static const canalAlarma = 'alarma_rutinas_v1';
  static const accionComenzar = 'ACTION_COMENZAR_RUTINA';
  static const accionPosponer = 'ACTION_POSPONER_RUTINA';
  static const minutosPosponer = 10;

  /// Ids reservados para alarmas de rutina: 50.000.000 a 59.999.999.
  static const _baseIds = 50000000;
  static const _clavIdsProgramados = 'alarmasRutinaIds';

  /// Ranuras por rutina: 0 = diaria/especial, 1-7 = día de la semana,
  /// 8 = "Recordar en 10 minutos".
  static const ranuraPosponer = 8;

  // ---------------------------------------------------------- Cálculo puro

  /// Id de notificación estable para una rutina y una ranura. Usa FNV-1a
  /// porque `String.hashCode` cambia entre ejecuciones de Dart.
  static int idParaRutina(String rutinaId, int ranura) {
    var hash = 0x811c9dc5;
    for (final unidad in utf8.encode(rutinaId)) {
      hash ^= unidad;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return _baseIds + (hash % 999999) * 10 + ranura;
  }

  /// Próxima vez (estrictamente después de [ahora]) que llega [hora]:[minuto].
  /// Si se indica [diaSemana] (1 = lunes … 7 = domingo) busca ese día.
  static DateTime proximaOcurrencia({
    required DateTime ahora,
    required int hora,
    required int minuto,
    int? diaSemana,
  }) {
    for (var i = 0; i <= 7; i++) {
      // Se suman días de calendario (no horas) por el cambio de horario.
      final candidato = DateTime(
        ahora.year,
        ahora.month,
        ahora.day + i,
        hora,
        minuto,
      );
      if (!candidato.isAfter(ahora)) continue;
      if (diaSemana != null && candidato.weekday != diaSemana) continue;
      return candidato;
    }
    // Inalcanzable: en 8 días siempre aparece el día buscado.
    return DateTime(ahora.year, ahora.month, ahora.day + 7, hora, minuto);
  }

  /// Hora a la que suena la alarma pospuesta.
  static DateTime horaPostergada(
    DateTime ahora, {
    int minutos = minutosPosponer,
  }) {
    final base = DateTime(
      ahora.year,
      ahora.month,
      ahora.day,
      ahora.hour,
      ahora.minute,
    );
    return base.add(Duration(minutes: minutos));
  }

  /// Alarmas que corresponden a [rutina]. Lista vacía si no tiene hora
  /// (horario flexible) o si su día especial ya pasó.
  static List<AlarmaPlanificada> planificar(Rutina rutina, DateTime ahora) {
    final hora = rutina.time;
    if (hora == null) return const [];

    AlarmaPlanificada crear(int ranura, DateTime fecha, RepeticionAlarma r) =>
        AlarmaPlanificada(
          id: idParaRutina(rutina.id, ranura),
          fecha: fecha,
          repeticion: r,
          rutinaId: rutina.id,
          titulo: rutina.title,
        );

    switch (rutina.type) {
      case TipoRutina.diaria:
        return [
          crear(
            0,
            proximaOcurrencia(
              ahora: ahora,
              hora: hora.hour,
              minuto: hora.minute,
            ),
            RepeticionAlarma.diaria,
          ),
        ];
      case TipoRutina.semanal:
        final dias = rutina.weekdays.where((d) => d >= 1 && d <= 7).toList()
          ..sort();
        return [
          for (final dia in dias)
            crear(
              dia,
              proximaOcurrencia(
                ahora: ahora,
                hora: hora.hour,
                minuto: hora.minute,
                diaSemana: dia,
              ),
              RepeticionAlarma.semanal,
            ),
        ];
      case TipoRutina.diaEspecial:
        final dia = rutina.specialDate;
        if (dia == null) return const [];
        final fecha = DateTime(
          dia.year,
          dia.month,
          dia.day,
          hora.hour,
          hora.minute,
        );
        if (!fecha.isAfter(ahora)) return const [];
        return [crear(0, fecha, RepeticionAlarma.unaVez)];
    }
  }

  // ---------------------------------------------------------- Programación

  FlutterLocalNotificationsPlugin get _plugin =>
      PhoneNotificationService.instance.plugin;

  bool get _soportado => PhoneNotificationService.instance.isSupported;

  /// Detalles de la notificación de alarma: categoría alarma, pantalla
  /// completa, vibración rítmica y melodía suave que se repite (FLAG_INSISTENT)
  /// hasta que la persona toca un botón.
  static NotificationDetails detallesAlarma() => NotificationDetails(
    android: AndroidNotificationDetails(
      canalAlarma,
      'Despertador de rutinas',
      channelDescription:
          'Suena a la hora de tus rutinas y enciende la pantalla.',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      sound: const RawResourceAndroidNotificationSound('alarma_suave'),
      playSound: true,
      enableVibration: true,
      // Patrón amable: vibra, pausa, vibra, pausa larga (en milisegundos).
      vibrationPattern: Int64List.fromList([0, 600, 400, 600, 1400]),
      // FLAG_INSISTENT (4): repite sonido y vibración hasta que se atiende.
      additionalFlags: Int32List.fromList([4]),
      ongoing: true,
      autoCancel: false,
      visibility: NotificationVisibility.public,
      timeoutAfter: 10 * 60 * 1000,
      actions: const [
        AndroidNotificationAction(
          accionComenzar,
          '¡Comenzar mi rutina!',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          accionPosponer,
          'Recordar en 10 minutos',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    ),
  );

  /// Modo de programación: exacto si Android lo permite; si no (Android
  /// 13/14 sin el permiso de alarmas exactas) se degrada sin fallar.
  Future<AndroidScheduleMode> modoProgramacion() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final puede = await android?.canScheduleExactNotifications();
      return puede == true
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } on Object {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  /// Borra las alarmas anteriores y programa las de todas las [rutinas].
  Future<void> reprogramarTodas(List<Rutina> rutinas) async {
    if (!_soportado) return;
    try {
      await PhoneNotificationService.instance.initialize();
      final prefs = await SharedPreferences.getInstance();
      for (final id in prefs.getStringList(_clavIdsProgramados) ?? const []) {
        final n = int.tryParse(id);
        if (n != null) await _plugin.cancel(id: n);
      }

      final ahora = DateTime.now();
      final plan = [for (final r in rutinas) ...planificar(r, ahora)];
      if (plan.isNotEmpty &&
          !await PhoneNotificationService.instance.ensurePermission()) {
        await prefs.setStringList(_clavIdsProgramados, const []);
        return;
      }
      final modo = await modoProgramacion();
      for (final alarma in plan) {
        await _programar(alarma, modo);
      }
      await prefs.setStringList(_clavIdsProgramados, [
        for (final a in plan) '${a.id}',
      ]);
    } on Object catch (e) {
      debugPrint('No se pudieron programar las alarmas de rutinas: $e');
    }
  }

  /// "Recordar en 10 minutos": detiene la alarma que suena y la vuelve a
  /// programar. Funciona también desde el isolate de segundo plano.
  Future<DateTime?> posponer(DatosAlarma datos, {DateTime? ahora}) async {
    final cuando = horaPostergada(ahora ?? DateTime.now());
    if (!_soportado) return cuando;
    try {
      await PhoneNotificationService.instance.initialize();
      if (datos.notificationId != null) {
        await _plugin.cancel(id: datos.notificationId!);
      }
      final alarma = AlarmaPlanificada(
        id: idParaRutina(datos.rutinaId, ranuraPosponer),
        fecha: cuando,
        repeticion: RepeticionAlarma.unaVez,
        rutinaId: datos.rutinaId,
        titulo: datos.titulo,
      );
      await _programar(alarma, await modoProgramacion());
      return cuando;
    } on Object catch (e) {
      debugPrint('No se pudo posponer la alarma: $e');
      return null;
    }
  }

  /// Detiene la melodía y la vibración de una alarma que está sonando.
  Future<void> detener(int? notificationId) async {
    if (notificationId == null) return;
    await PhoneNotificationService.instance.cancel(notificationId);
  }

  Future<void> _programar(
    AlarmaPlanificada alarma,
    AndroidScheduleMode modo,
  ) async {
    final f = alarma.fecha;
    await _plugin.zonedSchedule(
      id: alarma.id,
      title: '⏰ ${alarma.titulo}',
      body: 'Es la hora de tu rutina. ¡Tú puedes!',
      scheduledDate: tz.TZDateTime(
        tz.local,
        f.year,
        f.month,
        f.day,
        f.hour,
        f.minute,
      ),
      notificationDetails: detallesAlarma(),
      androidScheduleMode: modo,
      matchDateTimeComponents: switch (alarma.repeticion) {
        RepeticionAlarma.diaria => DateTimeComponents.time,
        RepeticionAlarma.semanal => DateTimeComponents.dayOfWeekAndTime,
        RepeticionAlarma.unaVez => null,
      },
      payload: alarma.payload,
    );
  }
}
