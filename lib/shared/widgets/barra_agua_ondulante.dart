import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../base/no_split_text.dart';
import 'contador_animado.dart';

/// Barra de agua "viva": un estanque con una onda sinusoidal (`sin(x + t)`)
/// que sube con efecto de resorte al registrar cada vaso.
///
/// - Escala: de 0 a [maximoVasos]. Una línea marca la meta que eligió la
///   persona ([metaVasos]); con meta 0 la barra solo cuenta vasos.
/// - Al llegar a la meta el líquido cambia a turquesa con brillo dorado y
///   aparece la insignia "¡Meta lograda! 🌟".
/// - "Reducir movimiento": superficie plana y nivel sin rebote.
/// - "Alto contraste": colores sólidos y borde puro de 2 px.
class BarraAguaOndulante extends StatefulWidget {
  const BarraAguaOndulante({
    super.key,
    required this.vasos,
    this.metaVasos = EstadoAplicacion.minWaterGlasses,
    this.maximoVasos = EstadoAplicacion.maxWaterGlasses,
    this.altura = 132,
  });

  final int vasos;
  final int metaVasos;
  final int maximoVasos;
  final double altura;

  static const azulAgua = Color(0xFF0EA5E9);
  static const azulProfundo = Color(0xFF1E66F5);
  static const turquesa = Color(0xFF14B8A6);
  static const dorado = Color(0xFFF5B700);

  @override
  State<BarraAguaOndulante> createState() => _EstadoBarraAguaOndulante();
}

