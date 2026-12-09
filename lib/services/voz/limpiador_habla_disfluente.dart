/// Utilidades puras para limpiar habla pausada, tartamudeo y repeticiones
/// frecuentes en dictado por voz (Android STT), preservando la frase natural.
library;

const Set<String> _palabrasCortasValidas = {
  'a',
  'al',
  'de',
  'del',
  'el',
  'en',
  'es',
  'ir',
  'la',
  'las',
  'le',
  'lo',
  'los',
  'me',
  'mi',
  'mil',
  'no',
  'nos',
  'o',
  'pan',
  'pie',
  'por',
  'que',
  'se',
  'si',
  'sin',
  'sol',
  'son',
  'su',
  'te',
  'tu',
  'u',
  'un',
  'una',
  'va',
  'ver',
  'vez',
  'voy',
  'y',
  'ya',
  'yo',
  'dia',
  'hoy',
  'luz',
  'mar',
  'mas',
  'mes',
  'muy',
  'uno',
  'dos',
};

final RegExp _regexMuletilla = RegExp(
  r'^(?:e+h+|h*e+m+|m+h*|a+h+|u+h+|e{2,}|a{2,}|o{2,})$',
);

final RegExp _regexSignosFinal = RegExp(r'[.,;:!?¿¡]+$');
final RegExp _regexSignosInicio = RegExp(r'^[¿¡.,;:!?]+');
final RegExp _regexGuionTartamudeo = RegExp(
  r'^([a-zA-ZáéíóúüñÁÉÍÓÚÜÑ]+(?:-[a-zA-ZáéíóúüñÁÉÍÓÚÜÑ]+)+)([.,;:!?]*)$',
);

String _normalizarToken(String token) {
  final sinSignos = token
      .replaceAll(_regexSignosInicio, '')
      .replaceAll(_regexSignosFinal, '')
      .toLowerCase();
  return sinSignos
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u');
}

bool _esGuionTartamudeo(List<String> partes) {
  if (partes.length < 2) return false;
  for (var i = 0; i < partes.length - 1; i++) {
    final a = _normalizarToken(partes[i]);
    final b = _normalizarToken(partes[i + 1]);
    if (a.isEmpty || b.isEmpty) continue;
    if (a == b || (a.length <= 3 && b.length > a.length && b.startsWith(a))) {
      return true;
    }
  }
  return false;
}

List<String> _tokenizarConservandoPuntuacion(String texto) {
  final crudos = texto.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final out = <String>[];
  for (final token in crudos) {
    final match = _regexGuionTartamudeo.firstMatch(token);
    if (match != null) {
      final cuerpo = match.group(1)!;
      final cola = match.group(2) ?? '';
      final partes = cuerpo.split('-');
      if (_esGuionTartamudeo(partes)) {
        for (var i = 0; i < partes.length; i++) {
          if (partes[i].isEmpty) continue;
          out.add(i == partes.length - 1 ? '${partes[i]}$cola' : partes[i]);
        }
        continue;
      }
    }
    out.add(token);
  }
  return out;
}

