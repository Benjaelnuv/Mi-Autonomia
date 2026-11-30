import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../base/no_split_text.dart';

/// Abre el Easter Egg retro en Pixel Art (5 toques en la versión en Ajustes).
Future<void> mostrarEasterEggPixelArt(BuildContext context) {
  HapticFeedback.mediumImpact();
  return showDialog<void>(
    context: context,
    builder: (_) => const DialogoEasterEggPixelArt(),
  );
}

/// Animación retro 8-bit en Pixel Art dibujada con `CustomPaint` puro
/// (0 KB de imágenes extra, `RepaintBoundary` aislado y respeta reducir movimiento).
class DialogoEasterEggPixelArt extends StatefulWidget {
  const DialogoEasterEggPixelArt({super.key});

  @override
  State<DialogoEasterEggPixelArt> createState() =>
      _EstadoDialogoEasterEggPixelArt();
}

class _EstadoDialogoEasterEggPixelArt extends State<DialogoEasterEggPixelArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  int _semillaFuegos = 1;

  bool get _reducir => appState.accessibilityReduceMotion;

  @override
  void initState() {
    super.initState();
    if (!_reducir) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _celebrarMas() {
    HapticFeedback.lightImpact();
    setState(() => _semillaFuegos++);
    if (!_reducir) {
      _ctrl.forward(from: 0);
      _ctrl.repeat();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('easter_egg_pixel_art_dialog'),
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFFFACC15), width: 3),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const NoSplitText(
              '★ MODO SECRETO 8-BIT ★',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFFACC15),
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 12),
            RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 190,
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B36),
                    border: Border.all(
                      color: const Color(0xFF38BDF8),
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) => CustomPaint(
                      painter: _PintorEscenaPixelArt(
                        t: _reducir ? 0.25 : _ctrl.value,
                        semilla: _semillaFuegos,
                      ),
                      size: const Size(double.infinity, 190),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const NoSplitText(
              '¡Encontraste el nivel secreto de Mi Autonomía!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            const NoSplitText(
              'Hecho con cariño y accesibilidad en Chile · Edición Pixel Art',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFBAE6FD),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('easter_egg_celebrar_btn'),
              onPressed: _celebrarMas,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFACC15),
                foregroundColor: const Color(0xFF0F172A),
                minimumSize: const Size(double.infinity, 52),
              ),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const NoSplitText(
                '¡Más chispas!',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('easter_egg_cerrar_btn'),
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54, width: 1.5),
                minimumSize: const Size(double.infinity, 48),
              ),
              child: const Text(
                'Cerrar',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dibuja una escena pixel-art 8-bit nítida en grilla de píxeles:
/// cielo estrellado, suelo pixelado, personaje feliz saltando, corazón y fuegos.
class _PintorEscenaPixelArt extends CustomPainter {
  const _PintorEscenaPixelArt({required this.t, required this.semilla});

  final double t;
  final int semilla;

  // Sprite 11x11 de mascota 8-bit feliz (0 = vacío, 1 = celeste, 2 = blanco, 3 = oscuro, 4 = mejilla rosa, 5 = dorado).
  static const List<String> _spriteMascotaA = [
    '..5.....5..',
    '.111111111.',
    '11111111111',
    '11231112311',
    '11331113311',
    '14113331141',
    '.111111111.',
    '1.1155511.1',
    '..1111111..',
    '..11...11..',
    '.33.....33.',
  ];

  static const List<String> _spriteMascotaB = [
    '.5.......5.',
    '.111111111.',
    '11111111111',
    '11231112311',
    '11331113311',
    '14113331141',
    '1.1111111.1',
    '..1155511..',
    '..1111111..',
    '.11.....11.',
    '.33.....33.',
  ];

  // Sprite 7x6 de corazón 8-bit.
  static const List<String> _spriteCorazon = [
    '.RR.RR.',
    'RRRRRRR',
    'RRRRRRR',
    '.RRRRR.',
    '..RRR..',
    '...R...',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = (size.width / 46).floorToDouble().clamp(4.0, 7.0);
    final paint = Paint()..isAntiAlias = false;

    void pixel(double gx, double gy, Color color) {
      paint.color = color;
      canvas.drawRect(Rect.fromLTWH(gx * p, gy * p, p, p), paint);
    }

    final cols = (size.width / p).floor();
    final rows = (size.height / p).floor();
    final sueloY = rows - 4;

    // 1. Suelo pixel-art (pasto verde + tierra).
    for (var x = 0; x < cols; x++) {
      pixel(x.toDouble(), sueloY.toDouble(), x.isEven ? kGreen : const Color(0xFF16A34A));
      for (var y = sueloY + 1; y < rows; y++) {
        pixel(
          x.toDouble(),
          y.toDouble(),
          (x + y).isEven ? const Color(0xFF78350F) : const Color(0xFF92400E),
        );
      }
    }

    // 2. Estrellas parpadeantes en el cielo.
    final estrellas = [
      (4, 3),
      (11, 5),
      (18, 2),
      (28, 4),
      (36, 3),
      (41, 7),
      (7, 9),
      (34, 9),
    ];
    for (var i = 0; i < estrellas.length; i++) {
      final (sx, sy) = estrellas[i];
      if (sx >= cols) continue;
      final brillo = ((t * 4 + i * 0.35) % 1.0) < 0.55;
      pixel(
        sx.toDouble(),
        sy.toDouble(),
        brillo ? const Color(0xFFFDE047) : const Color(0xFF475569),
      );
    }

    // 3. Fuegos artificiales 8-bit (estallido en píxeles de colores).
    final coloresFuego = const [
      Color(0xFFFACC15),
      Color(0xFF38BDF8),
      Color(0xFFF472B6),
      Color(0xFF4ADE80),
      Color(0xFFFB923C),
    ];
    final centros = [
      (cols * 0.22, 6.0, 0.0),
      (cols * 0.78, 7.0, 0.5),
    ];
    for (var f = 0; f < centros.length; f++) {
      final (cx, cy, offset) = centros[f];
      final fase = (t + offset) % 1.0;
      final radio = fase * 5.2;
      final color = coloresFuego[(semilla + f * 2) % coloresFuego.length];
      for (var k = 0; k < 8; k++) {
        final ang = (k * pi) / 4;
        final px = (cx + cos(ang) * radio).roundToDouble();
        final py = (cy + sin(ang) * radio).roundToDouble();
        if (px >= 1 && px < cols - 1 && py >= 1 && py < sueloY - 1) {
          pixel(px, py, color);
        }
      }
    }

    // 4. Mascota 8-bit saltando feliz en el centro.
    final salto = (sin(t * 2 * pi).abs() * 3.0).round();
    final sprite = salto >= 2 ? _spriteMascotaB : _spriteMascotaA;
    final origenX = ((cols - 11) / 2).floor();
    final origenY = sueloY - 11 - salto;

    for (var r = 0; r < sprite.length; r++) {
      final fila = sprite[r];
      for (var c = 0; c < fila.length; c++) {
        final ch = fila[c];
        if (ch == '.') continue;
        final color = switch (ch) {
          '1' => const Color(0xFF38BDF8),
          '2' => Colors.white,
          '3' => const Color(0xFF0F172A),
          '4' => const Color(0xFFF472B6),
          '5' => const Color(0xFFFACC15),
          _ => Colors.transparent,
        };
        pixel((origenX + c).toDouble(), (origenY + r).toDouble(), color);
      }
    }

    // 5. Corazón 8-bit flotando al lado derecho.
    final heartY = sueloY - 10 - (sin((t + 0.25) * 2 * pi).abs() * 2.0).round();
    final heartX = origenX + 13;
    if (heartX + 7 < cols) {
      for (var r = 0; r < _spriteCorazon.length; r++) {
        final fila = _spriteCorazon[r];
        for (var c = 0; c < fila.length; c++) {
          if (fila[c] == 'R') {
            pixel(
              (heartX + c).toDouble(),
              (heartY + r).toDouble(),
              const Color(0xFFEF4444),
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PintorEscenaPixelArt oldDelegate) =>
      oldDelegate.t != t || oldDelegate.semilla != semilla;
}
