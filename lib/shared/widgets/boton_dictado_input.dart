import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voz/stt_service.dart';

/// Convierte un dictado hablado en dígitos limpios (ej: "15 mil", "veinte mil",
/// "12.500", "nueve ocho uno") para inputs numéricos o de montos.
String normalizarDigitosDeVoz(String texto, {bool formatoMiles = false}) {
  final raw = texto.trim().toLowerCase();
  if (raw.isEmpty) return '';

  // Caso 1: viene una combinación simple como "15 mil" o "2 mil pesos".
  final matchMilesNum = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*mil\b',
  ).firstMatch(raw);
  String digits;
  if (matchMilesNum != null) {
    final baseStr = matchMilesNum.group(1)!.replaceAll(',', '.');
    final baseNum = double.tryParse(baseStr);
    digits = baseNum != null
        ? (baseNum * 1000).round().toString()
        : raw.replaceAll(RegExp(r'\D'), '');
  } else {
    final yaTieneDigitos = RegExp(r'\d').hasMatch(raw);
    if (yaTieneDigitos) {
      digits = raw.replaceAll(RegExp(r'\D'), '');
    } else {
      digits = _palabrasANumero(raw);
    }
  }

  if (digits.isEmpty) return '';
  if (!formatoMiles) return digits;
  return _formatearMiles(digits);
}

