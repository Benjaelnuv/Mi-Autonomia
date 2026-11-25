import 'opciones_pictograma.dart';

// Estaciones del Metro de Santiago, en el sentido indicado por línea.
// Fuente: metro.cl. Verificado el 23-11-2026:
// - Nombres de estaciones: "Plano de Red" (metro.cl/el-viaje/plano-de-red).
// - Extensión Línea 2 (El Bosque, Observatorio, Copa Lo Martínez, Hospital
//   El Pino; en operación desde nov. 2023) y extensión Línea 3 (Ferrocarril,
//   Lo Cruzat, Plaza Quilicura): noticias y presentación corporativa de
//   metro.cl. El "Plano de Red" aún no las incluía.
// Las estaciones de combinación aparecen en cada línea que sirven.
// Nota: el plano asigna cada combinación a una sola línea; su posición en
// las demás líneas sigue la referencia del encargo.

List<OpcionPictograma> _estaciones(String grupo, List<String> nombres) => [
  for (final n in nombres) OpcionPictograma(id: '${grupo}_${_slug(n)}', titulo: n),
];

String _slug(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áà]'), 'a')
    .replaceAll(RegExp('[éè]'), 'e')
    .replaceAll(RegExp('[íì]'), 'i')
    .replaceAll(RegExp('[óò]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u')
    .replaceAll('ñ', 'n')
    .replaceAll(RegExp('[^a-z0-9]+'), '_');

// Línea 1: 27 estaciones.
const _estacionesL1 = <String>[
  'San Pablo',
  'Neptuno',
  'Pajaritos',
  'Las Rejas',
  'Ecuador',
  'San Alberto Hurtado',
  'Universidad de Santiago',
  'Estación Central',
  'Unión Latinoamericana',
  'República',
  'Los Héroes',
  'La Moneda',
  'Universidad de Chile',
  'Santa Lucía',
  'Universidad Católica',
  'Baquedano',
  'Salvador',
  'Manuel Montt',
  'Pedro de Valdivia',
  'Los Leones',
  'Tobalaba',
  'El Golf',
  'Alcántara',
  'Escuela Militar',
  'Manquehue',
  'Hernando de Magallanes',
  'Los Dominicos',
];

// Línea 2: 26 estaciones.
const _estacionesL2 = <String>[
  'Vespucio Norte',
  'Zapadores',
  'Dorsal',
  'Einstein',
  'Cementerios',
  'Cerro Blanco',
  'Patronato',
  'Puente Cal y Canto',
  'Santa Ana',
  'Los Héroes',
  'Toesca',
  'Parque O\'Higgins',
  'Rondizzoni',
  'Franklin',
  'El Llano',
  'San Miguel',
  'Lo Vial',
  'Departamental',
  'Ciudad del Niño',
  'Lo Ovalle',
  'El Parrón',
  'La Cisterna',
  'El Bosque',
  'Observatorio',
  'Copa Lo Martínez',
  'Hospital El Pino',
];

// Línea 3: 21 estaciones.
const _estacionesL3 = <String>[
  'Plaza Quilicura',
  'Lo Cruzat',
  'Ferrocarril',
  'Los Libertadores',
  'Cardenal Caro',
  'Vivaceta',
  'Conchalí',
  'Plaza Chacabuco',
  'Hospitales',
  'Puente Cal y Canto',
  'Plaza de Armas',
  'Universidad de Chile',
  'Parque Almagro',
  'Matta',
  'Irarrázaval',
  'Monseñor Eyzaguirre',
  'Ñuñoa',
  'Chile España',
  'Villa Frei',
  'Plaza Egaña',
  'Fernando Castillo Velasco',
];

// Línea 4: 23 estaciones.
const _estacionesL4 = <String>[
  'Tobalaba',
  'Cristóbal Colón',
  'Francisco Bilbao',
  'Príncipe de Gales',
  'Simón Bolívar',
  'Plaza Egaña',
  'Los Orientales',
  'Grecia',
  'Los Presidentes',
  'Quilín',
  'Las Torres',
  'Macul',
  'Vicuña Mackenna',
  'Vicente Valdés',
  'Rojas Magallanes',
  'Trinidad',
  'San José de la Estrella',
  'Los Quillayes',
  'Elisa Correa',
  'Hospital Sótero del Río',
  'Protectora de la Infancia',
  'Las Mercedes',
  'Plaza de Puente Alto',
];

// Línea 4A: 6 estaciones.
const _estacionesL4a = <String>[
  'La Cisterna',
  'San Ramón',
  'Santa Rosa',
  'La Granja',
  'Santa Julia',
  'Vicuña Mackenna',
];

// Línea 5: 30 estaciones.
const _estacionesL5 = <String>[
  'Plaza de Maipú',
  'Santiago Bueras',
  'Del Sol',
  'Monte Tabor',
  'Las Parcelas',
  'Laguna Sur',
  'Barrancas',
  'Pudahuel',
  'San Pablo',
  'Lo Prado',
  'Blanqueado',
  'Gruta de Lourdes',
  'Quinta Normal',
  'Cumming',
  'Santa Ana',
  'Plaza de Armas',
  'Bellas Artes',
  'Baquedano',
  'Parque Bustamante',
  'Santa Isabel',
  'Irarrázaval',
  'Ñuble',
  'Rodrigo de Araya',
  'Carlos Valdovinos',
  'Camino Agrícola',
  'San Joaquín',
  'Pedrero',
  'Mirador',
  'Bellavista de La Florida',
  'Vicente Valdés',
];

// Línea 6: 10 estaciones.
const _estacionesL6 = <String>[
  'Cerrillos',
  'Lo Valledor',
  'Presidente Pedro Aguirre Cerda',
  'Franklin',
  'Bío Bío',
  'Ñuble',
  'Estadio Nacional',
  'Ñuñoa',
  'Inés de Suárez',
  'Los Leones',
];

/// Grupos de dos niveles. Un pictograma padre abre sus opciones; las
/// opciones arman la frase completa.
final List<GrupoOpciones> gruposOpciones = [
  GrupoOpciones(
    id: 'metro_l1',
    pictogramaPadreId: 'metro_l1',
    titulo: 'Línea 1',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 1.',
    opciones: _estaciones('metro_l1', _estacionesL1),
  ),
  GrupoOpciones(
    id: 'metro_l2',
    pictogramaPadreId: 'metro_l2',
    titulo: 'Línea 2',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 2.',
    opciones: _estaciones('metro_l2', _estacionesL2),
  ),
  GrupoOpciones(
    id: 'metro_l3',
    pictogramaPadreId: 'metro_l3',
    titulo: 'Línea 3',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 3.',
    opciones: _estaciones('metro_l3', _estacionesL3),
  ),
  GrupoOpciones(
    id: 'metro_l4',
    pictogramaPadreId: 'metro_l4',
    titulo: 'Línea 4',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 4.',
    opciones: _estaciones('metro_l4', _estacionesL4),
  ),
  GrupoOpciones(
    id: 'metro_l4a',
    pictogramaPadreId: 'metro_l4a',
    titulo: 'Línea 4A',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 4A.',
    opciones: _estaciones('metro_l4a', _estacionesL4a),
  ),
  GrupoOpciones(
    id: 'metro_l5',
    pictogramaPadreId: 'metro_l5',
    titulo: 'Línea 5',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 5.',
    opciones: _estaciones('metro_l5', _estacionesL5),
  ),
  GrupoOpciones(
    id: 'metro_l6',
    pictogramaPadreId: 'metro_l6',
    titulo: 'Línea 6',
    plantillaFrase: 'Voy a la estación {opcion}, Línea 6.',
    opciones: _estaciones('metro_l6', _estacionesL6),
  ),
  GrupoOpciones(
    id: 'quiero_comer',
    pictogramaPadreId: 'quiero_comer',
    titulo: 'Quiero comer',
    plantillaFrase: 'Quiero comer {opcion}, por favor.',
    // Platos chilenos y comidas comunes de Santiago + frutas.
    opciones: const [
      OpcionPictograma(id: 'quiero_comer_manzana', titulo: 'una manzana'),
      OpcionPictograma(id: 'quiero_comer_cazuela', titulo: 'una cazuela'),
      OpcionPictograma(
        id: 'quiero_comer_empanada_pino',
        titulo: 'empanada de pino',
      ),
      OpcionPictograma(
        id: 'quiero_comer_completo',
        titulo: 'completo italiano',
      ),
      OpcionPictograma(
        id: 'quiero_comer_pastel_choclo',
        titulo: 'pastel de choclo',
      ),
      OpcionPictograma(id: 'quiero_comer_humitas', titulo: 'humitas'),
      OpcionPictograma(
        id: 'quiero_comer_porotos_riendas',
        titulo: 'porotos con riendas',
      ),
      OpcionPictograma(id: 'quiero_comer_sopaipillas', titulo: 'sopaipillas'),
      OpcionPictograma(id: 'quiero_comer_charquican', titulo: 'charquicán'),
      OpcionPictograma(
        id: 'quiero_comer_churrasco',
        titulo: 'churrasco italiano',
      ),
      OpcionPictograma(id: 'quiero_comer_chorrillana', titulo: 'chorrillana'),
      OpcionPictograma(
        id: 'quiero_comer_lomo_pobre',
        titulo: 'lomo a lo pobre',
      ),
      OpcionPictograma(
        id: 'quiero_comer_arroz_pollo',
        titulo: 'arroz con pollo',
      ),
      OpcionPictograma(
        id: 'quiero_comer_tallarines',
        titulo: 'tallarines con salsa',
      ),
      OpcionPictograma(id: 'quiero_comer_lentejas', titulo: 'lentejas'),
      OpcionPictograma(
        id: 'quiero_comer_pure_vienesa',
        titulo: 'puré con vienesa',
      ),
      OpcionPictograma(
        id: 'quiero_comer_pollo_papas',
        titulo: 'pollo asado con papas fritas',
      ),
      OpcionPictograma(
        id: 'quiero_comer_marraqueta_palta',
        titulo: 'marraqueta con palta',
      ),
      OpcionPictograma(
        id: 'quiero_comer_pan_queso',
        titulo: 'pan con queso',
      ),
      OpcionPictograma(
        id: 'quiero_comer_barros_luco',
        titulo: 'Barros Luco',
      ),
      OpcionPictograma(
        id: 'quiero_comer_mote_huesillo',
        titulo: 'mote con huesillo',
      ),
      OpcionPictograma(
        id: 'quiero_comer_arroz_leche',
        titulo: 'arroz con leche',
      ),
    ],
  ),
  GrupoOpciones(
    id: 'a_donde_voy',
    pictogramaPadreId: 'a_donde_voy',
    titulo: '¿A dónde voy?',
    plantillaFrase: 'Voy a {opcion}.',
    opciones: const [
      OpcionPictograma(id: 'a_donde_voy_casa', titulo: 'mi casa'),
      OpcionPictograma(id: 'a_donde_voy_taller', titulo: 'el taller'),
      OpcionPictograma(id: 'a_donde_voy_trabajo', titulo: 'mi trabajo'),
    ],
  ),
];

/// Grupo cuyo padre es [pictogramaId], o `null` si no tiene opciones.
/// Los pictogramas de emergencia nunca tienen grupo.
GrupoOpciones? grupoDePictograma(String pictogramaId) {
  if (kPictogramasEmergencia.contains(pictogramaId)) return null;
  for (final g in gruposOpciones) {
    if (g.pictogramaPadreId == pictogramaId) return g;
  }
  return null;
}
