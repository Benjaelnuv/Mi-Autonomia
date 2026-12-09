import 'package:flutter/material.dart';

import '../../services/voz/limpiador_habla_disfluente.dart';
import '../../services/voz/parser_numeros_es.dart';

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

final _regexHoraHablada = RegExp(
  r'\b(?:a\s+la(?:s)?\s+)'
  r'(una|un|uno|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|once|doce|'
  r'trece|catorce|quince|diecis[eé]is|diecisiete|dieciocho|diecinueve|veinte|'
  r'veinti[uú]n[oa]?|veintid[oó]s|veintitr[eé]s|\d{1,2})'
  r'(?:\s+(y\s+(?:media|cuarto)|en\s+punto|'
  r'(?:un|uno|dos|tres|cuatro|cinco|seis|siete|ocho|nueve|diez|quince|veinte|'
  r'veinticinco|treinta|cuarenta|cuarenta\s+y\s+cinco|cincuenta)))?'
  r'(?:\s*(?:de\s+la\s+(mañana|manana|tarde|noche)|horas?|hrs?))?\b',
  caseSensitive: false,
);

int? _minutoDesdeComplementoHablado(String? comp) {
  if (comp == null || comp.trim().isEmpty) return 0;
  final c = comp.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  if (c == 'en punto') return 0;
  if (c == 'y cuarto') return 15;
  if (c == 'y media') return 30;
  final n = extraerNumeroEspanol(c);
  if (n != null && n >= 0 && n <= 59) return n;
  return null;
}

String _limpiarPrefijosConversacionales(String texto) {
  var actual = texto.trim();
  // Quita muletillas conversacionales iniciales ("Ya, ahora...", "Mira, ...").
  for (var i = 0; i < 3; i++) {
    final next = actual
        .replaceFirst(
          RegExp(r'^(?:ya|eh|bueno|mira|oye|entonces|ahora)[,\s]+', caseSensitive: false),
          '',
        )
        .trim();
    if (next == actual || next.length < 3) break;
    actual = next;
  }

  // Quita encabezados tipo "voy a hacer la tarea de lavar la ropa" -> "lavar la ropa".
  final mTarea = RegExp(
    r'^(?:(?:yo\s+)?voy\s+a\s+)?(?:hacer\s+)?la\s+tarea\s+de\s+(.+)$',
    caseSensitive: false,
  ).firstMatch(actual);
  if (mTarea != null && mTarea.group(1)!.trim().length >= 2) {
    return mTarea.group(1)!.trim();
  }

  // Quita "yo voy a hacer la cama" / "voy a lavar la ropa" -> acción directa.
  final mVoy = RegExp(
    r'^(?:yo\s+)?voy\s+a\s+((?:hacer|lavar|ordenar|comprar|tomar|ir|llamar|preparar|limpiar|sacar|barrer|cocinar)\b.+)$',
    caseSensitive: false,
  ).firstMatch(actual);
  if (mVoy != null && mVoy.group(1)!.trim().length >= 2) {
    return mVoy.group(1)!.trim();
  }

  return actual;
}

/// Extrae título limpio y hora opcional desde una frase hablada.
ResultadoVozTarea extraerTareaYHoraDeVoz(String texto) {
  var limpio = limpiarHablaDisfluente(texto)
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
  } else {
    final mHab = _regexHoraHablada.firstMatch(limpio);
    if (mHab != null) {
      final horaRaw = int.tryParse(mHab.group(1) ?? '') ??
          extraerNumeroEspanol(mHab.group(1) ?? '');
      final minRaw = _minutoDesdeComplementoHablado(mHab.group(2));
      final franja = mHab.group(3)?.toLowerCase();
      if (horaRaw != null &&
          minRaw != null &&
          horaRaw >= 0 &&
          horaRaw <= 23 &&
          minRaw >= 0 &&
          minRaw <= 59) {
        var hora = horaRaw;
        if (franja == 'tarde' || franja == 'noche') {
          if (hora >= 1 && hora < 12) hora += 12;
        } else if (franja == 'mañana' || franja == 'manana') {
          if (hora == 12) hora = 0;
        } else if (hora == 1 &&
            (mHab.group(0)!.toLowerCase().contains('a la 1') ||
                mHab.group(0)!.toLowerCase().contains('a la una'))) {
          hora = 13;
        }
        horaDetectada = TimeOfDay(hour: hora, minute: minRaw);

        final sinHora = (limpio.substring(0, mHab.start) +
                limpio.substring(mHab.end))
            .replaceAll(RegExp(r'\s+'), ' ')
            .replaceAll(RegExp(r'^[\s,;:-]+|[\s,;:-]+$'), '')
            .trim();
        if (sinHora.isNotEmpty) {
          limpio = sinHora;
        }
      }
    }
  }

  limpio = _limpiarPrefijosConversacionales(limpio);
  final tituloFinal = limpio.length == 1
      ? limpio.toUpperCase()
      : '${limpio[0].toUpperCase()}${limpio.substring(1)}';

  return ResultadoVozTarea(titulo: tituloFinal, hora: horaDetectada);
}