String _formatearMiles(String soloDigitos) {
  final limpio = soloDigitos.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  final buf = StringBuffer();
  for (var i = 0; i < limpio.length; i++) {
    if (i > 0 && (limpio.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(limpio[i]);
  }
  return buf.toString();
}

String _palabrasANumero(String raw) {
  const mapaBase = <String, int>{
    'cero': 0,
    'un': 1,
    'uno': 1,
    'una': 1,
    'dos': 2,
    'tres': 3,
    'cuatro': 4,
    'cinco': 5,
    'seis': 6,
    'siete': 7,
    'ocho': 8,
    'nueve': 9,
    'diez': 10,
    'once': 11,
    'doce': 12,
    'trece': 13,
    'catorce': 14,
    'quince': 15,
    'dieciseis': 16,
    'dieciséis': 16,
    'diecisiete': 17,
    'dieciocho': 18,
    'diecinueve': 19,
    'veinte': 20,
    'veintiun': 21,
    'veintiuno': 21,
    'veintiuna': 21,
    'veintidos': 22,
    'veintidós': 22,
    'veintitres': 23,
    'veintitrés': 23,
    'veinticuatro': 24,
    'veinticinco': 25,
    'veintiseis': 26,
    'veintiséis': 26,
    'veintisiete': 27,
    'veintiocho': 28,
    'veintinueve': 29,
    'treinta': 30,
    'cuarenta': 40,
    'cincuenta': 50,
    'sesenta': 60,
    'setenta': 70,
    'ochenta': 80,
    'noventa': 90,
    'cien': 100,
    'ciento': 100,
    'doscientos': 200,
    'trescientos': 300,
    'cuatrocientos': 400,
    'quinientos': 500,
    'seiscientos': 600,
    'setecientos': 700,
    'ochocientos': 800,
    'novecientos': 900,
  };

  final tokens = raw
      .replaceAll(RegExp(r'[^a-záéíóúüñ\s]'), ' ')
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty && t != 'y' && t != 'pesos' && t != 'peso')
      .toList();
  if (tokens.isEmpty) return '';

  // Si todos los tokens son dígitos sueltos (ej. teléfono "nueve cuatro uno"),
  // concatenarlos preserva ceros a la izquierda.
  final todosDigitosSueltos = tokens.every((t) {
    final v = mapaBase[t];
    return v != null && v >= 0 && v <= 9;
  });
  if (todosDigitosSueltos && tokens.length >= 2) {
    return tokens.map((t) => mapaBase[t]!).join();
  }

  var total = 0;
  var parcial = 0;
  var reconocioAlgo = false;

  for (final token in tokens) {
    if (token == 'mil') {
      parcial = parcial == 0 ? 1 : parcial;
      total += parcial * 1000;
      parcial = 0;
      reconocioAlgo = true;
      continue;
    }
    if (token == 'millon' || token == 'millón' || token == 'millones') {
      parcial = parcial == 0 ? 1 : parcial;
      total += parcial * 1000000;
      parcial = 0;
      reconocioAlgo = true;
      continue;
    }
    final val = mapaBase[token];
    if (val != null) {
      parcial += val;
      reconocioAlgo = true;
    }
  }
  total += parcial;
  return reconocioAlgo ? '$total' : '';
}

/// Botón reutilizable de micrófono para insertar en `InputDecoration.suffixIcon`
/// (o junto al campo) en cualquier `TextField` no secreto de la app.
///
/// Reutiliza [SttService.escucharConVad] para dictado rápido con corte
/// automático al detectar silencio.
class BotonDictadoInput extends StatefulWidget {
  const BotonDictadoInput({
    super.key,
    required this.controller,
    this.stt,
    this.onDictado,
    this.soloNumeros = false,
    this.esMonto = false,
    this.reemplazarTexto = false,
    this.compacto = false,
    this.tooltip = 'Dictar por voz',
  });

  /// Fábrica opcional usada en pruebas unitarias/widget para simular dictado.
  static SttService Function()? fabricaSttDePrueba;

  final TextEditingController controller;
  final SttService? stt;
  final ValueChanged<String>? onDictado;
  final bool soloNumeros;
  final bool esMonto;
  final bool reemplazarTexto;
  final bool compacto;
  final String tooltip;

  @override
  State<BotonDictadoInput> createState() => _EstadoBotonDictadoInput();
}

class _EstadoBotonDictadoInput extends State<BotonDictadoInput> {
  SttService? _stt;
  bool _escuchando = false;

  @override
  void dispose() {
    if (_escuchando) {
      unawaited(_stt?.detener());
    }
    super.dispose();
  }

  String _combinarTexto(String base, String dictado) {
    final limpio = dictado.trim();
    if (limpio.isEmpty) return base;
    if (widget.soloNumeros || widget.esMonto) {
      final numTexto = normalizarDigitosDeVoz(
        limpio,
        formatoMiles: widget.esMonto,
      );
      if (numTexto.isEmpty) return base;
      return numTexto;
    }
    if (widget.reemplazarTexto || base.trim().isEmpty) {
      return limpio;
    }
    return '${base.trimRight()} $limpio';
  }

  void _aplicarAlControlador(String nuevo) {
    widget.controller.value = TextEditingValue(
      text: nuevo,
      selection: TextSelection.collapsed(offset: nuevo.length),
    );
    widget.onDictado?.call(nuevo);
  }

  Future<void> _alternar() async {
    HapticFeedback.selectionClick();
    if (_escuchando) {
      await _stt?.detener();
      if (mounted) setState(() => _escuchando = false);
      return;
    }

    final servicio =
        _stt ??
        widget.stt ??
        BotonDictadoInput.fabricaSttDePrueba?.call() ??
        SttService();
    _stt = servicio;
    final baseInicial = widget.controller.text;

    setState(() => _escuchando = true);
    final iniciado = await servicio.escucharConVad(
      (texto) {
        if (!mounted) return;
        final nuevo = _combinarTexto(baseInicial, texto);
        _aplicarAlControlador(nuevo);
        setState(() => _escuchando = false);
      },
      onPartial: (parcial) {
        if (!mounted || widget.soloNumeros || widget.esMonto) return;
        final nuevo = _combinarTexto(baseInicial, parcial);
        _aplicarAlControlador(nuevo);
      },
      onFinalizadoSinTexto: () {
        if (mounted) setState(() => _escuchando = false);
      },
    );

    if (!iniciado && mounted) {
      setState(() => _escuchando = false);
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('El micrófono no está disponible en este momento.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorIcono = _escuchando ? kRed : kBlue;
    return IconButton(
      tooltip: _escuchando ? 'Detener dictado' : widget.tooltip,
      onPressed: _alternar,
      constraints: widget.compacto
          ? const BoxConstraints(minWidth: 40, minHeight: 40)
          : const BoxConstraints(minWidth: 48, minHeight: 48),
      padding: widget.compacto ? const EdgeInsets.all(6) : null,
      icon: Icon(
        _escuchando ? Icons.stop_circle_rounded : Icons.mic_rounded,
        color: colorIcono,
      ),
    );
  }
}
