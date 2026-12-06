import 'package:flutter/material.dart';

/// Resultado de interpretar una frase dictada por voz para crear una tarea.
class ResultadoVozTarea {
  const ResultadoVozTarea({
    required this.titulo,
    this.hora,
  });

  final String titulo;
  final TimeOfDay? hora;
}

final _regexHora = RegExp(
  r'\b(?:a\s+la(?:s)?\s+)(\d{1,2})(?::(\d{2}))?'
  r'(?:\s*(?:de\s+la\s+(mañana|manana|tarde|noche)|horas?|hrs?))?\b',
  caseSensitive: false,
);

/// Extrae título limpio y hora opcional desde una frase hablada.
///
/// Ejemplos:
/// - `"comprar pan a las 10:30"` -> `("Comprar pan", 10:30)`
/// - `"ir al doctor a las 4 de la tarde"` -> `("Ir al doctor", 16:00)`
/// - `"almorzar a la 1"` -> `("Almorzar", 13:00)` o `01:00`? Ver lógica abajo:
///   las horas `1..7` sin franja explícita tras `"a la(s)"` en tareas cotidianas
///   suelen ser `13..19` salvo que diga `"de la mañana"`; aquí convertimos
///   explícitamente `"de la tarde"` / `"de la noche"` y tratamos `"a la 1"` sin
///   franja como `13:00` (almuerzo/siesta) y `8..12` como mañana, manteniendo
///   `1..11` literal cuando viene con `:mm` > `12` o franja `"mañana"`.
ResultadoVozTarea extraerTareaYHoraDeVoz(String texto) {
  var limpio = texto
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.,;:!?¿¡]+$'), '')
      .trim();
  if (limpio.isEmpty) {
    return const ResultadoVozTarea(titulo: '');
  }

  TimeOfDay? horaDetectada;
  final match = _regexHora.firstMatch(limpio);
  if (match != null) {
    final horaRaw = int.tryParse(match.group(1) ?? '');
    final minRaw = int.tryParse(match.group(2) ?? '0') ?? 0;
    final franja = match.group(3)?.toLowerCase();

    if (horaRaw != null && horaRaw >= 0 && horaRaw <= 23 && minRaw >= 0 && minRaw <= 59) {
      var hora = horaRaw;
      if (franja == 'tarde' || franja == 'noche') {
        if (hora >= 1 && hora < 12) hora += 12;
      } else if (franja == 'mañana' || franja == 'manana') {
        if (hora == 12) hora = 0;
      } else if (hora == 1 && match.group(0)!.toLowerCase().contains('a la 1')) {
        hora = 13;
      }
      horaDetectada = TimeOfDay(hour: hora, minute: minRaw);

      final sinHora = (limpio.substring(0, match.start) +
              limpio.substring(match.end))
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll(RegExp(r'^[\s,;:-]+|[\s,;:-]+$'), '')
          .trim();
      if (sinHora.isNotEmpty) {
        limpio = sinHora;
      }
    }
  }

  final tituloFinal = limpio.length == 1
      ? limpio.toUpperCase()
      : '${limpio[0].toUpperCase()}${limpio.substring(1)}';

  return ResultadoVozTarea(titulo: tituloFinal, hora: horaDetectada);
}
