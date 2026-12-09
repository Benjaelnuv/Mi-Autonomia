/// Catálogo de voces chilenas pregrabadas masterizadas para cualquier entorno
/// (calle, Metro, micro o interior) y mapa de frases fijas disponibles offline.
class VozPregrabada {
  const VozPregrabada({
    required this.id,
    required this.carpeta,
    required this.nombreCorto,
    required this.etiqueta,
    required this.descripcion,
  });

  final String id;
  final String carpeta;
  final String nombreCorto;
  final String etiqueta;
  final String descripcion;
}

const String kVozCatalinaId = 'pregrabada:catalina_cl';
const String kVozLorenzoId = 'pregrabada:lorenzo_cl';

const List<VozPregrabada> kVocesPregrabadas = [
  VozPregrabada(
    id: kVozCatalinaId,
    carpeta: 'catalina_cl',
    nombreCorto: 'Catalina (Chile)',
    etiqueta: 'Catalina (Chile · Pregrabada)',
    descripcion: 'Voz femenina chilena pregrabada, clara en la calle y sin internet.',
  ),
  VozPregrabada(
    id: kVozLorenzoId,
    carpeta: 'lorenzo_cl',
    nombreCorto: 'Lorenzo (Chile)',
    etiqueta: 'Lorenzo (Chile · Pregrabada)',
    descripcion: 'Voz masculina chilena pregrabada, clara en la calle y sin internet.',
  ),
];

const String kFrasePruebaVozPregrabada =
    'Hola, así suena mi voz natural de Chile. Puedo leerte tus pictogramas, tus tareas y ayudarte cuando lo necesites.';

