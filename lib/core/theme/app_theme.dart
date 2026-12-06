import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Tema único de la app. Claro, oscuro y alto contraste (≥ 7:1).
///
/// - AppBar con título e íconos siempre blancos sobre azul.
/// - Botones de 56 dp mínimo y letra de 20.
/// - En alto contraste: bordes de 2 px y colores sólidos.
abstract final class AppTheme {
  static ThemeData construir({bool oscuro = false, bool altoContraste = false}) {
    final tinta = oscuro ? AppTokens.blanco : AppTokens.tinta;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppTokens.azul,
      primary: altoContraste
          ? (oscuro ? const Color(0xFF93C5FD) : const Color(0xFF0D47A1))
          : AppTokens.azul,
      onPrimary: altoContraste && oscuro ? AppTokens.negro : AppTokens.blanco,
      secondary: AppTokens.amarillo,
      onSecondary: AppTokens.negro,
      error: AppTokens.rojo,
      onError: AppTokens.blanco,
      surface: oscuro
          ? (altoContraste ? AppTokens.negro : AppTokens.tarjetaOscura)
          : AppTokens.tarjeta,
      onSurface: altoContraste ? (oscuro ? Colors.white : Colors.black) : tinta,
      contrastLevel: altoContraste ? 1.0 : 0.0,
      brightness: oscuro ? Brightness.dark : Brightness.light,
    );
    final borde = BorderSide(
      color: oscuro ? Colors.white : Colors.black,
      width: 2,
    );
    final formaBoton = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radioBoton),
      side: altoContraste
          ? borde
          : BorderSide(
              color: oscuro
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
    );
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radio),
      side: altoContraste
          ? borde
          : BorderSide(
              color: oscuro
                  ? const Color(0xFF334155)
                  : const Color(0xFFCBD5E1),
              width: 1.5,
            ),
    );
    const tamanoBoton = Size(AppTokens.toqueMinimo, AppTokens.toqueMinimo);
    const letraBoton = TextStyle(
      fontSize: AppTokens.letraBoton,
      fontWeight: FontWeight.w800,
      height: 1.2,
    );
    const relleno = EdgeInsets.symmetric(
      horizontal: AppTokens.e20,
      vertical: AppTokens.e12,
    );
    final appBarFondo = altoContraste ? const Color(0xFF0D47A1) : AppTokens.azul;

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: oscuro ? Brightness.dark : Brightness.light,
    );
    final textos = base.textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            fontSize: AppTokens.letraCuerpo,
            height: AppTokens.alturaLinea,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            fontSize: AppTokens.letraCuerpo,
            height: AppTokens.alturaLinea,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontSize: AppTokens.letraTitulo,
            fontWeight: FontWeight.w800,
          ),
        );

    return base.copyWith(
      textTheme: textos,
      scaffoldBackgroundColor: oscuro
          ? (altoContraste ? Colors.black : AppTokens.fondoOscuro)
          : (altoContraste ? Colors.white : AppTokens.fondo),
      cardColor: scheme.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: appBarFondo,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          fontSize: AppTokens.letraTitulo,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: altoContraste ? 0 : 1,
        shape: forma,
        margin: const EdgeInsets.symmetric(vertical: AppTokens.e8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: tamanoBoton,
          padding: relleno,
          textStyle: letraBoton,
          elevation: altoContraste ? 0 : 1.5,
          shape: formaBoton,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: tamanoBoton,
          padding: relleno,
          textStyle: letraBoton,
          elevation: altoContraste ? 0 : 1.5,
          shape: formaBoton,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: tamanoBoton,
          padding: relleno,
          textStyle: letraBoton,
          side: altoContraste ? borde : BorderSide(color: scheme.outline, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: tamanoBoton,
          padding: relleno,
          textStyle: letraBoton,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: tamanoBoton,
          iconSize: 30,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        sizeConstraints: const BoxConstraints.tightFor(width: 72, height: 72),
        extendedSizeConstraints: const BoxConstraints(minHeight: 64),
        extendedTextStyle: letraBoton,
        backgroundColor: appBarFondo,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: altoContraste ? borde : BorderSide.none,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: oscuro
            ? const Color(0xFF1E293B)
            : const Color(0xFFF1F5F9),
        selectedColor: oscuro
            ? const Color(0xFF1D4ED8)
            : const Color(0xFFDBEAFE),
        checkmarkColor: oscuro ? Colors.white : const Color(0xFF1D4ED8),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (altoContraste) return borde;
          final seleccionado = states.contains(WidgetState.selected);
          if (seleccionado) {
            return BorderSide(
              color: oscuro ? const Color(0xFF93C5FD) : AppTokens.azul,
              width: 2,
            );
          }
          return BorderSide(
            color: oscuro ? const Color(0xFF475569) : const Color(0xFF94A3B8),
            width: 1.5,
          );
        }),
        labelStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: oscuro ? Colors.white : const Color(0xFF0F172A),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.e12,
          vertical: AppTokens.e8,
        ),
      ),
      switchTheme: SwitchThemeData(
        materialTapTargetSize: MaterialTapTargetSize.padded,
        trackOutlineWidth: WidgetStatePropertyAll(altoContraste ? 2 : 1),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: AppTokens.e12,
        minTileHeight: AppTokens.toqueMinimo,
        textColor: scheme.onSurface,
        iconColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: 16,
          color: oscuro ? Colors.white70 : AppTokens.tintaSuave,
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surface,
        headerBackgroundColor: appBarFondo,
        headerForegroundColor: Colors.white,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          if (states.contains(WidgetState.disabled)) {
            return oscuro ? Colors.white38 : Colors.black38;
          }
          return scheme.onSurface;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return appBarFondo;
          return null;
        }),
        todayForegroundColor: WidgetStatePropertyAll(
          oscuro ? const Color(0xFF93C5FD) : appBarFondo,
        ),
        weekdayStyle: TextStyle(
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: scheme.surface,
        hourMinuteColor: oscuro
            ? const Color(0xFF1E293B)
            : const Color(0xFFDBEAFE),
        hourMinuteTextColor: oscuro ? Colors.white : const Color(0xFF0F172A),
        dialBackgroundColor: oscuro
            ? const Color(0xFF1E293B)
            : const Color(0xFFF1F5F9),
        dialHandColor: appBarFondo,
        dialTextColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return scheme.onSurface;
        }),
        entryModeIconColor: scheme.onSurface,
        helpTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      dividerTheme: altoContraste
          ? DividerThemeData(color: borde.color, thickness: 2)
          : null,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        contentTextStyle: const TextStyle(fontSize: 18, color: Colors.white),
        backgroundColor: altoContraste ? Colors.black : AppTokens.tinta,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.all(AppTokens.e16),
        labelStyle: const TextStyle(fontSize: 18),
        hintStyle: TextStyle(
          fontSize: 18,
          color: oscuro ? Colors.white70 : AppTokens.tintaSuave,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radio),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radio),
          borderSide: altoContraste
              ? borde
              : BorderSide(color: scheme.outline, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radio),
          borderSide: altoContraste
              ? borde.copyWith(width: 3)
              : BorderSide(color: scheme.primary, width: 2.5),
        ),
      ),
    );
  }
}
