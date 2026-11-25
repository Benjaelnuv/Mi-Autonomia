import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Acción ejecutable detectada desde una frase por voz o texto en el Asistente.
/// Siempre requiere confirmación explícita en 1 toque antes de modificar datos.
sealed class AccionAsistente {
  const AccionAsistente();

  String get etiquetaBoton;
  String get propuestaRespuesta;
  String get mensajeConfirmado;
  IconData get icono;
  Color get color;
}

class AccionAgregarAgua extends AccionAsistente {
  const AccionAgregarAgua({required this.vasos});

  final int vasos;

  @override
  String get etiquetaBoton =>
      vasos == 1 ? 'Sí, anotar 1 vaso de agua' : 'Sí, anotar $vasos vasos de agua';

  @override
  String get propuestaRespuesta => vasos == 1
      ? '¿Quieres que anote 1 vaso de agua en Mi salud? Toca el botón de abajo para confirmar.'
      : '¿Quieres que anote $vasos vasos de agua en Mi salud? Toca el botón de abajo para confirmar.';

  @override
  String get mensajeConfirmado => vasos == 1
      ? '¡Listo! Anoté 1 vaso de agua en Mi salud.'
      : '¡Listo! Anoté $vasos vasos de agua en Mi salud.';

  @override
  IconData get icono => Icons.water_drop_rounded;

  @override
  Color get color => const Color(0xFF0369A1);
}

class AccionAgregarTarea extends AccionAsistente {
  const AccionAgregarTarea({required this.titulo, this.hora});

  final String titulo;
  final TimeOfDay? hora;

  String get _horaTexto => hora == null
      ? ''
      : ' a las ${hora!.hour.toString().padLeft(2, '0')}:${hora!.minute.toString().padLeft(2, '0')}';

  @override
  String get etiquetaBoton => 'Sí, agregar tarea "$titulo"$_horaTexto';

  @override
  String get propuestaRespuesta =>
      '¿Quieres que agregue la tarea "$titulo"$_horaTexto en tu lista de hoy? Toca el botón de abajo para confirmar.';

  @override
  String get mensajeConfirmado =>
      '¡Listo! Agregué "$titulo"$_horaTexto a tus tareas de hoy.';

  @override
  IconData get icono => Icons.check_circle_rounded;

  @override
  Color get color => kBlue;
}

class AccionRegistrarGasto extends AccionAsistente {
  const AccionRegistrarGasto({required this.monto, required this.motivo});

  final int monto;
  final String motivo;

  @override
  String get etiquetaBoton => 'Sí, anotar gasto de ${money(monto.toDouble())}';

  @override
  String get propuestaRespuesta =>
      '¿Quieres que anote un gasto de ${money(monto.toDouble())} ($motivo) en tu billetera? Toca el botón para confirmar.';

  @override
  String get mensajeConfirmado =>
      '¡Listo! Anoté el gasto de ${money(monto.toDouble())} en tu billetera.';

  @override
  IconData get icono => Icons.remove_circle_rounded;

  @override
  Color get color => kRed;
}

class AccionRegistrarIngreso extends AccionAsistente {
  const AccionRegistrarIngreso({required this.monto, required this.motivo});

  final int monto;
  final String motivo;

  @override
  String get etiquetaBoton =>
      'Sí, anotar ingreso de ${money(monto.toDouble())}';

  @override
  String get propuestaRespuesta =>
      '¿Quieres que anote un ingreso de ${money(monto.toDouble())} ($motivo) en tu billetera? Toca el botón para confirmar.';

  @override
  String get mensajeConfirmado =>
      '¡Listo! Anoté el ingreso de ${money(monto.toDouble())} en tu billetera.';

  @override
  IconData get icono => Icons.add_circle_rounded;

  @override
  Color get color => kGreen;
}

String _normalizarTexto(String texto) => texto
    .trim()
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

int? _parsearMonto(String texto) {
  final match = RegExp(r'\b(\d{1,3}(?:\.\d{3})+|\d{2,7})\b').firstMatch(texto);
  if (match == null) return null;
  final limpio = match.group(1)!.replaceAll('.', '');
  final valor = int.tryParse(limpio);
  if (valor == null || valor <= 0) return null;
  return valor;
}

