import 'dart:async';

import 'package:flutter/material.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../shared/base/no_split_text.dart';

/// Presentación animada (splash): moneda "Mi Autonomía" girando, logos
/// oficiales de la Universidad San Sebastián (Vinculación con el Medio) y de
/// APM (Apertura Para el Mañana), y paso automático al PIN o al inicio a los
/// 2 segundos.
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
                  const _LogosInstitucionales(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogosInstitucionales extends StatelessWidget {
  const _LogosInstitucionales();

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final altoContraste = appState.accessibilityHighContrast;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: altoContraste
                ? (oscuro ? Colors.white : Colors.black)
                : (oscuro ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: altoContraste ? 2 : 1.2,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'Universidad San Sebastián, Vinculación con el Medio',
              image: true,
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 296, maxHeight: 58),
                child: Image.asset(
                  'assets/logos/uss_vcm.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: SizedBox(
                width: 120,
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFE2E8F0),
                ),
              ),
            ),
            Semantics(
              label: 'APM, Apertura Para el Mañana',
              image: true,
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 210, maxHeight: 58),
                child: Image.asset(
                  'assets/logos/apm.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
