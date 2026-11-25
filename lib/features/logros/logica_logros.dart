import 'dart:convert';

import 'datos_logros.dart';

/// Lógica pura de logros: tiers, liga, textos y registro de hechos.
/// Los hechos solo se agregan; progreso y tier se derivan de ellos, así que
/// nunca bajan.

/// Tier alcanzado con [valor], o `null` si aún no llega al primero.
Tier? tierDesdeProgreso(List<int> umbrales, int valor) {
  Tier? alcanzado;
  for (var i = 0; i < umbrales.length && i < Tier.values.length; i++) {
    if (valor >= umbrales[i]) alcanzado = Tier.values[i];
  }
  return alcanzado;
}

/// Liga global según los puntos acumulados.
Tier? ligaDesdePuntos(int puntos) => tierDesdeProgreso(kUmbralesLiga, puntos);

/// Puntos de un logro: suma de los tiers ya alcanzados (Hábito logrado = 1 + 2 + 3).
int puntosDeTier(Tier? tier) =>
    tier == null ? 0 : [for (final t in Tier.values) if (t.index <= tier.index) t.puntos].fold(0, (a, b) => a + b);

int puntosTotales(Map<String, int> valores) => catalogoLogros.fold(
  0,
  (suma, l) => suma + puntosDeTier(tierDesdeProgreso(l.umbrales, valores[l.id] ?? 0)),
);

/// Siguiente nivel (o `null` si ya está en el último).
Tier? siguienteTier(Tier? actual) => actual == null
    ? Tier.values.first
    : (actual == Tier.values.last ? null : Tier.values[actual.index + 1]);

/// "12 de 14 días para Buena racha" o "Completado".
String textoProgreso(Logro logro, int valor) {
  final actual = tierDesdeProgreso(logro.umbrales, valor);
  final siguiente = siguienteTier(actual);
  if (siguiente == null) return 'Completado';
  final meta = logro.umbrales[siguiente.index];
  final unidad = meta == 1 ? logro.unidadSingular : logro.unidadPlural;
  return '$valor de $meta $unidad para ${siguiente.palabra}';
}

/// Avance 0..1 hacia el siguiente tier (1 si está completo).
double fraccionProgreso(List<int> umbrales, int valor) {
  final actual = tierDesdeProgreso(umbrales, valor);
  final siguiente = siguienteTier(actual);
  if (siguiente == null) return 1;
  final desde = actual == null ? 0 : umbrales[actual.index];
  final hasta = umbrales[siguiente.index];
  return ((valor - desde) / (hasta - desde)).clamp(0.0, 1.0);
}

/// "Estás en Buena racha. Tienes 12 puntos. Te faltan 18 para Hábito logrado."
String resumenLiga(int puntos) {
  final liga = ligaDesdePuntos(puntos);
  final siguiente = siguienteTier(liga);
  final p = puntos == 1 ? 'punto' : 'puntos';
  final inicio = liga == null
      ? 'Aún no empiezas. Tienes $puntos $p.'
      : 'Estás en ${liga.palabra}. Tienes $puntos $p.';
  if (siguiente == null) return '$inicio Llegaste al nivel más alto.';
  final faltan = kUmbralesLiga[siguiente.index] - puntos;
  return '$inicio Te faltan $faltan para ${siguiente.palabra}.';
}

/// Frase al subir de tier, en tono adulto.
String fraseFelicitacion(Logro logro, Tier tier) =>
    'Llegaste a ${tier.palabra} en ${logro.nombre}. Sigue así.';

/// Lo que se observa en un momento del día (se arma desde appState).
class InstantaneaDia {
  const InstantaneaDia({
    required this.vasos,
    required this.metaVasos,
    required this.comidasCompletas,
    required this.tareas,
    required this.rutinasExitosas,
  });

  final int vasos;
  final int metaVasos;
  final bool comidasCompletas;
  final List<({String titulo, String? sprite, bool hecha})> tareas;

  /// Ids de las rutinas completadas hoy.
  final List<String> rutinasExitosas;
}

bool _es(({String titulo, String? sprite, bool hecha}) t, Set<String> sprites, List<String> palabras) {
  final titulo = t.titulo.toLowerCase();
  return sprites.contains(t.sprite) || palabras.any(titulo.contains);
}

/// Hechos registrados. Solo crecen: días (conjuntos), vasos por día
/// (máximo visto), rutinas (id@día) y contadores de eventos.
class RegistroLogros {
  RegistroLogros();

  final Map<String, Set<String>> dias = {};
  final Map<String, int> vasosPorDia = {};
  final Set<String> rutinas = {};
  final Map<String, int> eventos = {};

