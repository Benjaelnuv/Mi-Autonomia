import 'limpiador_habla_disfluente.dart';

/// Parser determinístico de números y montos hablados en español y español
/// chileno (`"10 mil pesos"`, `"diez mil 500"`, `"dos lucas y media"`,
/// `"$10,000.00"`, etc.).
const Map<String, int> _valoresBaseEspanol = {
  'cero': 0,
  'un': 1,
  'uno': 1,
  'una': 1,
  'dos': 2,
  'tres': 3,
  'cuatro': 4,
  'cinco': 5,
  'seis': 6,
  'siete': 7,
  'ocho': 8,
  'nueve': 9,
  'diez': 10,
  'once': 11,
  'doce': 12,
  'trece': 13,
  'catorce': 14,
  'quince': 15,
  'dieciseis': 16,
  'diecisiete': 17,
  'dieciocho': 18,
  'diecinueve': 19,
  'veinte': 20,
  'veintiun': 21,
  'veintiuno': 21,
  'veintiuna': 21,
  'veintidos': 22,
  'veintitres': 23,
  'veinticuatro': 24,
  'veinticinco': 25,
  'veintiseis': 26,
  'veintisiete': 27,
  'veintiocho': 28,
  'veintinueve': 29,
  'treinta': 30,
  'cuarenta': 40,
  'cincuenta': 50,
  'sesenta': 60,
  'setenta': 70,
  'ochenta': 80,
  'noventa': 90,
  'cien': 100,
  'ciento': 100,
  'doscientos': 200,
  'doscientas': 200,
  'trescientos': 300,
  'trescientas': 300,
  'cuatrocientos': 400,
  'cuatrocientas': 400,
  'quinientos': 500,
  'quinientas': 500,
  'seiscientos': 600,
  'seiscientas': 600,
  'setecientos': 700,
  'setecientas': 700,
  'ochocientos': 800,
  'ochocientas': 800,
  'novecientos': 900,
  'novecientas': 900,
};

const Set<String> _palabrasMonedaRelleno = {
  'pesos',
  'peso',
  'clp',
};

String _sinTildes(String s) => s
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

String _preprocesarDecimalesYFracciones(String texto) {
  var s = _sinTildes(texto);

  // Quita decimales ".00" / ",00" típicos de STT financiero (ej: "$10,000.00" -> "$10,000").
  s = s.replaceAll(RegExp(r'(?<=\d)[.,]00\b(?!\d)'), '');

  // Une formatos agrupados por miles ("10.000", "10,000", "1.250.000").
  s = s.replaceAllMapped(
    RegExp(r'\b\d{1,3}(?:[.,]\d{3})+\b'),
    (m) => m.group(0)!.replaceAll(RegExp(r'[.,]'), ''),
  );

  // Convierte decimales explícitos seguidos de escala ("1.5 mil" -> "1500", "2,5 millones" -> "2500000").
  s = s.replaceAllMapped(
    RegExp(r'\b(\d+)[.,](\d{1,2})\s*(mil|lucas?|millones?)\b'),
    (m) {
      final entero = m.group(1)!;
      final frac = m.group(2)!;
      final escala = m.group(3)!;
      final factor = escala.startsWith('mill') ? 1000000 : 1000;
      final val = double.tryParse('$entero.$frac');
      return val == null ? m.group(0)! : '${(val * factor).round()}';
    },
  );

  // Convierte "medio millon" / "media luca".
  s = s.replaceAll(RegExp(r'\bmedio\s+millon(?:es)?\b'), '500000');
  s = s.replaceAll(RegExp(r'\bmedia\s+luca\b'), '500');

  // Convierte "X coma Y mil" ("dos coma cinco mil").
  s = s.replaceAllMapped(
    RegExp(r'\b([a-z]+|\d+)\s+coma\s+([a-z]+|\d)\s+(mil|millon(?:es)?)\b'),
    (m) {
      final a = int.tryParse(m.group(1)!) ?? _valoresBaseEspanol[m.group(1)!];
      final b = int.tryParse(m.group(2)!) ?? _valoresBaseEspanol[m.group(2)!];
      if (a == null || b == null || b >= 10) return m.group(0)!;
      final factor = m.group(3)!.startsWith('mill') ? 1000000 : 1000;
      final val = a + (b / 10.0);
      return '${(val * factor).round()}';
    },
  );

  // Convierte "luca y media", "2 lucas y media", "dos mil y medio", etc.
  s = s.replaceAllMapped(
    RegExp(r'\b(?:([a-z]+|\d+)\s+)?(lucas?|mil|millon(?:es)?)\s+y\s+medi[ao]\b'),
    (m) {
      final pref = m.group(1);
      final escala = m.group(2)!;
      var base = 1;
      if (pref != null) {
        final parsed = int.tryParse(pref) ?? _valoresBaseEspanol[pref];
        if (parsed == null) return m.group(0)!;
        base = parsed;
      }
      final factor = escala.startsWith('mill') ? 1000000 : 1000;
      return '${base * factor + (factor ~/ 2)}';
    },
  );

  // Soporta variantes habladas separadas como "diez y seis" -> "16".
  s = s.replaceAll('diez y seis', '16');
  s = s.replaceAll('diez y siete', '17');
  s = s.replaceAll('diez y ocho', '18');
  s = s.replaceAll('diez y nueve', '19');

  return s;
}

