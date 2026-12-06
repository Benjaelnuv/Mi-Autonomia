import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_tokens.dart';
import '../widgets/boton_fisico_spring.dart';
import 'no_split_text.dart';

/// Botón grande que ignora toques repetidos durante 600 ms.
///
/// Evita que un doble toque sin querer anote dos vasos, dos pagos o dos
/// tareas. Lleva ícono en insignia armoniosa + palabra y alto mínimo de 64 dp.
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
    final scheme = Theme.of(context).colorScheme;
    final alTocar = widget.alTocar == null ? null : _tocar;
    final colorEfectivo = widget.color ?? scheme.primary;
    final textoEfectivo = widget.contorno
        ? (widget.colorTexto ?? colorEfectivo)
        : (widget.colorTexto ?? AppTokens.textoSobre(colorEfectivo));
    final fondoInsignia = widget.contorno
        ? colorEfectivo.withValues(alpha: 0.12)
        : textoEfectivo == AppTokens.tinta
        ? Colors.black.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.20);

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radioBoton),
    );
    final estilo =
        (widget.contorno
                ? OutlinedButton.styleFrom(
                    foregroundColor: textoEfectivo,
                    side: BorderSide(color: colorEfectivo, width: 2),
                    shape: shape,
                  )
                : FilledButton.styleFrom(
                    backgroundColor: colorEfectivo,
                    foregroundColor: textoEfectivo,
                    elevation: 2,
                    shadowColor: colorEfectivo.withValues(alpha: 0.35),
                    shape: shape,
                  ))
            .copyWith(
              minimumSize: const WidgetStatePropertyAll(
                Size(AppTokens.toqueMinimo, AppTokens.toqueGrande),
              ),
            );

    final contenido = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icono != null) ...[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: fondoInsignia,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icono, size: 24, color: textoEfectivo),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: NoSplitText(
            widget.texto,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );

    final boton = widget.contorno
        ? OutlinedButton(onPressed: alTocar, style: estilo, child: contenido)
        : FilledButton(onPressed: alTocar, style: estilo, child: contenido);

    return BotonFisicoSpring(
      haptico: false,
      escalaPresionado: widget.alTocar == null ? 1.0 : 0.96,
      child: boton,
    );
  }
}
