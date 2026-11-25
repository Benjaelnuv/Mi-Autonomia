import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../../shared/base/no_split_text.dart';
import '../catalogo_pictogramas.dart';

/// Ficha grande de un pictograma: dibujo arriba y nombre abajo sobre una
/// franja de color. Se marca con borde grueso e ícono de parlante cuando es
/// la última que se tocó.
class PictogramaCard extends StatelessWidget {
  const PictogramaCard({
    super.key,
    required this.pictograma,
    required this.onTap,
    this.seleccionado = false,
  });

  final Pictograma pictograma;
  final VoidCallback onTap;
  final bool seleccionado;

  @override
  Widget build(BuildContext context) {
    final p = pictograma;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: '${p.titulo}. ${p.frase}',
      excludeSemantics: true,
      child: Material(
        color: surfaceColor(context),
        elevation: seleccionado ? 6 : 2,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: p.colorContraste,
            width: seleccionado ? 6 : 3,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 120),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SimboloPictograma(pictograma: p, size: 72),
                  ),
                ),
                Container(
                  width: double.infinity,
                  color: p.colorContraste,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (seleccionado) ...[
                        Icon(Icons.volume_up, color: p.colorTexto, size: 24),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: NoSplitText(
                          p.titulo,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            color: p.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dibujo del pictograma: el sprite pixel art si existe; si no, el ícono
/// dentro de un círculo de color. La insignia (ej. "L1") va en la esquina.
class SimboloPictograma extends StatelessWidget {
  const SimboloPictograma({
    super.key,
    required this.pictograma,
    this.size = 72,
  });

  final Pictograma pictograma;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = pictograma;
    final sprite = p.sprite;
    final insignia = p.insignia;

    final dibujo = sprite != null
        ? SpriteDecorativo(sprite, size: size)
        : Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: p.colorContraste,
              shape: BoxShape.circle,
            ),
            child: Icon(p.icono, size: size * 0.6, color: p.colorTexto),
          );

    if (insignia == null) return dibujo;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        dibujo,
        Positioned(
          right: -size * 0.18,
          bottom: -size * 0.06,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.colorContraste, width: 3),
            ),
            child: Text(
              insignia,
              style: TextStyle(
                fontSize: size * 0.24,
                fontWeight: FontWeight.w900,
                color: p.colorContraste,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
