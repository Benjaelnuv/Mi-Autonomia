import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme/app_tokens.dart';
import '../../services/voz/limpiador_habla_disfluente.dart';
import '../../services/voz/stt_service.dart';
import '../base/boton_armonioso.dart';
import '../base/no_split_text.dart';

/// Barra reutilizable para dictar texto por voz usando el mismo motor [SttService]
/// (con detección activa de voz/silencio VAD) que el Asistente.
///
/// Si el micrófono falla o no escucha voz, muestra un mensaje claro sin
/// bloquear el flujo de escritura o selección visual.
class BarraDictadoVoz extends StatefulWidget {
  const BarraDictadoVoz({
    super.key,
    required this.alReconocer,
    this.stt,
    this.etiqueta = 'Dictar por voz',
    this.ayuda = 'Toca el botón y habla con calma.',
    this.colorAcento = AppTokens.azul,
  });

  final SttService? stt;
  final ValueChanged<String> alReconocer;
  final String etiqueta;
  final String ayuda;
  final Color colorAcento;

  @override
  State<BarraDictadoVoz> createState() => _EstadoBarraDictadoVoz();
}

class _EstadoBarraDictadoVoz extends State<BarraDictadoVoz> {
  late final SttService _stt = widget.stt ?? SttService();
  bool _escuchando = false;
  bool _vozActiva = false;
  double _nivel = 0.0;
  String _parcial = '';
  String? _aviso;
  Timer? _timerLimite;

  @override
  void dispose() {
    _timerLimite?.cancel();
    if (_escuchando) {
      unawaited(_stt.detener());
    }
    super.dispose();
  }

  Future<void> _alternar() async {
    if (_escuchando) {
      _timerLimite?.cancel();
      final textoRespaldo = limpiarHablaDisfluente(_parcial.trim());
      final entregado = await _stt.finalizarYEntregar();
      if (!mounted) return;
      if (_escuchando) {
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivel = 0.0;
          _parcial = '';
        });
        final elegido = entregado.isNotEmpty ? entregado : textoRespaldo;
        if (elegido.isNotEmpty) widget.alReconocer(elegido);
      }
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _escuchando = true;
      _vozActiva = false;
      _nivel = 0.0;
      _parcial = '';
      _aviso = null;
    });

    final ok = await _stt.escucharConVad(
      (texto) {
        _timerLimite?.cancel();
        if (!mounted) return;
        final limpio = limpiarHablaDisfluente(texto);
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivel = 0.0;
          _parcial = '';
          _aviso = null;
        });
        if (limpio.isNotEmpty) widget.alReconocer(limpio);
      },
      onPartial: (parcial) {
        if (!mounted || !_escuchando) return;
        final limpio = limpiarHablaDisfluente(parcial);
        if (limpio != _parcial) setState(() => _parcial = limpio);
      },
      onActividadVoz: (hablando, nivel) {
        if (!mounted || !_escuchando) return;
        if (hablando != _vozActiva || (nivel - _nivel).abs() > 0.08) {
          setState(() {
            _vozActiva = hablando;
            _nivel = nivel;
          });
        }
      },
      onFinalizadoSinTexto: () {
        _timerLimite?.cancel();
        if (!mounted) return;
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivel = 0.0;
          _parcial = '';
          _aviso =
              'No escuché tu voz. Prueba de nuevo, usa dibujos o escribe.';
        });
      },
    );

    if (!mounted) return;
    if (ok) {
      _timerLimite?.cancel();
      _timerLimite = Timer(const Duration(seconds: 60), () {
        if (!mounted || !_escuchando) return;
        unawaited(_stt.finalizarYEntregar());
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivel = 0.0;
          _parcial = '';
        });
      });
    } else {
      setState(() {
        _escuchando = false;
        _vozActiva = false;
        _nivel = 0.0;
        _parcial = '';
        _aviso = 'No pude activar el micrófono. Revisa el permiso de voz.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final reducirMovimiento =
        appState.accessibilityReduceMotion ||
        MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonArmonioso(
          key: const Key('dictado_voz_btn'),
          texto: _escuchando
              ? (_parcial.isNotEmpty
                    ? 'Listo · Usar lo que dije'
                    : 'Escuchando… toca para parar')
              : widget.etiqueta,
          icono: _escuchando ? Icons.stop_rounded : Icons.mic_rounded,
          color: _escuchando ? AppTokens.rojo : widget.colorAcento,
          variante: _escuchando
              ? VarianteBoton.peligro
              : VarianteBoton.primario,
          alTocar: _alternar,
        ),
        const SizedBox(height: 8),
        if (_escuchando)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: esOscuro
                  ? const Color(0xFF1E293B)
                  : widget.colorAcento.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppTokens.radio),
              border: Border.all(
                color: _vozActiva ? AppTokens.verde : widget.colorAcento,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _vozActiva
                          ? Icons.graphic_eq_rounded
                          : Icons.hearing_rounded,
                      color: _vozActiva
                          ? AppTokens.verde
                          : widget.colorAcento,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: NoSplitText(
                        _vozActiva
                            ? 'Te estoy escuchando…'
                            : 'Habla con calma, te espero…',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!reducirMovimiento) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _vozActiva ? _nivel.clamp(0.25, 1.0) : 0.12,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: _vozActiva ? AppTokens.verde : widget.colorAcento,
                  ),
                ],
                if (_parcial.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  NoSplitText(
                    '“$_parcial”',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          )
        else if (_aviso != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTokens.rojo.withValues(alpha: esOscuro ? 0.24 : 0.10),
              borderRadius: BorderRadius.circular(AppTokens.radio),
              border: Border.all(color: AppTokens.rojo, width: 1.5),
            ),
            child: NoSplitText(
              _aviso!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          NoSplitText(
            widget.ayuda,
            style: TextStyle(
              fontSize: 16,
              color: esOscuro ? Colors.white70 : AppTokens.tintaSuave,
            ),
          ),
      ],
    );
  }
}