  /// Último tier celebrado por logro (índice), para avisar una sola vez.
  final Map<String, int> celebrado = {};

  void _marcarDia(String tipo, String dia) => (dias[tipo] ??= {}).add(dia);

  /// Registra lo observado hoy. Devuelve `true` si agregó algo.
  bool registrarDia(String dia, InstantaneaDia s) {
    final antes = jsonEncode(toJson());
    if (s.metaVasos > 0 && s.vasos >= s.metaVasos) _marcarDia('agua', dia);
    if (s.vasos > (vasosPorDia[dia] ?? 0)) vasosPorDia[dia] = s.vasos;
    if (s.comidasCompletas) _marcarDia('comida', dia);

    final remedios = s.tareas.where((t) => _es(t, {'remedios'}, ['remedio', 'medicamento', 'pastilla'])).toList();
    if (remedios.isNotEmpty && remedios.every((t) => t.hecha)) _marcarDia('remedios', dia);

    final hechas = s.tareas.where((t) => t.hecha).toList();
    if (hechas.isNotEmpty) _marcarDia('constancia', dia);
    if (hechas.any((t) => _es(t, {'ejercicio'}, ['ejercicio']))) _marcarDia('movimiento', dia);
    if (hechas.any((t) => _es(t, {'dormir'}, ['dormir']))) _marcarDia('sueno', dia);
    if (hechas.any((t) => _es(t, {'dientes', 'ducha'}, ['dientes', 'duch']))) _marcarDia('higiene', dia);
    if (hechas.any((t) => _es(t, {'llamada'}, ['llamar', 'llamada']))) _marcarDia('llamada', dia);

    for (final id in s.rutinasExitosas) {
      rutinas.add('$id@$dia');
    }
    return jsonEncode(toJson()) != antes;
  }

  void registrarEvento(String tipo) => eventos[tipo] = (eventos[tipo] ?? 0) + 1;

  int _n(String tipo) => dias[tipo]?.length ?? 0;

  /// Valor de cada logro (siempre derivado de los hechos).
  Map<String, int> valores() => {
    'tomo_agua': _n('agua'),
    'vaso_a_vaso': vasosPorDia.values.fold(0, (a, b) => a + b),
    'remedios': _n('remedios'),
    'como_bien': _n('comida'),
    'me_muevo': _n('movimiento'),
    'duermo': _n('sueno'),
    'higiene': _n('higiene'),
    'rutina_perfecta': rutinas.length,
    'constancia': _n('constancia'),
    'explorador': eventos['frase_transporte'] ?? 0,
    'me_comunico': eventos['pictograma'] ?? 0,
    'contacto': (eventos['llamar_familia'] ?? 0) + _n('llamada'),
  };

  /// Logros que subieron de tier desde el último aviso. Un solo aviso por
  /// logro, con el tier más alto. Marca como celebrado.
  List<(Logro, Tier)> tomarAvisos() {
    final v = valores();
    final avisos = <(Logro, Tier)>[];
    for (final l in catalogoLogros) {
      final t = tierDesdeProgreso(l.umbrales, v[l.id] ?? 0);
      if (t != null && t.index > (celebrado[l.id] ?? -1)) {
        avisos.add((l, t));
        celebrado[l.id] = t.index;
      }
    }
    return avisos;
  }

  Map<String, dynamic> toJson() => {
    'dias': {for (final e in dias.entries) e.key: (e.value.toList()..sort())},
    'vasos': vasosPorDia,
    'rutinas': rutinas.toList()..sort(),
    'eventos': eventos,
    'celebrado': celebrado,
  };

  /// Lee el JSON guardado. Lo dañado se ignora (se parte de cero).
  static RegistroLogros desdeJson(String? crudo) {
    final r = RegistroLogros();
    if (crudo == null) return r;
    try {
      final j = jsonDecode(crudo);
      if (j is! Map) return r;
      final d = j['dias'];
      if (d is Map) {
        for (final e in d.entries) {
          if (e.value is List) r.dias[e.key.toString()] = {for (final x in e.value as List) x.toString()};
        }
      }
      final v = j['vasos'];
      if (v is Map) {
        for (final e in v.entries) {
          if (e.value is int) r.vasosPorDia[e.key.toString()] = e.value as int;
        }
      }
      final ru = j['rutinas'];
      if (ru is List) r.rutinas.addAll(ru.map((x) => x.toString()));
      for (final (clave, destino) in [('eventos', r.eventos), ('celebrado', r.celebrado)]) {
        final m = j[clave];
        if (m is Map) {
          for (final e in m.entries) {
            if (e.value is int) destino[e.key.toString()] = e.value as int;
          }
        }
      }
    } on FormatException {
      return RegistroLogros();
    }
    return r;
  }
}
