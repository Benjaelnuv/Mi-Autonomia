import 'package:flutter/material.dart';

/// De dónde viene un dato del calendario.
enum OrigenDato {
  /// Guardado en el teléfono.
  local,

  /// Traído desde la base de datos.
  remoto,

  /// Creado automáticamente por una rutina.
  rutina,

  /// Turno fijo configurado en "Mi perfil".
  perfil,
}

/// Evento puntual del calendario (cita, cumpleaños, salida, etc.).
class EventoCalendario {
  EventoCalendario({
    String? id,
    required this.title,
    required DateTime date,
    this.time,
    this.duration,
    this.description,
    this.origen = OrigenDato.local,
    this.notificationId,
  }) : id = id ?? generarIdLocal(),
       date = DateTime(date.year, date.month, date.day);

  final String id;
  final String title;
  final DateTime date;
  final TimeOfDay? time;
  final Duration? duration;
  final String? description;
  final OrigenDato origen;

  /// Id del recordatorio programado en el teléfono (para poder cancelarlo).
  int? notificationId;

  /// Formato de la tabla `eventos` (ver docs/base_de_datos/esquema_calendario.sql).
  Map<String, dynamic> toJson({String? usuarioId}) => {
    if (origen == OrigenDato.remoto) 'id': id,
    'usuario_id': ?usuarioId,
    'titulo': title,
    'fecha': fechaAJson(date),
    'hora': horaAJson(time),
    'duracion_min': duration?.inMinutes,
    'descripcion': description,
  };

  /// Formato para guardar en el teléfono (incluye id y origen).
  Map<String, dynamic> toLocalJson() => {
    ...toJson(),
    'id': id,
    'origen': origen.name,
    'notification_id': notificationId,
  };

  factory EventoCalendario.fromJson(
    Map<String, dynamic> json, {
    OrigenDato origen = OrigenDato.remoto,
  }) {
    final minutos = (json['duracion_min'] as num?)?.toInt();
    return EventoCalendario(
      id: json['id']?.toString(),
      title: (json['titulo'] ?? '').toString(),
      date: fechaDesdeJson(json['fecha']),
      time: horaDesdeJson(json['hora']),
      duration: minutos == null ? null : Duration(minutes: minutos),
      description: json['descripcion']?.toString(),
      origen: json['origen'] is String
          ? OrigenDato.values.byName(json['origen'] as String)
          : origen,
      notificationId: (json['notification_id'] as num?)?.toInt(),
    );
  }
}

/// Turno de trabajo o taller en un día concreto.
class TurnoCalendario {
  TurnoCalendario({
    String? id,
    this.title = 'Mi turno',
    required DateTime date,
    this.start,
    this.end,
    this.place,
    this.esTurnoCubierto = false,
    this.origen = OrigenDato.local,
  }) : id = id ?? generarIdLocal(),
       date = DateTime(date.year, date.month, date.day);

  final String id;
  final String title;
  final DateTime date;
  final TimeOfDay? start;
  final TimeOfDay? end;
  final String? place;
  final bool esTurnoCubierto;
  final OrigenDato origen;

  Map<String, dynamic> toJson({String? usuarioId}) => {
    if (origen == OrigenDato.remoto) 'id': id,
    'usuario_id': ?usuarioId,
    'titulo': title,
    'fecha': fechaAJson(date),
    'hora_inicio': horaAJson(start),
    'hora_fin': horaAJson(end),
    'lugar': place,
    if (esTurnoCubierto) 'es_turno_cubierto': true,
  };

  Map<String, dynamic> toLocalJson() => {
    ...toJson(),
    'id': id,
    'origen': origen.name,
  };

  factory TurnoCalendario.fromJson(
    Map<String, dynamic> json, {
    OrigenDato origen = OrigenDato.remoto,
  }) => TurnoCalendario(
    id: json['id']?.toString(),
    title: (json['titulo'] ?? 'Mi turno').toString(),
    date: fechaDesdeJson(json['fecha']),
    start: horaDesdeJson(json['hora_inicio']),
    end: horaDesdeJson(json['hora_fin']),
    place: json['lugar']?.toString(),
    esTurnoCubierto: json['es_turno_cubierto'] == true,
    origen: json['origen'] is String
        ? OrigenDato.values.byName(json['origen'] as String)
        : origen,
  );
}

// ------------------------------------------------------------- Utilidades

var _contadorId = 0;

String generarIdLocal() =>
    'local-${DateTime.now().microsecondsSinceEpoch}-${_contadorId++}';

String _dos(int n) => n.toString().padLeft(2, '0');

/// 2026-11-15
String fechaAJson(DateTime d) => '${d.year}-${_dos(d.month)}-${_dos(d.day)}';

DateTime fechaDesdeJson(Object? valor) {
  final d = DateTime.parse(valor.toString());
  return DateTime(d.year, d.month, d.day);
}

/// 08:30 (las bases de datos suelen devolver 08:30:00, también se acepta).
String? horaAJson(TimeOfDay? t) =>
    t == null ? null : '${_dos(t.hour)}:${_dos(t.minute)}';

TimeOfDay? horaDesdeJson(Object? valor) {
  if (valor == null) return null;
  final partes = valor.toString().split(':');
  if (partes.length < 2) return null;
  final h = int.tryParse(partes[0]);
  final m = int.tryParse(partes[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h, minute: m);
}

/// Minutos desde medianoche, para ordenar (sin hora va primero).
int minutosDelDia(TimeOfDay? t) => t == null ? -1 : t.hour * 60 + t.minute;
