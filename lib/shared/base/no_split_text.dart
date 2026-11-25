import 'package:flutter/material.dart';

/// Texto que NUNCA corta una palabra por la mitad.
///
/// Flutter solo parte una palabra ("autonomía" → "autono / mía") cuando esa
/// palabra sola no cabe en la línea. Este widget mide cada palabra con la
/// escala de letra real: si alguna no cabe en el ancho disponible, achica
/// la letra lo justo para que entre completa. Las palabras siguen pasando
/// enteras a la línea siguiente como siempre.
class NoSplitText extends StatelessWidget {
  const NoSplitText(
    this.texto, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.escalaMinima = 0.08,
    this.semanticsLabel,
  });

  final String texto;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final double escalaMinima;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final escalador = MediaQuery.textScalerOf(context);
    final tamanoEscaladoBase = escalador.scale(base.fontSize ?? 16);
    final direccion = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, restricciones) {
        var factor = 1.0;
        if (restricciones.hasBoundedWidth && restricciones.maxWidth > 0) {
          final ancho =
              (restricciones.maxWidth - 2.0).clamp(1.0, double.infinity);
          final palabras = texto.split(RegExp(r'\s+'));
          for (final palabra in palabras) {
            if (palabra.isEmpty) continue;
            var intentos = 0;
            while (intentos < 4) {
              final medidor = TextPainter(
                text: TextSpan(
                  text: palabra,
                  style: base.copyWith(fontSize: tamanoEscaladoBase * factor),
                ),
                textDirection: direccion,
                textScaler: TextScaler.noScaling,
                maxLines: 1,
              )..layout();
              final w = medidor.width;
              medidor.dispose();
              if (w <= ancho || w <= 0 || factor <= escalaMinima) break;
              final ajuste = (ancho / w) * 0.96;
              factor = (factor * ajuste).clamp(escalaMinima, 1.0);
              intentos++;
            }
          }
        }
        final reducido = factor < 1.0;
        return Text(
          texto,
          style: reducido
              ? base.copyWith(fontSize: tamanoEscaladoBase * factor)
              : base,
          textScaler: reducido ? TextScaler.noScaling : null,
          textAlign: textAlign,
          maxLines: maxLines,
          softWrap: true,
          overflow:
              maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
          semanticsLabel: semanticsLabel,
        );
      },
    );
  }
}
