import 'package:flutter/material.dart';

/// Colores de un bloque del Inicio: fondo y color del texto encima.
/// Cada par está medido: normal ≥ 4,5:1 y alto contraste ≥ 7:1 (WCAG 2.2).
@immutable
class ColorBloque {
  const ColorBloque(this.fondo, this.texto, this.fondoAltoContraste,
      this.textoAltoContraste);

  final Color fondo;
  final Color texto;
  final Color fondoAltoContraste;
  final Color textoAltoContraste;

  Color fondoPara({required bool altoContraste}) =>
      altoContraste ? fondoAltoContraste : fondo;

  Color textoPara({required bool altoContraste}) =>
      altoContraste ? textoAltoContraste : texto;
}

/// Tokens del sistema de diseño "Mi Autonomía". Todo lo visual sale de aquí:
/// colores, espacios, radios, tamaños táctiles, letra y tiempos.
abstract final class AppTokens {
  // ---------- Colores base ----------
  static const Color tinta = Color(0xFF1B2333); // 14,8:1 sobre fondo
  static const Color tintaSuave = Color(0xFF475569); // 7,6:1 sobre blanco
  static const Color fondo = Color(0xFFF6F8FC);
  static const Color fondoOscuro = Color(0xFF101522);
  static const Color tarjeta = Colors.white;
  static const Color tarjetaOscura = Color(0xFF1C2433);
  static const Color blanco = Colors.white;
  static const Color negro = Color(0xFF0B1220);

  static const Color azul = Color(0xFF1E66F5);
  static const Color verde = Color(0xFF1B7A36);
  static const Color rojo = Color(0xFFB91C1C);
  static const Color amarillo = Color(0xFFFFB300);
  static const Color celeste = Color(0xFF7DD3FC);
  static const Color morado = Color(0xFF6D28D9);

  /// Rojo SOS: solo para "Pedir ayuda" y emergencias.
  static const Color sos = Color(0xFFB91C1C);

  // ---------- Bloques del Inicio (ancla 1 del prompt) ----------
  /// Mis tareas (azul).
  static const ColorBloque bloqueTareas =
      ColorBloque(azul, blanco, Color(0xFF0D47A1), blanco);

  /// Mi dinero (verde).
  static const ColorBloque bloqueDinero =
      ColorBloque(verde, blanco, Color(0xFF14532D), blanco);

  /// Mi salud (rojo).
  static const ColorBloque bloqueSalud =
      ColorBloque(rojo, blanco, Color(0xFF7F1D1D), blanco);

  /// Mi calendario (amarillo, texto oscuro).
  static const ColorBloque bloqueCalendario =
      ColorBloque(amarillo, tinta, amarillo, negro);

  /// Mis pictogramas (celeste, texto oscuro).
  static const ColorBloque bloquePictogramas =
      ColorBloque(celeste, tinta, celeste, negro);

  /// Mi tiempo libre (morado).
  static const ColorBloque bloqueTiempoLibre =
      ColorBloque(morado, blanco, Color(0xFF5B21B6), blanco);

  // ---------- Espacios (múltiplos de 4) ----------
  static const double e4 = 4;
  static const double e8 = 8;
  static const double e12 = 12;
  static const double e16 = 16;
  static const double e20 = 20;
  static const double e24 = 24;
  static const double e32 = 32;

  /// Espacio inferior para que el botón flotante nunca tape contenido.
  static const double espacioBajoFab = 120;

  // ---------- Radios ----------
  static const double radioChico = 12;
  static const double radio = 16;
  static const double radioBoton = 18;
  static const double radioGrande = 24;

  /// Devuelve tinta oscura o blanca con contraste WCAG sobre [fondo].
  static Color textoSobre(Color fondo) =>
      ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark
      ? blanco
      : tinta;

  // ---------- Tamaños táctiles ----------
  /// Mínimo de la app (más que los 48 dp de Material y los 24 px de WCAG 2.5.8).
  static const double toqueMinimo = 56;

  /// Botones principales.
  static const double toqueGrande = 64;

  /// Separación mínima entre dos botones tocables.
  static const double separacionToques = 12;

  // ---------- Letra ----------
  static const double letraCuerpo = 18;
  static const double letraBoton = 20;
  static const double letraTitulo = 24;
  static const double letraTituloGrande = 28;
  static const double alturaLinea = 1.35;

  /// Niveles de tamaño de letra que la persona elige en Ajustes.
  static const List<double> escalasTexto = [1.0, 1.35, 1.75];

  /// Desde este ancho (dp) o esta escala los pares de botones van apilados.
  static const double anchoApilar = 380;
  static const double escalaApilar = 1.25;

  // ---------- Tiempos ----------
  static const Duration rapido = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration antirrebote = Duration(milliseconds: 600);

  /// Devuelve [d] o cero si la persona pidió "Reducir movimiento".
  static Duration movimiento(Duration d, {required bool reducir}) =>
      reducir ? Duration.zero : d;
}
