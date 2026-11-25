import 'package:flutter/material.dart';

/// Los tres niveles, en orden (estándar SENADIS: menos niveles, nombres que
/// describen el avance y sin metales ni competencia). Cada nivel se
/// distingue por color, cantidad de estrellas y palabra (nunca solo color).
enum Tier {
  primerosPasos('Primeros pasos', 1, Color(0xFF1B7A36), Color(0xFF86EFAC)),
  buenaRacha('Buena racha', 2, Color(0xFF1E66F5), Color(0xFF93C5FD)),
  habitoLogrado('Hábito logrado', 3, Color(0xFF6D28D9), Color(0xFFC4B5FD));

  const Tier(this.palabra, this.estrellas, this.colorClaro, this.colorOscuro);

  final String palabra;
  final int estrellas;

  /// Colores con contraste ≥ 3:1 contra el fondo claro y el oscuro.
  final Color colorClaro;
  final Color colorOscuro;

  /// "Nivel 1", "Nivel 2" o "Nivel 3".
  String get numero => 'Nivel ${index + 1}';

  /// Puntos que suma este nivel (se suman todos los alcanzados).
  int get puntos => index + 1;
}

/// Definición de un logro. [umbrales] tiene 3 valores estrictamente
/// crecientes: Primeros pasos, Buena racha y Hábito logrado.
class Logro {
  const Logro({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.unidadSingular,
    required this.unidadPlural,
    required this.umbrales,
  });

  final String id;
  final String nombre;
  final String descripcion;
  final String unidadSingular;
  final String unidadPlural;
  final List<int> umbrales;
}

// Todos los umbrales son un punto de partida, pendientes de validación del
// equipo. PLACEHOLDER: no hay una fuente oficial para estos números.
//
// Agua: no existe una cifra universal oficial de vasos al día; se usa la
// meta que ya trae la app (EstadoAplicacion.minWaterGlasses).
// Movimiento: la OMS recomienda a los adultos (incluidas personas con
// discapacidad) 150 a 300 minutos semanales de actividad moderada
// (Directrices OMS sobre actividad física, 2020). Este logro cuenta días con
// la tarea de ejercicio hecha, no minutos.
//
// Omitidos (sin un hecho observable limpio en el volcado):
// - "Mi tiempo libre": entretenimiento no registra actividades completadas.
// - "Mi ahorro" (opcional): no hay un evento de ahorro observable sin tocar
//   la lógica de finanzas.
const List<Logro> catalogoLogros = [
  Logro(
    id: 'tomo_agua',
    nombre: 'Tomo agua',
    descripcion: 'Días en que llegaste a tu meta de vasos de agua.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'vaso_a_vaso',
    nombre: 'Vaso a vaso',
    descripcion: 'Vasos de agua que has registrado en total.',
    unidadSingular: 'vaso',
    unidadPlural: 'vasos',
    umbrales: [20, 100, 250], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'remedios',
    nombre: 'Remedios al día',
    descripcion: 'Días en que marcaste todos tus remedios.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'como_bien',
    nombre: 'Como bien',
    descripcion: 'Días en que registraste todas las comidas del día.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'me_muevo',
    nombre: 'Me muevo',
    descripcion: 'Días en que hiciste tu tarea de ejercicio.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'duermo',
    nombre: 'Duermo a mi hora',
    descripcion: 'Días en que marcaste "Ir a dormir".',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'higiene',
    nombre: 'Mi higiene',
    descripcion: 'Días en que te lavaste los dientes o te duchaste.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [3, 14, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'rutina_perfecta',
    nombre: 'Rutina perfecta',
    descripcion: 'Rutinas que completaste con todos sus pasos.',
    unidadSingular: 'rutina',
    unidadPlural: 'rutinas',
    umbrales: [3, 15, 30], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'constancia',
    nombre: 'Constancia',
    descripcion: 'Días en que completaste al menos una tarea.',
    unidadSingular: 'día',
    unidadPlural: 'días',
    umbrales: [5, 20, 40], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'explorador',
    nombre: 'Explorador autónomo',
    descripcion: 'Frases de transporte que armaste con los pictogramas.',
    unidadSingular: 'frase',
    unidadPlural: 'frases',
    umbrales: [3, 25, 50], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'me_comunico',
    nombre: 'Me comunico',
    descripcion: 'Veces que usaste un pictograma para hablar.',
    unidadSingular: 'uso',
    unidadPlural: 'usos',
    umbrales: [5, 50, 100], // UMBRAL EDITABLE
  ),
  Logro(
    id: 'contacto',
    nombre: 'Mantengo el contacto',
    descripcion:
        'Veces que usaste "Llamar a mi familia" o hiciste tu tarea de llamada.',
    unidadSingular: 'vez',
    unidadPlural: 'veces',
    umbrales: [2, 10, 20], // UMBRAL EDITABLE
  ),
];

/// Puntos para llegar a cada nivel general de "Mi nivel" (1 → 3).
const List<int> kUmbralesLiga = [1, 12, 30]; // UMBRAL EDITABLE
