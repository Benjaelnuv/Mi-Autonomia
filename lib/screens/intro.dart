import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../shared/base/no_split_text.dart';
import '../shared/widgets/coin_flip_widget.dart' show svgCaraAPM, svgCaraUSS;

/// Presentación animada (splash): moneda "Mi Autonomía" girando, sellos de
/// la Universidad San Sebastián (USS) y de APM, y paso automático al PIN o
/// al inicio a los 2 segundos.
///
/// Con "Reducir movimiento" la moneda queda quieta y no hay fundido.
class PantallaPresentacion extends StatefulWidget {
  const PantallaPresentacion({super.key, required this.onFinished});
  final VoidCallback onFinished;

  static const duracion = Duration(seconds: 2);

  @override
  State<PantallaPresentacion> createState() => _EstadoPantallaPresentacion();
}

class _EstadoPantallaPresentacion extends State<PantallaPresentacion>
    with SingleTickerProviderStateMixin {
  late final bool _reducir = appState.accessibilityReduceMotion;
  late final AnimationController _content = AnimationController(
    vsync: this,
    duration: _reducir ? Duration.zero : const Duration(milliseconds: 700),
  )..forward();
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _finishTimer = Timer(PantallaPresentacion.duracion, () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aparicion = CurvedAnimation(parent: _content, curve: Curves.easeOut);
    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _reducir ? const AlwaysStoppedAnimation(1.0) : aparicion,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Moneda 3D giratoria (sprite de 15 cuadros en assets/coin/).
                  SpriteMoneda(size: 156, animate: !_reducir, loop: true),
                  const SizedBox(height: 14),
                  const NoSplitText(
                    'Mi Autonomía',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: kBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const NoSplitText(
                    'Apertura para el mañana',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17),
                  ),
                  const SizedBox(height: 26),
                  const Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      _Sello(
                        svg: svgCaraUSS,
                        nombre: 'Universidad\nSan Sebastián',
                      ),
                      Text(
                        '×',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: kBlue,
                        ),
                      ),
                      _Sello(svg: svgCaraAPM, nombre: 'APM'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sello extends StatelessWidget {
  const _Sello({required this.svg, required this.nombre});

  final String svg;
  final String nombre;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: nombre.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Column(
          children: [
            SvgPicture.string(svg, width: 76, height: 76),
            const SizedBox(height: 6),
            NoSplitText(
              nombre,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
