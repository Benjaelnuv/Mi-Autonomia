import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_tokens.dart';
import 'no_split_text.dart';

/// Botón grande que ignora toques repetidos durante 600 ms.
///
/// Evita que un doble toque sin querer anote dos vasos, dos pagos o dos
/// tareas. Lleva ícono + palabra (nunca solo ícono) y alto mínimo de 64 dp.
class DebouncedButton extends StatefulWidget {
  const DebouncedButton({
    super.key,
    required this.texto,
    required this.alTocar,
    this.icono,
    this.color,
    this.colorTexto,
    this.contorno = false,
    this.espera = AppTokens.antirrebote,
  });

  final String texto;
  final VoidCallback? alTocar;
  final IconData? icono;
  final Color? color;
  final Color? colorTexto;
  final bool contorno;
  final Duration espera;

  @override
  State<DebouncedButton> createState() => _EstadoDebouncedButton();
}

class _EstadoDebouncedButton extends State<DebouncedButton> {
  DateTime? _ultimo;

  void _tocar() {
    final ahora = DateTime.now();
    final ultimo = _ultimo;
    if (ultimo != null && ahora.difference(ultimo) < widget.espera) return;
    _ultimo = ahora;
    HapticFeedback.selectionClick();
    widget.alTocar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final alTocar = widget.alTocar == null ? null : _tocar;
    final etiqueta = NoSplitText(
      widget.texto,
      textAlign: TextAlign.center,
    );
    final estilo = (widget.contorno
            ? OutlinedButton.styleFrom(foregroundColor: widget.color)
            : FilledButton.styleFrom(
                backgroundColor: widget.color,
                foregroundColor: widget.colorTexto,
              ))
        .copyWith(
      minimumSize: const WidgetStatePropertyAll(
        Size(AppTokens.toqueMinimo, AppTokens.toqueGrande),
      ),
    );
    final icono = widget.icono == null ? null : Icon(widget.icono, size: 28);
    // Material 3 ya envuelve `label` en un `Flexible` interno dentro de
    // `OutlinedButton.icon` / `FilledButton.icon`: no anidar otro `Flexible`.
    final Widget boton;
    if (widget.contorno) {
      boton = icono == null
          ? OutlinedButton(onPressed: alTocar, style: estilo, child: etiqueta)
          : OutlinedButton.icon(
              onPressed: alTocar,
              style: estilo,
              icon: icono,
              label: etiqueta,
            );
    } else {
      boton = icono == null
          ? FilledButton(onPressed: alTocar, style: estilo, child: etiqueta)
          : FilledButton.icon(
              onPressed: alTocar,
              style: estilo,
              icon: icono,
              label: etiqueta,
            );
    }
    return boton;
  }
}
