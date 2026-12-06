import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_tokens.dart';
import '../widgets/boton_fisico_spring.dart';
import 'no_split_text.dart';

/// Jerarquía visual única y predecible para los botones de la app.
///
/// Todos comparten radio ([AppTokens.radioBoton]), altura mínima táctil
/// SENADIS (`>= 56 dp`), insignia visual en el ícono y rebote físico suave,
/// variando únicamente color y peso visual según su función para mantener una
/// interfaz armoniosa y con vida sin perder coherencia.
enum VarianteBoton {
  /// Acción principal de una pantalla u hoja (relleno sólido del módulo).
  primario,

  /// Acción frecuente o secundaria con identidad de color (tinte suave + borde).
  tonal,

  /// Acción neutra o de retroceso/cancelación (contorno limpio).
  contorno,

  /// Acción destructiva o de alerta/emergencia (rojo reservado).
  peligro,
}

class BotonArmonioso extends StatelessWidget {
  const BotonArmonioso({
    super.key,
    required this.texto,
    required this.alTocar,
    this.icono,
    this.color,
    this.colorTexto,
    this.variante = VarianteBoton.primario,
    this.expandir = true,
    this.compacto = false,
    this.enDialogo = false,
  });

  final String texto;
  final VoidCallback? alTocar;
  final IconData? icono;
  final Color? color;
  final Color? colorTexto;
  final VarianteBoton variante;
  final bool expandir;
  final bool compacto;

  /// Usar `true` dentro de `AlertDialog.actions` u otros contenedores que
  /// midan dimensiones intrínsecas (evita `LayoutBuilder` interno de `NoSplitText`).
  final bool enDialogo;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final altoContraste =
        MediaQuery.highContrastOf(context) ||
        scheme.surface == Colors.black ||
        (esOscuro ? scheme.primary == const Color(0xFF93C5FD) : scheme.primary == const Color(0xFF0D47A1));

    final acento = switch (variante) {
      VarianteBoton.peligro => AppTokens.rojo,
      VarianteBoton.contorno => color ?? scheme.onSurface,
      VarianteBoton.primario || VarianteBoton.tonal => color ?? scheme.primary,
    };

    final double altoMin = compacto
        ? AppTokens.toqueMinimo
        : (variante == VarianteBoton.primario ||
                  variante == VarianteBoton.peligro)
              ? 60
              : AppTokens.toqueMinimo;

    final double tamanoFuente = compacto ? 18 : AppTokens.letraBoton;

    void ejecutar() {
      HapticFeedback.selectionClick();
      alTocar?.call();
    }

    final VoidCallback? callback = alTocar == null ? null : ejecutar;

    final Color fondo;
    final Color primerPlano;
    final Color colorBorde;
    final double anchoBorde;
    final double elevacion;
    final Color fondoInsignia;

    switch (variante) {
      case VarianteBoton.primario:
      case VarianteBoton.peligro:
        fondo = acento;
        primerPlano = colorTexto ?? AppTokens.textoSobre(acento);
        colorBorde = altoContraste
            ? (esOscuro ? Colors.white : Colors.black)
            : acento;
        anchoBorde = altoContraste ? 2 : 0;
        elevacion = altoContraste ? 0 : 2;
        fondoInsignia = primerPlano == AppTokens.tinta
            ? Colors.black.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.20);
      case VarianteBoton.tonal:
        fondo = altoContraste
            ? scheme.surface
            : acento.withValues(alpha: esOscuro ? 0.24 : 0.11);
        primerPlano = colorTexto ??
            (altoContraste
                ? scheme.onSurface
                : (esOscuro ? Colors.white : _asegurarContrasteTinta(acento)));
        colorBorde = altoContraste
            ? (esOscuro ? Colors.white : Colors.black)
            : (esOscuro ? acento.withValues(alpha: 0.75) : acento);
        anchoBorde = 2;
        elevacion = 0;
        fondoInsignia = acento.withValues(alpha: esOscuro ? 0.34 : 0.16);
      case VarianteBoton.contorno:
        fondo = scheme.surface;
        primerPlano = colorTexto ?? scheme.onSurface;
        colorBorde = altoContraste
            ? (esOscuro ? Colors.white : Colors.black)
            : acento;
        anchoBorde = 2;
        elevacion = 0;
        fondoInsignia = acento.withValues(alpha: esOscuro ? 0.22 : 0.10);
    }

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radioBoton),
      side: anchoBorde > 0
          ? BorderSide(color: colorBorde, width: anchoBorde)
          : BorderSide.none,
    );

    final padding = EdgeInsets.symmetric(
      horizontal: compacto ? 14 : 18,
      vertical: compacto ? 10 : 12,
    );

    final contenido = Row(
      mainAxisSize: expandir ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icono != null) ...[
          Container(
            width: compacto ? 32 : 36,
            height: compacto ? 32 : 36,
            decoration: BoxDecoration(
              color: fondoInsignia,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              icono,
              size: compacto ? 21 : 24,
              color: primerPlano,
            ),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: enDialogo
              ? Text(
                  texto,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: tamanoFuente,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: primerPlano,
                  ),
                )
              : NoSplitText(
                  texto,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: tamanoFuente,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: primerPlano,
                  ),
                ),
        ),
      ],
    );

    final Widget boton;
    if (variante == VarianteBoton.primario ||
        variante == VarianteBoton.peligro) {
      boton = FilledButton(
        onPressed: callback,
        style: FilledButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: primerPlano,
          elevation: elevacion,
          shadowColor: acento.withValues(alpha: 0.35),
          minimumSize: Size(expandir ? double.infinity : AppTokens.toqueMinimo, altoMin),
          padding: padding,
          shape: shape,
        ),
        child: contenido,
      );
    } else {
      boton = OutlinedButton(
        onPressed: callback,
        style: OutlinedButton.styleFrom(
          backgroundColor: fondo,
          foregroundColor: primerPlano,
          minimumSize: Size(expandir ? double.infinity : AppTokens.toqueMinimo, altoMin),
          padding: padding,
          side: BorderSide(color: colorBorde, width: anchoBorde),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          ),
        ),
        child: contenido,
      );
    }

    return BotonFisicoSpring(
      haptico: false,
      escalaPresionado: alTocar == null ? 1.0 : 0.96,
      child: boton,
    );
  }

  /// Si un acento claro (como amarillo) se usa sobre blanco en modo tonal,
  /// oscurece el texto para mantener legibilidad ≥ 4,5:1.
  static Color _asegurarContrasteTinta(Color c) {
    if (ThemeData.estimateBrightnessForColor(c) == Brightness.light) {
      return AppTokens.tinta;
    }
    return c;
  }
}
