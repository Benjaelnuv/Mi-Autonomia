import 'package:flutter/material.dart';

/// Texto que NUNCA corta una palabra por la mitad.
///
/// Flutter solo parte una palabra ("autonomía" → "autono / mía") cuando esa
/// palabra sola no cabe en la línea. Este widget verifica primero con una cota
/// rápida en O(n) sin asignar `TextPainter` (evitando cientos de layouts nativos
/// por frame al scrollear a 120 Hz) y, solo cuando alguna palabra puede superar
/// el ancho disponible, mide únicamente las palabras largas con caché acotado.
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

  static final RegExp _espacios = RegExp(r'\s+');
  static final Map<String, double> _cacheFactor = <String, double>{};
  static const int _maxCache = 256;

  static double _calcularFactor({
    required String texto,
    required TextStyle base,
    required double tamanoEscaladoBase,
    required double ancho,
    required TextDirection direccion,
    required double escalaMinima,
  }) {
    // Cota superior conservadora por carácter (1.10 em cubre incluso fuentes
    // cuadradas monoespaciadas, negritas y mayúsculas anchas). Si la palabra más
    // larga entra con holgura, evitamos 100 % de las asignaciones de TextPainter.
    final palabras = texto.split(_espacios);
    var maxChars = 0;
    for (final p in palabras) {
      if (p.length > maxChars) maxChars = p.length;
    }
    final extraEspaciado = (base.letterSpacing ?? 0.0).clamp(0.0, 4.0);
    final anchoPorCaracter = tamanoEscaladoBase * 1.10 + extraEspaciado;
    if (maxChars == 0 || maxChars * anchoPorCaracter <= ancho) {
      return 1.0;
    }

    final clave =
        '$texto|${tamanoEscaladoBase.toStringAsFixed(1)}|${base.fontWeight?.value ?? 400}|${base.fontFamily ?? ''}|${base.letterSpacing ?? 0}|${ancho.round()}|${direccion.index}';
    final enCache = _cacheFactor[clave];
    if (enCache != null) return enCache;

    var factor = 1.0;
    for (final palabra in palabras) {
      if (palabra.isEmpty) continue;
      // Omite palabras cortas que matemáticamente ya caben con el factor actual.
      if (palabra.length * (tamanoEscaladoBase * factor * 1.10 + extraEspaciado) <=
          ancho) {
        continue;
      }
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

    if (_cacheFactor.length >= _maxCache) {
      _cacheFactor.clear();
    }
    _cacheFactor[clave] = factor;
    return factor;
  }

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
          factor = _calcularFactor(
            texto: texto,
            base: base,
            tamanoEscaladoBase: tamanoEscaladoBase,
            ancho: ancho,
            direccion: direccion,
            escalaMinima: escalaMinima,
          );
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
