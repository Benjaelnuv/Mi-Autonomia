import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Medidas que se adaptan al teléfono: ancho, escala de texto y densidad.
/// Nada de altos o anchos fijos para botones con texto: se usan mínimos.

/// Alto táctil mínimo: 48 dp (56 dp para botones principales).
double altoMinimoTactil(BuildContext context, {bool principal = false}) =>
    principal ? 56 : 48;

/// `true` cuando la escala de texto supera 1,25 (letra grande del sistema o
/// de la app). Con letra grande las filas de botones pasan a columna.
bool textoGrande(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.25;

/// Columnas de una rejilla según el ancho disponible. Con letra grande,
/// siempre 1 columna.
int columnasRejilla(
  BuildContext context, {
  double anchoMinimoCelda = 160,
  double? anchoDisponible,
}) {
  if (textoGrande(context)) return 1;
  final ancho = anchoDisponible ?? MediaQuery.sizeOf(context).width;
  return math.max(1, (ancho / anchoMinimoCelda).floor());
}

/// Factor para íconos y espacios según el ancho (360 dp = 1,0).
/// Acotado entre 0,9 y 1,25 para no deformar en teléfonos chicos ni tablets.
double factorEscala(BuildContext context) {
  final ancho = MediaQuery.sizeOf(context).shortestSide;
  return (ancho / 360).clamp(0.9, 1.25).toDouble();
}

/// Fila de botones que pasa a columna de ancho completo con letra grande
/// o cuando no hay espacio.
class FilaAdaptable extends StatelessWidget {
  const FilaAdaptable({super.key, required this.children, this.espacio = 12});

  final List<Widget> children;
  final double espacio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final anchoMinimo = math.max(300.0, children.length * 124.0);
        final enColumna =
            textoGrande(context) || restricciones.maxWidth < anchoMinimo;
        if (enColumna) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: espacio),
                children[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: espacio),
              Expanded(child: children[i]),
            ],
          ],
        );
      },
    );
  }
}
