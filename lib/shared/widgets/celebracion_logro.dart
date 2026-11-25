import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme.dart';

/// Lluvia de estrellas y confeti (1,5 s) para los grandes logros:
///   1. Cumplir la meta de vasos de agua que eligió la persona.
///   2. Completar todos los pasos de una rutina.
///   3. Alcanzar el dinero de un deseo.
///
/// Se dibuja en el Overlay raíz y no bloquea los toques. Con "Reducir
/// movimiento" se muestra una insignia quieta, sin partículas que caen.
abstract final class CelebracionLogro {
  static const duracion = Duration(milliseconds: 1500);

  /// Llamar ANTES de cerrar la hoja o pantalla actual: el Overlay raíz se
  /// obtiene en el momento y la celebración sigue aunque la hoja se cierre.
  static void mostrar(BuildContext context, {String mensaje = '¡Logro!'}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    mostrarEn(overlay, mensaje: mensaje);
  }

  /// Variante para cuando no hay un `BuildContext` bajo el Overlay (por
  /// ejemplo desde `main.dart`: `navigatorKey.currentState!.overlay!`).
  static void mostrarEn(OverlayState overlay, {String mensaje = '¡Logro!'}) {
    if (!overlay.mounted) return;
    HapticFeedback.mediumImpact();
    late final OverlayEntry entrada;
    entrada = OverlayEntry(
      builder: (_) => _CapaCelebracion(
        mensaje: mensaje,
        reducirMovimiento: appState.accessibilityReduceMotion,
        alTerminar: () {
          if (entrada.mounted) entrada.remove();
        },
      ),
    );
    overlay.insert(entrada);
  }
}

class _CapaCelebracion extends StatefulWidget {
  const _CapaCelebracion({
    required this.mensaje,
    required this.reducirMovimiento,
    required this.alTerminar,
  });

  final String mensaje;
  final bool reducirMovimiento;
  final VoidCallback alTerminar;

  @override
  State<_CapaCelebracion> createState() => _EstadoCapaCelebracion();
}

class _EstadoCapaCelebracion extends State<_CapaCelebracion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: CelebracionLogro.duracion,
  );
  late final List<_Particula> _particulas = _crearParticulas();

  static const _colores = [
    kYellow,
    kGreen,
    kBlue,
    kRed,
    Color(0xFF14B8A6),
    Color(0xFF8B5CF6),
  ];

  List<_Particula> _crearParticulas() {
    final azar = Random();
    return [
      for (var i = 0; i < 46; i++)
        _Particula(
          x: azar.nextDouble(),
          retraso: azar.nextDouble() * 0.35,
          velocidad: 0.75 + azar.nextDouble() * 0.6,
          deriva: (azar.nextDouble() - 0.5) * 0.25,
          giro: (azar.nextDouble() - 0.5) * 10,
          tamano: 9 + azar.nextDouble() * 10,
          color: _colores[i % _colores.length],
          estrella: i % 3 == 0,
        ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.alTerminar);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insignia = Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: kYellow, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🌟', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                widget.mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: kInk,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: widget.reducirMovimiento
            ? insignia
            : AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final t = _c.value;
                  // Entra rápido y se desvanece en el último tercio.
                  final opacidad = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
                  return Opacity(
                    opacity: opacidad.clamp(0.0, 1.0),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _PintorConfeti(_particulas, t),
                          ),
                        ),
                        Transform.scale(
                          scale: Curves.easeOutBack.transform(
                            (t * 3).clamp(0.0, 1.0),
                          ),
                          child: insignia,
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _Particula {
  const _Particula({
    required this.x,
    required this.retraso,
    required this.velocidad,
    required this.deriva,
    required this.giro,
    required this.tamano,
    required this.color,
    required this.estrella,
  });

  final double x;
  final double retraso;
  final double velocidad;
  final double deriva;
  final double giro;
  final double tamano;
  final Color color;
  final bool estrella;
}

class _PintorConfeti extends CustomPainter {
  _PintorConfeti(this.particulas, this.t);

  final List<_Particula> particulas;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint();
    for (final p in particulas) {
      final avance = ((t - p.retraso) / (1 - p.retraso)).clamp(0.0, 1.0);
      if (avance <= 0) continue;
      final dx = (p.x + p.deriva * avance) * size.width;
      final dy = -30 + avance * p.velocidad * (size.height + 60);
      pincel.color = p.color;
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.giro * avance);
      if (p.estrella) {
        canvas.drawPath(_estrella(p.tamano), pincel);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.tamano,
              height: p.tamano * 0.55,
            ),
            const Radius.circular(2),
          ),
          pincel,
        );
      }
      canvas.restore();
    }
  }

  Path _estrella(double tamano) {
    final ruta = Path();
    final externo = tamano * 0.7;
    final interno = externo * 0.45;
    for (var i = 0; i < 10; i++) {
      final radio = i.isEven ? externo : interno;
      final angulo = -pi / 2 + i * pi / 5;
      final punto = Offset(cos(angulo) * radio, sin(angulo) * radio);
      if (i == 0) {
        ruta.moveTo(punto.dx, punto.dy);
      } else {
        ruta.lineTo(punto.dx, punto.dy);
      }
    }
    return ruta..close();
  }

  @override
  bool shouldRepaint(_PintorConfeti old) => old.t != t;
}