/// Frase normalizada (en minúsculas) → nombre base del MP3 en `assets/voces/<carpeta>/`.
const Map<String, String> kMapaFrasesPregrabadas = {
  'voy a tomar el metro, línea 1, la roja.': 'picto_metro_l1',
  'voy a tomar el metro, línea 6, la morada.': 'picto_metro_l6',
  'voy a tomar el metro, línea 2, la amarilla.': 'picto_metro_l2',
  'voy a tomar el metro, línea 3, la café.': 'picto_metro_l3',
  'voy a tomar el metro, línea 4, la azul.': 'picto_metro_l4',
  'voy a tomar el metro, línea 4a, la celeste.': 'picto_metro_l4a',
  'voy a tomar el metro, línea 5, la verde.': 'picto_metro_l5',
  'quiero decir a dónde voy.': 'picto_a_donde_voy',
  'voy a tomar la micro.': 'picto_micro_red',
  'necesito cargar mi tarjeta bip.': 'picto_tarjeta_bip',
  'espero la micro en el paradero.': 'picto_paradero_seguro',
  'quiero beber agua fresca.': 'picto_vaso_agua',
  'quiero comer una manzana.': 'picto_manzana',
  'es hora de almorzar. quiero una cazuela.': 'picto_cazuela',
  'no tomo bebidas con azúcar. prefiero agua.': 'picto_sin_bebidas_azucaradas',
  'quiero comer.': 'picto_quiero_comer',
  'voy a lavarme los dientes.': 'picto_lavar_dientes',
  'voy a ducharme.': 'picto_ducharme',
  'voy a comprar en el negocio.': 'picto_comprar_negocio',
  'quiero llamar a mi familia.': 'picto_llamar_familia',
  'tengo sueño. voy a dormir.': 'picto_ir_a_dormir',
  'es la hora de tomar mis remedios.': 'picto_remedios',
  'estoy feliz.': 'picto_estoy_feliz',
  'tengo pena.': 'picto_tengo_pena',
  'necesito ayuda. ¿me puede ayudar, por favor?': 'picto_necesito_ayuda',
  'me duele la cabeza.': 'picto_dolor_cabeza',
  'quiero ir a mi casa. ¿me ayuda a llamar a mi familia?': 'picto_ir_a_casa',
  'esta pantalla me pide dinero o datos raros. necesito ayuda para revisarla.':
      'picto_seguridad_digital',
  'quiero comer una manzana, por favor.': 'comida_manzana',
  'quiero comer una cazuela, por favor.': 'comida_cazuela',
  'quiero comer empanada de pino, por favor.': 'comida_empanada_pino',
  'quiero comer completo italiano, por favor.': 'comida_completo',
  'quiero comer pastel de choclo, por favor.': 'comida_pastel_choclo',
  'quiero comer humitas, por favor.': 'comida_humitas',
  'quiero comer porotos con riendas, por favor.': 'comida_porotos_riendas',
  'quiero comer sopaipillas, por favor.': 'comida_sopaipillas',
  'quiero comer charquicán, por favor.': 'comida_charquican',
  'quiero comer churrasco italiano, por favor.': 'comida_churrasco',
  'quiero comer chorrillana, por favor.': 'comida_chorrillana',
  'quiero comer lomo a lo pobre, por favor.': 'comida_lomo_pobre',
  'quiero comer arroz con pollo, por favor.': 'comida_arroz_pollo',
  'quiero comer tallarines con salsa, por favor.': 'comida_tallarines',
  'quiero comer lentejas, por favor.': 'comida_lentejas',
  'quiero comer puré con vienesa, por favor.': 'comida_pure_vienesa',
  'quiero comer pollo asado con papas fritas, por favor.': 'comida_pollo_papas',
  'quiero comer marraqueta con palta, por favor.': 'comida_marraqueta_palta',
  'quiero comer pan con queso, por favor.': 'comida_pan_queso',
  'quiero comer barros luco, por favor.': 'comida_barros_luco',
  'quiero comer mote con huesillo, por favor.': 'comida_mote_huesillo',
  'quiero comer arroz con leche, por favor.': 'comida_arroz_leche',
  'voy a mi casa.': 'destino_casa',
  'voy a el taller.': 'destino_taller',
  'voy a mi trabajo.': 'destino_trabajo',
  'necesito ayuda, por favor. ¿me puede orientar?': 'sos_ayuda',
  'despertar.': 'tarea_despertar',
  'ducharme.': 'tarea_ducharme',
  'lavarme los dientes.': 'tarea_lavar_dientes',
  'desayunar.': 'tarea_desayunar',
  'colación.': 'tarea_colacion',
  'tomar mis remedios.': 'tarea_remedios',
  'ir al taller.': 'tarea_ir_taller',
  'almorzar.': 'tarea_almorzar',
  'once.': 'tarea_once',
  'ordenar mi pieza.': 'tarea_ordenar_pieza',
  'hacer ejercicio.': 'tarea_ejercicio',
  'comprar en el negocio.': 'tarea_comprar_negocio',
  'llamar a mi familia.': 'tarea_llamar_familia',
  'salir con amigos.': 'tarea_salir_amigos',
  'cenar.': 'tarea_cenar',
  'ir a dormir.': 'tarea_ir_dormir',
  'hola, así suena mi voz natural de chile. puedo leerte tus pictogramas, tus tareas y ayudarte cuando lo necesites.':
      'prueba_voz',
};

bool esVozPregrabada(String? vozId) =>
    vozId != null && vozId.startsWith('pregrabada:');

VozPregrabada? vozPregrabadaPorId(String? vozId) {
  if (vozId == null) return null;
  for (final v in kVocesPregrabadas) {
    if (v.id == vozId) return v;
  }
  return null;
}

/// Si [vozId] corresponde a una voz pregrabada y [textoNormalizado] existe en
/// el catálogo, devuelve la ruta del asset MP3; de lo contrario `null`.
String? resolverAssetPregrabado(String? vozId, String textoNormalizado) {
  final voz = vozPregrabadaPorId(vozId);
  if (voz == null) return null;
  final slug = kMapaFrasesPregrabadas[textoNormalizado.trim().toLowerCase()];
  if (slug == null) return null;
  return 'assets/voces/${voz.carpeta}/$slug.mp3';
}
