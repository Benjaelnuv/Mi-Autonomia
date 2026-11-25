import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Grupos del catálogo. Cada uno tiene su color e ícono para el filtro.
enum CategoriaPictograma {
  transporte('Transporte', Icons.directions_bus, kBlue),
  comida('Comida', Icons.restaurant, kGreen),
  rutina('Rutina', Icons.wb_sunny, kYellow),
  emocionSalud('Emoción y salud', Icons.favorite, kRed);

  const CategoriaPictograma(this.titulo, this.icono, this.color);

  final String titulo;
  final IconData icono;
  final Color color;
}

/// Un pictograma del comunicador: lo que se ve en la ficha y lo que se lee
/// en voz alta al tocarla.
class Pictograma {
  const Pictograma({
    required this.id,
    required this.titulo,
    required this.categoria,
    required this.icono,
    required this.colorContraste,
    required this.frase,
    this.sprite,
    this.insignia,
  });

  final String id;

  /// Nombre corto que aparece en la ficha.
  final String titulo;
  final CategoriaPictograma categoria;

  /// Se usa cuando no hay sprite pixel art para este pictograma.
  final IconData icono;

  /// Nombre del sprite en `assets/sprites/<sprite>.png`. Tiene prioridad
  /// sobre [icono] porque los dibujos se entienden mejor.
  final String? sprite;

  /// Texto corto sobre el dibujo, por ejemplo "L1" para la línea del Metro.
  final String? insignia;

  /// Color de fondo de la ficha y del símbolo.
  final Color colorContraste;

  /// Frase que se lee en voz alta y se muestra grande en pantalla.
  final String frase;

  /// Texto blanco sobre colores oscuros y casi negro sobre colores claros
  /// (por ejemplo el amarillo), para que siempre se lea bien.
  Color get colorTexto =>
      ThemeData.estimateBrightnessForColor(colorContraste) == Brightness.dark
      ? Colors.white
      : kInk;
}

// Colores propios de Santiago.
const _metroLinea1 = Color(0xFFD32F2F); // Línea 1: roja
const _metroLinea6 = Color(0xFF7B1FA2); // Línea 6: morada
const _metroLinea2 = Color(0xFFFFB300); // Línea 2: amarilla
const _metroLinea3 = Color(0xFF6D4C41); // Línea 3: café
const _metroLinea4 = Color(0xFF0D47A1); // Línea 4: azul
const _metroLinea4a = Color(0xFF0277BD); // Línea 4A: celeste
const _metroLinea5 = Color(0xFF2E7D32); // Línea 5: verde
const _microRed = Color(0xFFC62828);
const _tarjetaBip = Color(0xFF1565C0);
const _verdeOscuro = Color(0xFF1B7F3A);