class _EstadoBarraAguaOndulante extends State<BarraAguaOndulante>
    with TickerProviderStateMixin {
  late final AnimationController _onda = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final AnimationController _nivel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late double _desde = _fraccion(widget.vasos);
  late double _hasta = _desde;

  double _fraccion(int vasos) =>
      (vasos / _maximo).clamp(0.0, 1.0).toDouble();

  int get _maximo => widget.metaVasos + 4 > widget.maximoVasos
      ? widget.metaVasos + 4
      : widget.maximoVasos;

  bool get _reducir => appState.accessibilityReduceMotion;

  @override
  void initState() {
    super.initState();
    _nivel.value = 1;
    // Sin bucle infinito en reposo: evita renderizar 120 FPS continuos cuando
    // el usuario solo mira la pantalla. La onda se agita al cambiar los vasos.
    if (!_reducir && widget.vasos > 0) {
      _onda.forward(from: 0);
    }
  }

  void _sincronizarOnda() {
    if (_reducir && _onda.isAnimating) {
      _onda.stop();
    }
  }

  @override
  void didUpdateWidget(BarraAguaOndulante old) {
    super.didUpdateWidget(old);
    _sincronizarOnda();
    if (old.vasos != widget.vasos) {
      _desde = _nivelActual;
      _hasta = _fraccion(widget.vasos);
      if (_reducir) {
        _nivel.value = 1;
      } else {
        _nivel.forward(from: 0);
        _onda.forward(from: 0);
      }
    }
  }

  /// Nivel visible con resorte (`elasticOut` sube un poco y se asienta).
  double get _nivelActual {
    final t = _reducir ? 1.0 : Curves.elasticOut.transform(_nivel.value);
    return _desde + (_hasta - _desde) * t;
  }

  @override
  void dispose() {
    _onda.dispose();
    _nivel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metaLograda = widget.metaVasos > 0 && widget.vasos >= widget.metaVasos;
    final altoContraste = appState.accessibilityHighContrast;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final borde = altoContraste
        ? (oscuro ? Colors.white : Colors.black)
        : (metaLograda ? BarraAguaOndulante.turquesa : BarraAguaOndulante.azulAgua)
              .withValues(alpha: 0.55);
    final litros = widget.vasos * 0.25;

    return Semantics(
      label:
          'Agua de hoy: ${widget.vasos} vasos, ${litros.toStringAsFixed(2)} '
          'litros.${widget.metaVasos > 0 ? ' Meta: ${widget.metaVasos} vasos.' : ''}'
          '${metaLograda ? ' Meta lograda.' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.water_drop_rounded,
                color: metaLograda
                    ? BarraAguaOndulante.turquesa
                    : BarraAguaOndulante.azulProfundo,
                size: 26,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: NoSplitText(
                  widget.metaVasos > 0
                      ? 'Mi meta: ${widget.metaVasos} vasos'
                      : 'Vasos de agua de hoy',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: _reducir
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: CurvedAnimation(
                    parent: anim,
                    curve: Curves.easeOutBack,
                  ),
                  child: child,
                ),
                child: metaLograda
                    ? Container(
                        key: const ValueKey('meta'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: BarraAguaOndulante.dorado,
                          borderRadius: BorderRadius.circular(14),
                          border: altoContraste
                              ? Border.all(color: Colors.black, width: 2)
                              : null,
                        ),
                        child: const NoSplitText(
                          '¡Meta lograda! 🌟',
                          style: TextStyle(
                            color: kInk,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('sin-meta')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RepaintBoundary(
            child: Container(
              height: widget.altura,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: borde, width: 2),
                color: oscuro ? const Color(0xFF0F172A) : const Color(0xFFF0F9FF),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_onda, _nivel]),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: (oscuro ? Colors.black : Colors.white)
                            .withValues(alpha: altoContraste ? 1 : 0.82),
                        borderRadius: BorderRadius.circular(16),
                        border: altoContraste
                            ? Border.all(
                                color: oscuro ? Colors.white : Colors.black,
                                width: 2,
                              )
                            : null,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ContadorAnimado(
                              valor: widget.vasos.toDouble(),
                              formato: (v) => '${v.round()}',
                              estilo: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              widget.vasos == 1 ? ' vaso · ' : ' vasos · ',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            ContadorAnimado(
                              valor: litros,
                              formato: (v) => '${v.toStringAsFixed(2)} L',
                              estilo: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  builder: (context, child) => CustomPaint(
                    painter: _PintorAgua(
                      nivel: _nivelActual,
                      fase: _onda.value * 2 * pi,
                      amplitud: _reducir ? 0 : 6,
                      metaFraccion: widget.metaVasos / _maximo,
                      metaLograda: metaLograda,
                      altoContraste: altoContraste,
                      oscuro: oscuro,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NoSplitText(
                '0 L',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: NoSplitText(
                  widget.metaVasos > 0
                      ? 'Meta: ${widget.metaVasos} vasos de 250 ml'
                      : 'Vasos de 250 ml',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PintorAgua extends CustomPainter {
  _PintorAgua({
    required this.nivel,
    required this.fase,
    required this.amplitud,
    required this.metaFraccion,
    required this.metaLograda,
    required this.altoContraste,
    required this.oscuro,
  });

  final double nivel;
  final double fase;
  final double amplitud;
  final double metaFraccion;
  final bool metaLograda;
  final bool altoContraste;
  final bool oscuro;

  Path _onda(Size size, double desfase, double escala) {
    final superficie = size.height * (1 - nivel.clamp(0.0, 1.08));
    final ruta = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 2) {
      // sin(x + t): la onda avanza con la fase del controlador.
      final y =
          superficie +
          amplitud * escala * sin((x / size.width) * 2 * pi * 1.4 + fase + desfase);
      ruta.lineTo(x, y);
    }
    return ruta
      ..lineTo(size.width, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (nivel > 0) {
      final rect = Offset.zero & size;
      final colorBase = metaLograda
          ? BarraAguaOndulante.turquesa
          : BarraAguaOndulante.azulAgua;

      // Onda trasera, más suave y desfasada: da profundidad.
      canvas.drawPath(
        _onda(size, pi * 0.8, 0.7),
        Paint()..color = colorBase.withValues(alpha: altoContraste ? 0.5 : 0.35),
      );

      final frente = Paint();
      if (altoContraste) {
        // Sin degradados: se leen mal bajo el sol (Parte 4.2).
        frente.color = metaLograda
            ? const Color(0xFF0F766E)
            : BarraAguaOndulante.azulProfundo;
      } else {
        frente.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: metaLograda
              ? const [BarraAguaOndulante.dorado, BarraAguaOndulante.turquesa]
              : const [BarraAguaOndulante.azulAgua, BarraAguaOndulante.azulProfundo],
          stops: metaLograda ? const [0.0, 0.35] : const [0.0, 1.0],
        ).createShader(rect);
      }
      canvas.drawPath(_onda(size, 0, 1), frente);
    }

    // Línea de la meta elegida (no se dibuja con meta 0).
    if (metaFraccion <= 0) return;
    final yMeta = size.height * (1 - metaFraccion);
    final linea = Paint()
      ..color = altoContraste
          ? (oscuro ? Colors.white : Colors.black)
          : (oscuro ? Colors.white70 : const Color(0xFF334155))
      ..strokeWidth = 2;
    for (double x = 6; x < size.width - 6; x += 14) {
      canvas.drawLine(Offset(x, yMeta), Offset(x + 8, yMeta), linea);
    }
  }

  @override
  bool shouldRepaint(_PintorAgua old) =>
      old.nivel != nivel ||
      old.fase != fase ||
      old.amplitud != amplitud ||
      old.metaLograda != metaLograda ||
      old.altoContraste != altoContraste ||
      old.oscuro != oscuro;
}
