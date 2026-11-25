import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';

/// Contenedor táctil elástico: al apoyar el dedo se comprime (escala 0.94)
/// con una vibración suave, y al soltar rebota con `Curves.easeOutBack`.
///
/// - Si se entrega [onTap], el widget atiende el toque.
/// - Si el hijo ya tiene su propio `InkWell`/botón, se deja [onTap] en
///   `null`: el resorte solo escucha el dedo (no compite por el gesto).
/// - Con "Reducir movimiento" activo no hay escala ni rebote (Regla de Oro 3),
///   pero se mantiene la vibración como respuesta física.
class BotonFisicoSpring extends StatefulWidget {
  const BotonFisicoSpring({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.escalaPresionado = 0.94,
    this.haptico = true,
    this.etiquetaSemantica,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double escalaPresionado;
  final bool haptico;

  /// Nombre para TalkBack cuando el resorte es el propio botón.
  final String? etiquetaSemantica;

  static const duracionRebote = Duration(milliseconds: 180);

  @override
  State<BotonFisicoSpring> createState() => _EstadoBotonFisicoSpring();
}

class _EstadoBotonFisicoSpring extends State<BotonFisicoSpring> {
  bool _presionado = false;

  void _cambiar(bool presionado) {
    if (_presionado == presionado || !mounted) return;
    setState(() => _presionado = presionado);
  }

  @override
  Widget build(BuildContext context) {
    final reducir = appState.accessibilityReduceMotion;
    final escala = reducir || !_presionado ? 1.0 : widget.escalaPresionado;

    Widget contenido = AnimatedScale(
      scale: escala,
      duration: reducir ? Duration.zero : BotonFisicoSpring.duracionRebote,
      curve: _presionado ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    );

    if (widget.onTap != null || widget.onLongPress != null) {
      contenido = Semantics(
        button: true,
        label: widget.etiquetaSemantica,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: ConstrainedBox(
            // Área táctil mínima de 48×48 (Parte 4.1).
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: contenido,
          ),
        ),
      );
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (widget.haptico) HapticFeedback.lightImpact();
        _cambiar(true);
      },
      onPointerUp: (_) => _cambiar(false),
      onPointerCancel: (_) => _cambiar(false),
      child: contenido,
    );
  }
}
