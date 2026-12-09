import 'package:flutter/material.dart';

/// Logo de la app (assets/logo.png).
class LogoAplicacion extends StatelessWidget {
  const LogoAplicacion({super.key, this.size = 120});
  final double size;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/logo.png', width: size, height: size);
}

/// Moneda "Autonomía" en pixel art. Con [animate] gira (sprite de 5 cuadros,
/// de frente → de canto → reverso, de ida y vuelta); si no, muestra el frente.
class SpriteMoneda extends StatefulWidget {
  const SpriteMoneda({
    super.key,
    this.size = 48,
    this.animate = true,
    this.loop = true,
  });
  final double size;
  final bool animate;
  final bool loop;

  @override
  State<SpriteMoneda> createState() => _EstadoSpriteMoneda();
}

class _EstadoSpriteMoneda extends State<SpriteMoneda>
    with SingleTickerProviderStateMixin {
  static const _frames = 15;

  String _path(int i) =>
      'assets/coin/coin_spin_${i.toString().padLeft(2, '0')}.png';

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  int _frameActual = 0;
  bool _precached = false;

  int _calcularFrame() {
    if (!widget.animate) return 0;
    return widget.loop
        ? (_c.value * _frames).floor() % _frames
        : (_c.value * (_frames - 1)).round().clamp(0, _frames - 1);
  }

  void _alAvanzar() {
    final siguiente = _calcularFrame();
    if (siguiente != _frameActual && mounted) {
      setState(() => _frameActual = siguiente);
    }
  }

  @override
  void initState() {
    super.initState();
    _c.addListener(_alAvanzar);
    if (widget.animate) {
      if (widget.loop) {
        _c.repeat();
      } else {
        _c.forward();
      }
    }
  }

  @override
  void didUpdateWidget(SpriteMoneda old) {
    super.didUpdateWidget(old);
    if (widget.animate && !old.animate) {
      if (widget.loop) {
        _c.repeat();
      } else {
        _c.forward(from: 0);
      }
    }
    if (!widget.animate && _c.isAnimating) {
      _c.stop();
      if (_frameActual != 0) setState(() => _frameActual = 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (var i = 0; i < _frames; i++) {
      precacheImage(AssetImage(_path(i)), context);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_alAvanzar);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Image.asset(
          _path(_frameActual),
          fit: BoxFit.contain,
          filterQuality: FilterQuality.none,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

class MarcaInstitucional extends StatelessWidget {
  const MarcaInstitucional({super.key});

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final logoUss = oscuro
        ? 'assets/logos/uss_vcm_dark.png'
        : 'assets/logos/uss_vcm.png';
    final logoApm = oscuro
        ? 'assets/logos/apm_dark.png'
        : 'assets/logos/apm.png';
    final separador = Container(
      width: 1,
      height: 18,
      color: oscuro ? Colors.white24 : const Color(0xFFCBD5E1),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: oscuro
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: oscuro ? Colors.white12 : const Color(0xFFE2E8F0),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Image.asset('assets/logo.png', width: 22, height: 22),
              separador,
              Semantics(
                label: 'Universidad San Sebastián, Vinculación con el Medio',
                image: true,
                excludeSemantics: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 132,
                    maxHeight: 26,
                  ),
                  child: Image.asset(
                    logoUss,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 16,
                color: oscuro ? Colors.white24 : const Color(0xFFCBD5E1),
              ),
              Semantics(
                label: 'APM, Apertura Para el Mañana',
                image: true,
                excludeSemantics: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 84,
                    maxHeight: 24,
                  ),
                  child: Image.asset(
                    logoApm,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// SpriteDecorativo en pixel art (`assets/sprites/name.png`).
class SpriteDecorativo extends StatelessWidget {
  const SpriteDecorativo(this.name, {super.key, this.size = 40});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/sprites/$name.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.none,
  );
}
