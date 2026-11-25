import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/storage_service.dart';

/// Medicamento registrado en "Mis remedios" con horario diario, foto opcional
/// de la caja o pastilla y control de toma diaria para evitar duplicados.
class Remedio {
  Remedio({
    required this.id,
    required this.nombre,
    required this.hora,
    required this.minuto,
    this.fotoPath,
    this.ultimaTomaDia,
    this.notificationId,
  });

  final String id;
  final String nombre;
  final int hora;
  final int minuto;
  final String? fotoPath;
  final String? ultimaTomaDia;
  final int? notificationId;

  TimeOfDay get horario => TimeOfDay(hour: hora, minute: minuto);

  String get horarioTexto =>
      '${hora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';

  bool tomadoEnDia(DateTime fecha) => ultimaTomaDia == dayKey(fecha);

  bool get tomadoHoy => tomadoEnDia(DateTime.now());

  Remedio copiarCon({
    String? nombre,
    int? hora,
    int? minuto,
    String? fotoPath,
    String? ultimaTomaDia,
    bool limpiarUltimaToma = false,
    int? notificationId,
  }) {
    return Remedio(
      id: id,
      nombre: nombre ?? this.nombre,
      hora: hora ?? this.hora,
      minuto: minuto ?? this.minuto,
      fotoPath: fotoPath ?? this.fotoPath,
      ultimaTomaDia: limpiarUltimaToma
          ? null
          : (ultimaTomaDia ?? this.ultimaTomaDia),
      notificationId: notificationId ?? this.notificationId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'hora': hora,
    'minuto': minuto,
    'fotoPath': fotoPath,
    'ultimaTomaDia': ultimaTomaDia,
    'notificationId': notificationId,
  };

  static Remedio? fromJson(Map<String, dynamic> map) {
    final id = map['id'];
    final nombre = map['nombre'];
    final hora = map['hora'];
    final minuto = map['minuto'];
    if (id is! String ||
        nombre is! String ||
        nombre.trim().isEmpty ||
        hora is! num ||
        minuto is! num) {
      return null;
    }
    return Remedio(
      id: id,
      nombre: nombre.trim(),
      hora: hora.toInt().clamp(0, 23),
      minuto: minuto.toInt().clamp(0, 59),
      fotoPath: map['fotoPath'] is String ? map['fotoPath'] as String : null,
      ultimaTomaDia: map['ultimaTomaDia'] is String
          ? map['ultimaTomaDia'] as String
          : null,
      notificationId: map['notificationId'] is num
          ? (map['notificationId'] as num).toInt()
          : null,
    );
  }
}

/// Persistencia local de "Mis remedios" sobre [StorageService].
class AlmacenRemedios {
  AlmacenRemedios(this._storage);

  static const clave = 'remediosUsuario';

  final StorageService? _storage;

  List<Remedio> cargar() {
    final raw = _storage?.getString(clave);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final lista = <Remedio>[];
      for (final item in decoded) {
        if (item is Map) {
          final parsed = Remedio.fromJson(Map<String, dynamic>.from(item));
          if (parsed != null) lista.add(parsed);
        }
      }
      lista.sort((a, b) {
        final cmpHora = a.hora.compareTo(b.hora);
        return cmpHora != 0 ? cmpHora : a.minuto.compareTo(b.minuto);
      });
      return lista;
    } on FormatException {
      return [];
    }
  }

  Future<void> guardar(List<Remedio> remedios) async {
    await _storage?.setString(
      clave,
      jsonEncode([for (final r in remedios) r.toJson()]),
    );
  }

  Future<List<Remedio>> agregar(Remedio remedio) async {
    final actual = cargar()..add(remedio);
    actual.sort((a, b) {
      final cmpHora = a.hora.compareTo(b.hora);
      return cmpHora != 0 ? cmpHora : a.minuto.compareTo(b.minuto);
    });
    await guardar(actual);
    return actual;
  }

  Future<List<Remedio>> alternarTomaHoy(String id, {DateTime? hoy}) async {
    final fecha = hoy ?? DateTime.now();
    final claveHoy = dayKey(fecha);
    final actual = cargar();
    final actualizado = [
      for (final r in actual)
        if (r.id == id)
          r.tomadoEnDia(fecha)
              ? r.copiarCon(limpiarUltimaToma: true)
              : r.copiarCon(ultimaTomaDia: claveHoy)
        else
          r,
    ];
    await guardar(actualizado);
    return actualizado;
  }

  Future<List<Remedio>> eliminar(String id) async {
    final actual = cargar()..removeWhere((r) => r.id == id);
    await guardar(actual);
    return actual;
  }
}