TimeOfDay? _extraerHora(String texto) {
  final match = RegExp(
    r'a las\s+(\d{1,2})(?::(\d{2}))?',
    caseSensitive: false,
  ).firstMatch(texto);
  if (match == null) return null;
  final h = int.tryParse(match.group(1) ?? '');
  final m = int.tryParse(match.group(2) ?? '0') ?? 0;
  if (h == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return TimeOfDay(hour: h, minute: m);
}

String _capitalizar(String s) {
  final limpio = s.trim();
  if (limpio.isEmpty) return limpio;
  return limpio[0].toUpperCase() + limpio.substring(1);
}

/// Detecta si la frase del usuario pide ejecutar una acción directa en la app.
/// Devuelve `null` para preguntas informativas normales.
AccionAsistente? detectarAccionAsistente(String entrada) {
  final original = entrada.trim();
  if (original.isEmpty) return null;
  final norm = _normalizarTexto(original);

  // Ignora preguntas consultivas ("¿cuánta agua tomé?", "¿qué tareas tengo?").
  final esPreguntaConsulta =
      norm.contains('cuanto') ||
      norm.contains('cuanta') ||
      norm.contains('cuantos') ||
      norm.contains('como voy') ||
      norm.startsWith('dime ') ||
      norm.startsWith('que tengo') ||
      norm.startsWith('que tareas');
  if (esPreguntaConsulta) return null;

  // 1. Registrar agua: "anota que tomé agua", "tomé 2 vasos de agua".
  final pideAgua = RegExp(
    r'\b(anota|agrega|registra|pon|tome|bebi|me tome)\b.*\b(agua|vaso|vasos)\b',
  ).hasMatch(norm);
  if (pideAgua) {
    final cantMatch = RegExp(r'\b([1-5])\s+vasos?\b').firstMatch(norm);
    final vasos = int.tryParse(cantMatch?.group(1) ?? '1') ?? 1;
    return AccionAgregarAgua(vasos: vasos.clamp(1, 5));
  }

  // 2. Agregar tarea: "agrega tarea comprar pan a las 17:00".
  final tareaMatch = RegExp(
    r'(?:agrega|anota|crea|anade|pon)\s+(?:una\s+|la\s+|mi\s+)?(?:tarea|pendiente|recordatorio)\s*:?\s*(.+)',
    caseSensitive: false,
  ).firstMatch(original);
  if (tareaMatch != null) {
    var resto = tareaMatch.group(1)!.trim();
    final hora = _extraerHora(resto);
    resto = resto
        .replaceAll(
          RegExp(r'\s*a las\s+\d{1,2}(?::\d{2})?', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'[.!?]+$'), '')
        .trim();
    if (resto.length >= 2) {
      return AccionAgregarTarea(titulo: _capitalizar(resto), hora: hora);
    }
  }

  // 3. Registrar gasto: "gasté 3.000 en colación".
  final pideGasto = RegExp(
    r'\b(gaste|pague|compre|retire|anota un gasto|registra un gasto)\b',
  ).hasMatch(norm);
  if (pideGasto) {
    final monto = _parsearMonto(original);
    if (monto != null) {
      final motivoMatch = RegExp(
        r'\b(?:en|de|por)\s+([^.!?\d][^.!?\n]{1,40})',
        caseSensitive: false,
      ).firstMatch(original);
      final motivo = motivoMatch != null
          ? _capitalizar(motivoMatch.group(1)!.trim())
          : 'Gasto anotado con asistente';
      return AccionRegistrarGasto(monto: monto, motivo: motivo);
    }
  }

  // 4. Registrar ingreso: "recibí 20.000 de sueldo".
  final pideIngreso = RegExp(
    r'\b(recibi|ingrese|gane|me dieron|me pagaron|anota un ingreso|registra un ingreso)\b',
  ).hasMatch(norm);
  if (pideIngreso) {
    final monto = _parsearMonto(original);
    if (monto != null) {
      final motivoMatch = RegExp(
        r'\b(?:de|por|en)\s+([^.!?\d][^.!?\n]{1,40})',
        caseSensitive: false,
      ).firstMatch(original);
      final motivo = motivoMatch != null
          ? _capitalizar(motivoMatch.group(1)!.trim())
          : 'Ingreso anotado con asistente';
      return AccionRegistrarIngreso(monto: monto, motivo: motivo);
    }
  }

  return null;
}
