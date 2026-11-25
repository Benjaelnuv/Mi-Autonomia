/// Catálogo de comunas de la Región Metropolitana de Santiago (Chile)
/// compatible con los IDs de documentos en Firestore (`clima/{comunaId}`).
class ComunaSantiago {
  const ComunaSantiago(this.id, this.nombre);

  final String id;
  final String nombre;
}

/// Todas las comunas de la Región Metropolitana ordenadas alfabéticamente.
const List<ComunaSantiago> kComunasSantiago = [
  ComunaSantiago('alhue', 'Alhué'),
  ComunaSantiago('buin', 'Buin'),
  ComunaSantiago('calera_de_tango', 'Calera de Tango'),
  ComunaSantiago('cerrillos', 'Cerrillos'),
  ComunaSantiago('cerro_navia', 'Cerro Navia'),
  ComunaSantiago('colina', 'Colina'),
  ComunaSantiago('conchali', 'Conchalí'),
  ComunaSantiago('curacavi', 'Curacaví'),
  ComunaSantiago('el_bosque', 'El Bosque'),
  ComunaSantiago('el_monte', 'El Monte'),
  ComunaSantiago('estacion_central', 'Estación Central'),
  ComunaSantiago('huechuraba', 'Huechuraba'),
  ComunaSantiago('independencia', 'Independencia'),
  ComunaSantiago('isla_de_maipo', 'Isla de Maipo'),
  ComunaSantiago('la_cisterna', 'La Cisterna'),
  ComunaSantiago('la_florida', 'La Florida'),
  ComunaSantiago('la_granja', 'La Granja'),
  ComunaSantiago('la_pintana', 'La Pintana'),
  ComunaSantiago('la_reina', 'La Reina'),
  ComunaSantiago('lampa', 'Lampa'),
  ComunaSantiago('las_condes', 'Las Condes'),
  ComunaSantiago('lo_barnechea', 'Lo Barnechea'),
  ComunaSantiago('lo_espejo', 'Lo Espejo'),
  ComunaSantiago('lo_prado', 'Lo Prado'),
  ComunaSantiago('macul', 'Macul'),
  ComunaSantiago('maipu', 'Maipú'),
  ComunaSantiago('maria_pinto', 'María Pinto'),
  ComunaSantiago('melipilla', 'Melipilla'),
  ComunaSantiago('nunoa', 'Ñuñoa'),
  ComunaSantiago('padre_hurtado', 'Padre Hurtado'),
  ComunaSantiago('paine', 'Paine'),
  ComunaSantiago('pedro_aguirre_cerda', 'Pedro Aguirre Cerda'),
  ComunaSantiago('penaflor', 'Peñaflor'),
  ComunaSantiago('penalolen', 'Peñalolén'),
  ComunaSantiago('pirque', 'Pirque'),
  ComunaSantiago('providencia', 'Providencia'),
  ComunaSantiago('pudahuel', 'Pudahuel'),
  ComunaSantiago('puente_alto', 'Puente Alto'),
  ComunaSantiago('quilicura', 'Quilicura'),
  ComunaSantiago('quinta_normal', 'Quinta Normal'),
  ComunaSantiago('recoleta', 'Recoleta'),
  ComunaSantiago('renca', 'Renca'),
  ComunaSantiago('san_bernardo', 'San Bernardo'),
  ComunaSantiago('san_joaquin', 'San Joaquín'),
  ComunaSantiago('san_jose_de_maipo', 'San José de Maipo'),
  ComunaSantiago('san_miguel', 'San Miguel'),
  ComunaSantiago('san_pedro', 'San Pedro'),
  ComunaSantiago('san_ramon', 'San Ramón'),
  ComunaSantiago('santiago', 'Santiago'),
  ComunaSantiago('talagante', 'Talagante'),
  ComunaSantiago('tiltil', 'Tiltil'),
  ComunaSantiago('vitacura', 'Vitacura'),
];

/// Normaliza texto en español (minúsculas y sin tildes) para búsquedas.
String normalizarTextoComuna(String s) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñ';
  const sin = 'aaaaeeeeiiiioooouuuun';
  var r = s.toLowerCase().trim();
  for (var i = 0; i < con.length; i++) {
    r = r.replaceAll(con[i], sin[i]);
  }
  return r;
}

/// Devuelve el nombre legible de una comuna a partir de su ID de Firestore.
String nombreComunaPorId(String id) {
  final normalizado = normalizarTextoComuna(id).replaceAll(' ', '_');
  for (final c in kComunasSantiago) {
    if (c.id == normalizado) return c.nombre;
  }
  if (id.trim().isEmpty) return 'Santiago';
  return id
      .replaceAll('_', ' ')
      .split(' ')
      .where((p) => p.isNotEmpty)
      .map((p) => p[0].toUpperCase() + p.substring(1))
      .join(' ');
}

/// Detecta si el usuario mencionó una comuna de Santiago dentro de una frase.
ComunaSantiago? detectarComunaEnTexto(String texto) {
  final limpio = normalizarTextoComuna(texto);
  if (limpio.isEmpty) return null;
  // Ordenar por longitud descendente para preferir "San Bernardo" o "Estación Central"
  // antes que coincidencias más cortas.
  final ordenadas = [...kComunasSantiago]
    ..sort((a, b) => b.nombre.length.compareTo(a.nombre.length));
  for (final c in ordenadas) {
    final nombreNorm = normalizarTextoComuna(c.nombre);
    if (RegExp('(^|\\W)${RegExp.escape(nombreNorm)}(\\W|\$)').hasMatch(limpio)) {
      return c;
    }
  }
  return null;
}

/// Filtra [origen] según el texto de búsqueda sin distinguir tildes ni mayúsculas.
List<ComunaSantiago> filtrarComunas(
  List<ComunaSantiago> origen,
  String busqueda,
) {
  final q = normalizarTextoComuna(busqueda);
  if (q.isEmpty) return origen;
  return [
    for (final c in origen)
      if (normalizarTextoComuna(c.nombre).contains(q) ||
          c.id.contains(q.replaceAll(' ', '_')))
        c,
  ];
}
