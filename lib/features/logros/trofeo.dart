import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/state.dart';
import 'datos_logros.dart';

/// Color del tier según el modo (claro, oscuro o alto contraste).
Color colorDeTier(Tier tier, {required bool oscuro, required bool altoContraste}) {
  if (altoContraste) return oscuro ? Colors.white : Colors.black;
  return oscuro ? tier.colorOscuro : tier.colorClaro;
}

/// Trofeo dibujado (copa, asas, base y estrellas). Sin [tier] = silueta
/// con contorno ("Sin empezar"). El último nivel lleva la copa facetada.
class Trofeo extends StatelessWidget {
  const Trofeo({super.key, required this.tier, this.tamano = 72});

  final Tier? tier;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final alto = appState.accessibilityHighContrast;
    final t = tier;
    final color = t == null
        ? (oscuro ? const Color(0xFF94A3B8) : const Color(0xFF64748B))
        : colorDeTier(t, oscuro: oscuro, altoContraste: alto);
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(tamano),
        painter: PintorTrofeo(
          estrellas: t?.estrellas ?? 0,
          facetado: t == Tier.habitoLogrado,
          relleno: t != null,
          color: color,
          contraste: oscuro ? const Color(0xFF0F172A) : Colors.white,
        ),
      ),
    );
  }
}

class PintorTrofeo extends CustomPainter {
  const PintorTrofeo({
    required this.estrellas,
    required this.facetado,
    required this.relleno,
    required this.color,
    required this.contraste,
  });

  final int estrellas;
  final bool facetado;
  final bool relleno;
  final Color color;
  final Color contraste;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final trazo = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, w * 0.04)
      ..strokeJoin = StrokeJoin.round;
    final pintura = Paint()
      ..color = color
      ..style = relleno ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = trazo.strokeWidth;

    // Copa.
    final copa = Path()
      ..moveTo(w * 0.25, h * 0.18)
      ..lineTo(w * 0.75, h * 0.18)
      ..quadraticBezierTo(w * 0.75, h * 0.58, w * 0.5, h * 0.62)
      ..quadraticBezierTo(w * 0.25, h * 0.58, w * 0.25, h * 0.18)
      ..close();
    canvas.drawPath(copa, pintura);

    // Asas.
    canvas.drawArc(
      Rect.fromLTWH(w * 0.1, h * 0.22, w * 0.22, h * 0.22),
      math.pi / 2,
      math.pi,
      false,
      trazo,
    );
    canvas.drawArc(
      Rect.fromLTWH(w * 0.68, h * 0.22, w * 0.22, h * 0.22),
      -math.pi / 2,
      math.pi,
      false,
      trazo,
    );

    // Pie y base.
    canvas.drawRect(Rect.fromLTWH(w * 0.45, h * 0.62, w * 0.1, h * 0.12), pintura);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.28, h * 0.74, w * 0.44, h * 0.1),
        Radius.circular(w * 0.03),
      ),
      pintura,
    );

    // Facetas del diamante: líneas de contraste sobre la copa.
    if (facetado) {
      final linea = Paint()
        ..color = contraste
        ..strokeWidth = math.max(1.5, w * 0.025);
      canvas
        ..drawLine(Offset(w * 0.25, h * 0.18), Offset(w * 0.5, h * 0.6), linea)
        ..drawLine(Offset(w * 0.75, h * 0.18), Offset(w * 0.5, h * 0.6), linea)
        ..drawLine(Offset(w * 0.5, h * 0.18), Offset(w * 0.5, h * 0.6), linea);
    }

    // Estrellas bajo la base (cantidad = tier).
    if (estrellas > 0) {
      final radio = w * 0.06;
      final ancho = estrellas * radio * 2.4;
      final y = h * 0.93;
      for (var i = 0; i < estrellas; i++) {
        final x = w / 2 - ancho / 2 + radio * 1.2 + i * radio * 2.4;
        canvas.drawPath(_estrella(Offset(x, y), radio), Paint()..color = color);
      }
    }
  }

  Path _estrella(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final radio = i.isEven ? r : r * 0.45;
      final ang = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(c.dx + radio * math.cos(ang), c.dy + radio * math.sin(ang));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(PintorTrofeo old) =>
      old.estrellas != estrellas ||
      old.facetado != facetado ||
      old.relleno != relleno ||
      old.color != color ||
      old.contraste != contraste;
}
