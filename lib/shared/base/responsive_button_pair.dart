import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Dos botones lado a lado que se apilan solos cuando no caben:
/// pantallas de 380 dp o menos, letra mayor a 1,25x, o menos de 300 dp
/// de espacio para el par.
/// El botón [principal] queda arriba al apilar.
class ResponsiveButtonPair extends StatelessWidget {
  const ResponsiveButtonPair({
    super.key,
    required this.principal,
    required this.secundario,
  });

  final Widget principal;
  final Widget secundario;

  static bool debeApilar(BuildContext context, double ancho) {
    final escala = MediaQuery.textScalerOf(context).scale(1);
    final pantalla = MediaQuery.sizeOf(context).width;
    return pantalla <= AppTokens.anchoApilar ||
        escala > AppTokens.escalaApilar ||
        ancho < 300;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.hasBoundedWidth
            ? c.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (debeApilar(context, ancho)) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              principal,
              const SizedBox(height: AppTokens.separacionToques),
              secundario,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: secundario),
            const SizedBox(width: AppTokens.separacionToques),
            Expanded(child: principal),
          ],
        );
      },
    );
  }
}