class _CandidatoNumero {
  const _CandidatoNumero(this.valor, this.tienePistaMoneda);

  final int valor;
  final bool tienePistaMoneda;
}

/// Extrae el número o monto en pesos chilenos más representativo desde una frase
/// dictada en español (ej: `"diez mil pesos"` -> `10000`, `"10 mil 500"` -> `10500`,
/// `"dos lucas y media"` -> `2500`, `"$10,000.00"` -> `10000`).
int? extraerNumeroEspanol(String texto) {
  final limpioDisfluencias = limpiarHablaDisfluente(texto);
  if (limpioDisfluencias.isEmpty) return null;

  final pre = _preprocesarDecimalesYFracciones(limpioDisfluencias);
  final tokens = pre
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return null;

  final candidatos = <_CandidatoNumero>[];
  var total = 0;
  var parcial = 0;
  var enNumero = false;
  var pistaMoneda = false;

  void cerrarCandidatoSiHay() {
    if (!enNumero) return;
    final val = total + parcial;
    candidatos.add(_CandidatoNumero(val, pistaMoneda));
    total = 0;
    parcial = 0;
    enNumero = false;
    pistaMoneda = false;
  }

  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];

    // Agrupa dígitos sueltos consecutivos separados por espacio cuando NO hay escala
    // entre medio (ej: "10 000" -> 10000).
    final numDirecto = int.tryParse(token);
    if (numDirecto != null) {
      if (enNumero &&
          i > 0 &&
          int.tryParse(tokens[i - 1]) != null &&
          token.length == 3) {
        parcial = parcial * 1000 + numDirecto;
      } else {
        parcial += numDirecto;
      }
      enNumero = true;
      continue;
    }

    if (token == 'mil') {
      parcial = parcial == 0 ? 1 : parcial;
      total += parcial * 1000;
      parcial = 0;
      enNumero = true;
      continue;
    }

    if (token == 'luca' || token == 'lucas') {
      parcial = parcial == 0 ? 1 : parcial;
      total += parcial * 1000;
      parcial = 0;
      enNumero = true;
      pistaMoneda = true;
      continue;
    }

    if (token == 'millon' || token == 'millones') {
      parcial = parcial == 0 ? 1 : parcial;
      total += parcial * 1000000;
      parcial = 0;
      enNumero = true;
      continue;
    }

    final valWord = _valoresBaseEspanol[token];
    if (valWord != null) {
      parcial += valWord;
      enNumero = true;
      continue;
    }

    if (_palabrasMonedaRelleno.contains(token)) {
      if (enNumero) pistaMoneda = true;
      continue;
    }

    if (token == 'y' && enNumero) {
      // Conector dentro de un número compuesto ("treinta y cinco", "cien y uno").
      final haySiguienteNumero = i + 1 < tokens.length &&
          (int.tryParse(tokens[i + 1]) != null ||
              _valoresBaseEspanol.containsKey(tokens[i + 1]) ||
              tokens[i + 1] == 'mil' ||
              tokens[i + 1] == 'luca' ||
              tokens[i + 1] == 'lucas');
      if (haySiguienteNumero) continue;
    }

    cerrarCandidatoSiHay();
  }
  cerrarCandidatoSiHay();

  if (candidatos.isEmpty) return null;

  // Prioriza el candidato asociado a pistas monetarias (pesos / lucas).
  for (final c in candidatos) {
    if (c.tienePistaMoneda && c.valor > 0) return c.valor;
  }
  return candidatos.first.valor;
}

String formatearMilesEspanol(int valor) {
  final s = valor.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return valor < 0 ? '-${buf.toString()}' : buf.toString();
}

/// Normaliza un dictado hablado a dígitos limpios (teléfonos o montos).
///
/// - En campos de monto (`formatoMiles: true`), interpreta expresiones chilenas
///   como `"10 mil pesos"`, `"diez mil"`, `"10 mil 500"`, `"dos lucas y media"`,
///   `"$10,000.00"` -> `"10.000"`, `"10.500"`, `"2.500"`.
/// - En campos de solo dígitos (`formatoMiles: false`), si el dictado es una
///   secuencia de dígitos individuales (`"nueve cuatro uno dos"`, `"+56 9 1234 5678"`),
///   conserva todos los dígitos en orden (incluso ceros iniciales).
String normalizarDigitosVozEs(String texto, {bool formatoMiles = false}) {
  final crudo = limpiarHablaDisfluente(texto);
  if (crudo.isEmpty) return '';

  if (!formatoMiles) {
    final sinPrefijoMas = _sinTildes(crudo).trim();
    final esCadenaNumericaPura = RegExp(r'^[\d\s+\-().]+$').hasMatch(sinPrefijoMas);
    if (esCadenaNumericaPura) {
      return sinPrefijoMas.replaceAll(RegExp(r'\D'), '');
    }

    final palabras = sinPrefijoMas
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (palabras.length >= 2 &&
        palabras.every((t) {
          final v = _valoresBaseEspanol[t];
          return v != null && v >= 0 && v <= 9;
        })) {
      return palabras.map((t) => _valoresBaseEspanol[t]!).join();
    }
  }

  final numero = extraerNumeroEspanol(crudo);
  if (numero == null) return '';
  return formatoMiles ? formatearMilesEspanol(numero) : '$numero';
}
