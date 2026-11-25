import 'package:flutter/material.dart';

import '../../core/state.dart';

/// Número que "corre" desde su valor anterior hasta el nuevo (odómetro) en
/// vez de cambiar de golpe. Con "Reducir movimiento" cambia al instante.
///
/// Ejemplos:
/// ```dart
/// ContadorAnimado(valor: appState.saldoBilletera, formato: money)
/// ContadorAnimado(valor: vasos.toDouble(), formato: (v) => '${v.round()}')
/// ```
class ContadorAnimado extends StatelessWidget {
  const ContadorAnimado({
    super.key,
    required this.valor,
    required this.formato,
    this.estilo,
    this.duracion = const Duration(milliseconds: 750),
    this.alineacion = TextAlign.start,
    this.maxLineas = 1,
  });

  final double valor;
  final String Function(double valor) formato;
  final TextStyle? estilo;
  final Duration duracion;
  final TextAlign alineacion;
  final int maxLineas;

  @override
  Widget build(BuildContext context) {
    final reducir = appState.accessibilityReduceMotion;
    final destino = valor.isFinite ? valor : 0.0;
    return Semantics(
      // TalkBack lee el valor final, no cada número intermedio.
      label: formato(destino),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        // Sin `begin`: la primera vez muestra el valor directo y luego anima
        // desde el valor visible hasta cada nuevo valor.
        tween: Tween<double>(end: destino),
        duration: reducir ? Duration.zero : duracion,
        curve: Curves.easeOutCubic,
        builder: (context, actual, _) => Text(
          formato(actual),
          style: estilo,
          textAlign: alineacion,
          maxLines: maxLineas,
          overflow: TextOverflow.visible,
          softWrap: maxLineas > 1,
        ),
      ),
    );
  }
}
