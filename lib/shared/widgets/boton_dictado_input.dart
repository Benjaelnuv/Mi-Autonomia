import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voz/limpiador_habla_disfluente.dart';
import '../../services/voz/parser_numeros_es.dart';
import '../../services/voz/stt_service.dart';

/// Convierte un dictado hablado en dígitos limpios (ej: "15 mil", "veinte mil",
/// "10 mil pesos", "12.500", "nueve ocho uno") para inputs numéricos o de montos.
String normalizarDigitosDeVoz(String texto, {bool formatoMiles = false}) =>
    normalizarDigitosVozEs(texto, formatoMiles: formatoMiles);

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
  String _ultimoParcial = '';
  String _baseInicial = '';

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
    final depurado = limpiarHablaDisfluente(limpio);
    if (depurado.isEmpty) return base;
    if (widget.reemplazarTexto || base.trim().isEmpty) {
      return depurado;
    }
    return '${base.trimRight()} $depurado';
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
      final textoRespaldo = _ultimoParcial.trim();
      final textoMotor = (await _stt?.finalizarYEntregar() ?? '').trim();
      if (!mounted) return;
      if (_escuchando) {
        final candidato = textoMotor.isNotEmpty ? textoMotor : textoRespaldo;
        if (candidato.isNotEmpty) {
          final nuevo = _combinarTexto(_baseInicial, candidato);
          _aplicarAlControlador(nuevo);
        }
        setState(() {
          _escuchando = false;
          _ultimoParcial = '';
        });
      }
      return;
    }

    final servicio =
        _stt ??
        widget.stt ??
        BotonDictadoInput.fabricaSttDePrueba?.call() ??
        SttService();
    _stt = servicio;
    _baseInicial = widget.controller.text;
    _ultimoParcial = '';

    setState(() => _escuchando = true);
    final iniciado = await servicio.escucharConVad(
      (texto) {
        if (!mounted) return;
        final nuevo = _combinarTexto(_baseInicial, texto);
        _aplicarAlControlador(nuevo);
        setState(() {
          _escuchando = false;
          _ultimoParcial = '';
        });
      },
      onPartial: (parcial) {
        _ultimoParcial = parcial;
        if (!mounted) return;
        final nuevo = _combinarTexto(_baseInicial, parcial);
        if ((widget.soloNumeros || widget.esMonto) &&
            (nuevo.isEmpty || nuevo == _baseInicial)) {
          return;
        }
        _aplicarAlControlador(nuevo);
      },
      onFinalizadoSinTexto: () {
        if (mounted) {
          setState(() {
            _escuchando = false;
            _ultimoParcial = '';
          });
        }
      },
    );

    if (!iniciado && mounted) {
      setState(() {
        _escuchando = false;
        _ultimoParcial = '';
      });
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