/// Pictogramas para moverse por Providencia y para la vida diaria.
const catalogoPictogramas = <Pictograma>[
  // ------------------------------------------------------------ Transporte
  Pictograma(
    id: 'metro_l1',
    titulo: 'Metro Línea 1',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L1',
    colorContraste: _metroLinea1,
    frase: 'Voy a tomar el Metro, Línea 1, la roja.',
  ),
  Pictograma(
    id: 'metro_l6',
    titulo: 'Metro Línea 6',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L6',
    colorContraste: _metroLinea6,
    frase: 'Voy a tomar el Metro, Línea 6, la morada.',
  ),
  Pictograma(
    id: 'metro_l2',
    titulo: 'Metro Línea 2',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L2',
    colorContraste: _metroLinea2,
    frase: 'Voy a tomar el Metro, Línea 2, la amarilla.',
  ),
  Pictograma(
    id: 'metro_l3',
    titulo: 'Metro Línea 3',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L3',
    colorContraste: _metroLinea3,
    frase: 'Voy a tomar el Metro, Línea 3, la café.',
  ),
  Pictograma(
    id: 'metro_l4',
    titulo: 'Metro Línea 4',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L4',
    colorContraste: _metroLinea4,
    frase: 'Voy a tomar el Metro, Línea 4, la azul.',
  ),
  Pictograma(
    id: 'metro_l4a',
    titulo: 'Metro Línea 4A',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L4A',
    colorContraste: _metroLinea4a,
    frase: 'Voy a tomar el Metro, Línea 4A, la celeste.',
  ),
  Pictograma(
    id: 'metro_l5',
    titulo: 'Metro Línea 5',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.subway,
    insignia: 'L5',
    colorContraste: _metroLinea5,
    frase: 'Voy a tomar el Metro, Línea 5, la verde.',
  ),
  Pictograma(
    id: 'a_donde_voy',
    titulo: '¿A dónde voy?',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.signpost,
    colorContraste: kBlue,
    frase: 'Quiero decir a dónde voy.',
  ),
  Pictograma(
    id: 'micro_red',
    titulo: 'Micro Red',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.directions_bus,
    colorContraste: _microRed,
    frase: 'Voy a tomar la micro.',
  ),
  Pictograma(
    id: 'tarjeta_bip',
    titulo: 'Tarjeta Bip',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.credit_card,
    colorContraste: _tarjetaBip,
    frase: 'Necesito cargar mi tarjeta Bip.',
  ),
  Pictograma(
    id: 'paradero_seguro',
    titulo: 'Paradero seguro',
    categoria: CategoriaPictograma.transporte,
    icono: Icons.place,
    colorContraste: kBlue,
    frase: 'Espero la micro en el paradero.',
  ),

  // ---------------------------------------------------------------- Comida
  Pictograma(
    id: 'vaso_agua',
    titulo: 'Vaso de agua',
    categoria: CategoriaPictograma.comida,
    icono: Icons.local_drink,
    colorContraste: kBlue,
    frase: 'Quiero beber agua fresca.',
  ),
  Pictograma(
    id: 'manzana',
    titulo: 'Manzana',
    categoria: CategoriaPictograma.comida,
    icono: Icons.apple,
    colorContraste: kGreen,
    frase: 'Quiero comer una manzana.',
  ),
  Pictograma(
    id: 'cazuela',
    titulo: 'Cazuela',
    categoria: CategoriaPictograma.comida,
    icono: Icons.soup_kitchen,
    sprite: 'almuerzo',
    colorContraste: _verdeOscuro,
    frase: 'Es hora de almorzar. Quiero una cazuela.',
  ),
  Pictograma(
    id: 'sin_bebidas_azucaradas',
    titulo: 'Sin bebidas con azúcar',
    categoria: CategoriaPictograma.comida,
    icono: Icons.no_drinks,
    colorContraste: kRed,
    frase: 'No tomo bebidas con azúcar. Prefiero agua.',
  ),
  Pictograma(
    id: 'quiero_comer',
    titulo: 'Quiero comer…',
    categoria: CategoriaPictograma.comida,
    icono: Icons.restaurant,
    colorContraste: _verdeOscuro,
    frase: 'Quiero comer.',
  ),

  // ---------------------------------------------------------------- Rutina
  Pictograma(
    id: 'lavar_dientes',
    titulo: 'Lavarme los dientes',
    categoria: CategoriaPictograma.rutina,
    icono: Icons.clean_hands,
    sprite: 'dientes',
    colorContraste: kYellow,
    frase: 'Voy a lavarme los dientes.',
  ),
  Pictograma(
    id: 'ducharme',
    titulo: 'Ducharme',
    categoria: CategoriaPictograma.rutina,
    icono: Icons.shower,
    sprite: 'ducha',
    colorContraste: kYellow,
    frase: 'Voy a ducharme.',
  ),
  Pictograma(
    id: 'comprar_negocio',
    titulo: 'Comprar en el negocio',
    categoria: CategoriaPictograma.rutina,
    icono: Icons.storefront,
    sprite: 'alcancia',
    colorContraste: kYellow,
    frase: 'Voy a comprar en el negocio.',
  ),
  Pictograma(
    id: 'llamar_familia',
    titulo: 'Llamar a mi familia',
    categoria: CategoriaPictograma.rutina,
    icono: Icons.phone,
    sprite: 'llamada',
    colorContraste: kYellow,
    frase: 'Quiero llamar a mi familia.',
  ),
  Pictograma(
    id: 'ir_a_dormir',
    titulo: 'Ir a dormir',
    categoria: CategoriaPictograma.rutina,
    icono: Icons.bedtime,
    sprite: 'dormir',
    colorContraste: kYellow,
    frase: 'Tengo sueño. Voy a dormir.',
  ),

  // ------------------------------------------------------- Emoción y salud
  Pictograma(
    id: 'remedios',
    titulo: 'Remedios con horario',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.medication,
    sprite: 'remedios',
    colorContraste: kRed,
    frase: 'Es la hora de tomar mis remedios.',
  ),
  Pictograma(
    id: 'estoy_feliz',
    titulo: 'Estoy feliz',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.sentiment_very_satisfied,
    colorContraste: kYellow,
    frase: 'Estoy feliz.',
  ),
  Pictograma(
    id: 'tengo_pena',
    titulo: 'Tengo pena',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.sentiment_dissatisfied,
    colorContraste: kBlue,
    frase: 'Tengo pena.',
  ),
  Pictograma(
    id: 'necesito_ayuda',
    titulo: 'Necesito ayuda',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.front_hand,
    colorContraste: kRed,
    frase: 'Necesito ayuda. ¿Me puede ayudar, por favor?',
  ),
  Pictograma(
    id: 'dolor_cabeza',
    titulo: 'Me duele la cabeza',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.sick,
    colorContraste: kRed,
    frase: 'Me duele la cabeza.',
  ),
  Pictograma(
    id: 'ir_a_casa',
    titulo: 'Quiero ir a casa',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.home,
    colorContraste: kBlue,
    frase: 'Quiero ir a mi casa. ¿Me ayuda a llamar a mi familia?',
  ),
  Pictograma(
    id: 'seguridad_digital',
    titulo: 'App sospechosa',
    categoria: CategoriaPictograma.emocionSalud,
    icono: Icons.security,
    colorContraste: kRed,
    frase: 'Esta pantalla me pide dinero o datos raros. Necesito ayuda para revisarla.',
  ),
];

/// Pictogramas de una categoría, o todos si [categoria] es `null`.
List<Pictograma> pictogramasDe(CategoriaPictograma? categoria) =>
    categoria == null
    ? catalogoPictogramas
    : catalogoPictogramas.where((p) => p.categoria == categoria).toList();