/// Limpia disfluencias de habla pausada o entrecortada:
/// - Quita tartamudeos con guion (`"vo-vo-voy"` -> `"voy"`).
/// - Quita muletillas aisladas (`"eh"`, `"mmm"`), si queda frase útil.
/// - Quita sílabas truncas falsas antes de la palabra completa (`"ta tarea"` -> `"tarea"`,
///   `"ca cama"` -> `"cama"`), protegiendo artículos y palabras cortas reales.
/// - Quita palabras y pares de palabras repetidos de forma consecutiva
///   (`"de de de lavar lavar la ropa"` -> `"de lavar la ropa"`).
String limpiarHablaDisfluente(String texto) {
  final limpioInicial = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (limpioInicial.isEmpty) return '';

  var tokens = _tokenizarConservandoPuntuacion(limpioInicial);
  if (tokens.isEmpty) return '';

  // 1. Quitar muletillas vocalizadas puras, solo si queda contenido útil.
  final sinMuletillas = [
    for (final t in tokens)
      if (!_regexMuletilla.hasMatch(_normalizarToken(t))) t,
  ];
  if (sinMuletillas.isNotEmpty) {
    tokens = sinMuletillas;
  }

  // 2. Quitar repeticiones consecutivas de palabras (ej: "de de de", "cama, cama").
  final sinRepeticionesSimples = <String>[];
  for (final t in tokens) {
    final norm = _normalizarToken(t);
    if (norm.isNotEmpty && sinRepeticionesSimples.isNotEmpty) {
      final prevNorm = _normalizarToken(sinRepeticionesSimples.last);
      if (norm == prevNorm) {
        // Conserva puntuación final fuerte si venía en el último token; quita comas de pausa.
        final colaNueva = _regexSignosFinal.firstMatch(t)?.group(0) ?? '';
        final colaPrev =
            _regexSignosFinal.firstMatch(sinRepeticionesSimples.last)?.group(0) ??
                '';
        final base = sinRepeticionesSimples.last.replaceAll(_regexSignosFinal, '');
        if (colaNueva.isNotEmpty && colaNueva != ',') {
          sinRepeticionesSimples[sinRepeticionesSimples.length - 1] = '$base$colaNueva';
        } else if (colaPrev == ',' && colaNueva.isEmpty) {
          sinRepeticionesSimples[sinRepeticionesSimples.length - 1] = base;
        }
        continue;
      }
    }
    sinRepeticionesSimples.add(t);
  }
  tokens = sinRepeticionesSimples;

  // 3. Quitar sílabas truncas previas (ej: "ta tarea", "ca cama", "vo voy").
  final sinTruncas = <String>[];
  for (var i = 0; i < tokens.length; i++) {
    final actual = tokens[i];
    final normActual = _normalizarToken(actual);
    if (i + 1 < tokens.length &&
        normActual.isNotEmpty &&
        normActual.length <= 3 &&
        RegExp(r'^[a-z]+$').hasMatch(normActual) &&
        !_palabrasCortasValidas.contains(normActual)) {
      final normSig = _normalizarToken(tokens[i + 1]);
      if (normSig.length > normActual.length && normSig.startsWith(normActual)) {
        continue;
      }
    }
    sinTruncas.add(actual);
  }
  tokens = sinTruncas;

  // 4. Quitar repeticiones consecutivas de trigramas y bigramas
  // (ej: "voy a voy a hacer", "quiero ir quiero ir").
  tokens = _eliminarNgramasRepetidos(tokens, 3);
  tokens = _eliminarNgramasRepetidos(tokens, 2);

  // 5. Segunda pasada de repeticiones simples tras limpiar truncas/bigramas.
  final finalTokens = <String>[];
  for (final t in tokens) {
    final norm = _normalizarToken(t);
    if (norm.isNotEmpty &&
        finalTokens.isNotEmpty &&
        norm == _normalizarToken(finalTokens.last)) {
      continue;
    }
    finalTokens.add(t);
  }

  return finalTokens.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> _eliminarNgramasRepetidos(List<String> tokens, int n) {
  if (tokens.length < n * 2) return tokens;
  final out = <String>[];
  var i = 0;
  while (i < tokens.length) {
    if (i + n * 2 <= tokens.length) {
      var iguales = true;
      for (var j = 0; j < n; j++) {
        final a = _normalizarToken(tokens[i + j]);
        final b = _normalizarToken(tokens[i + n + j]);
        if (a.isEmpty || a != b) {
          iguales = false;
          break;
        }
      }
      if (iguales) {
        i += n;
        continue;
      }
    }
    out.add(tokens[i]);
    i++;
  }
  return out;
}

/// Combina un segmento acumulado y uno recién reconocido (p. ej. tras
/// auto-reenganche del micrófono en habla muy pausada), evitando duplicar
/// el solapamiento en el borde y limpiando disfluencias.
String combinarSegmentosVoz(String acumulado, String nuevoSegmento) {
  final a = acumulado.trim();
  final b = nuevoSegmento.trim();
  if (a.isEmpty) return limpiarHablaDisfluente(b);
  if (b.isEmpty) return limpiarHablaDisfluente(a);

  final tokA = a.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final tokB = b.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  var solape = 0;
  final maxK = tokA.length < tokB.length ? tokA.length : tokB.length;
  for (var k = maxK; k >= 1; k--) {
    var coincide = true;
    for (var j = 0; j < k; j++) {
      final na = _normalizarToken(tokA[tokA.length - k + j]);
      final nb = _normalizarToken(tokB[j]);
      if (na.isEmpty || na != nb) {
        coincide = false;
        break;
      }
    }
    if (coincide) {
      solape = k;
      break;
    }
  }

  final combinado = [...tokA, ...tokB.skip(solape)].join(' ');
  return limpiarHablaDisfluente(combinado);
}
