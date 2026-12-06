/// Prepara un texto para que la voz suene humana, pausada y sin símbolos raros.
///
/// - Quita emojis y símbolos decorativos (la voz no los lee bien).
/// - Convierte separadores visuales (`·`, `•`, `—`, `|`, saltos de línea) en
///   pausas respiratorias suaves (`, `) para evitar lectura monótona de corrido.
/// - "$90.000" → "90 mil pesos"; "$12.500" → "12.500 pesos".
/// - "14:30" → "14 y 30"; "L4A" → "Línea 4 A"; "133" → "uno, tres, tres".
/// - Expande unidades comunes (`°C`/`°`, `~`, `min` tras número) a español natural.
/// - Une espacios repetidos y asegura punto final para una pausa natural.
abstract final class SpeechTextNormalizer {
  static final RegExp _emoji = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}\u{200D}\u{20E3}]',
    unicode: true,
  );
  static final RegExp _dinero = RegExp(r'\$\s?([0-9]{1,3}(?:\.[0-9]{3})+|[0-9]+)');
  static final RegExp _unoMilTexto = RegExp(
    r'\b(?:1\.000|1\s+mil)\s+pesos\b',
    caseSensitive: false,
  );
  static final RegExp _unMilSuelto = RegExp(r'\b1\s+mil\b', caseSensitive: false);
  static final RegExp _hora = RegExp(r'\b([01]?[0-9]|2[0-3]):([0-5][0-9])\b');
  static final RegExp _linea = RegExp(r'\bL([1-6])(A?)\b');
  static final RegExp _emergencia = RegExp(r'\b133\b');
  static final RegExp _sos = RegExp(r'\bS\.?O\.?S\.?\b');
  static final RegExp _wifi = RegExp(r'\bWi-?Fi\b', caseSensitive: false);
  static final RegExp _grados = RegExp(r'(-?\d+)\s*°\s?[Cc]?');
  static final RegExp _aprox = RegExp(r'~\s*(\d+)');
  static final RegExp _minutos = RegExp(r'\b(\d+)\s*min\b', caseSensitive: false);
  static final RegExp _horasCorto = RegExp(r'\b(\d+)\s*(?:hrs?|hs?)\b', caseSensitive: false);
  static final RegExp _litros = RegExp(r'\b(\d+)\s*(?:lts?|l)\b', caseSensitive: false);
  static final RegExp _kilometros = RegExp(r'\b(\d+)\s*km\b', caseSensitive: false);
  static final RegExp _pausasVisuales = RegExp(r'\s*(?:[·•—–|→➔]|\r?\n)+\s*');
  static final RegExp _simbolos = RegExp(r'[*_#`<>\{\}\[\]]');
  static final RegExp _espacios = RegExp(r'\s+');
  static final RegExp _espacioAntesPuntuacion = RegExp(r'\s+([,.;:!?])');
  static final RegExp _comasDuplicadas = RegExp(r',\s*([,.;:!?])');

  static String normalizar(String texto) {
    var t = texto.replaceAll(_emoji, ' ');
    t = t.replaceAllMapped(_dinero, (m) => _fraseDinero(m[1]!));
    t = t.replaceAll(_unoMilTexto, 'mil pesos');
    t = t.replaceAll(_unMilSuelto, 'mil');
    t = t.replaceAllMapped(_hora, (m) {
      final h = int.parse(m[1]!);
      final min = int.parse(m[2]!);
      final horaTexto = h == 1 ? 'una' : '$h';
      return min == 0 ? '$horaTexto en punto' : '$horaTexto y $min';
    });
    t = t.replaceAllMapped(
      _linea,
      (m) => 'Línea ${m[1]}${m[2]!.isEmpty ? '' : ' A'}',
    );
    t = t.replaceAll(_emergencia, 'uno, tres, tres');
    t = t.replaceAll(_sos, 'S, O, S');
    t = t.replaceAll(_wifi, 'uai fai');
    t = t.replaceAllMapped(_grados, (m) => '${m[1]} grados');
    t = t.replaceAllMapped(_aprox, (m) => 'cerca de ${m[1]}');
    t = t.replaceAllMapped(_minutos, (m) {
      final n = int.tryParse(m[1]!);
      return n == 1 ? 'un minuto' : '${m[1]} minutos';
    });
    t = t.replaceAllMapped(_horasCorto, (m) {
      final n = int.tryParse(m[1]!);
      return n == 1 ? 'una hora' : '${m[1]} horas';
    });
    t = t.replaceAllMapped(_litros, (m) {
      final n = int.tryParse(m[1]!);
      return n == 1 ? 'un litro' : '${m[1]} litros';
    });
    t = t.replaceAllMapped(_kilometros, (m) {
      final n = int.tryParse(m[1]!);
      return n == 1 ? 'un kilómetro' : '${m[1]} kilómetros';
    });
    t = t.replaceAll('&', ' y ').replaceAll('%', ' por ciento');
    t = t.replaceAll(_pausasVisuales, ', ');
    t = t.replaceAll(_simbolos, ' ');
    t = t.replaceAll(_espacios, ' ').trim();
    t = t.replaceAll(_espacioAntesPuntuacion, r'$1');
    t = t.replaceAll(_comasDuplicadas, r'$1');
    t = t.replaceFirst(RegExp(r'^[,;\s]+'), '').trim();
    if (t.isEmpty) return t;
    final ultimo = t[t.length - 1];
    if (!'.!?¡¿,;:'.contains(ultimo)) t = '$t.';
    return t;
  }

  static String _fraseDinero(String cifra) {
    final n = int.tryParse(cifra.replaceAll('.', ''));
    if (n == null) return '$cifra pesos';
    if (n == 1) return 'un peso';
    if (n >= 1000000 && n % 1000000 == 0) {
      final millones = n ~/ 1000000;
      return millones == 1
          ? 'un millón de pesos'
          : '$millones millones de pesos';
    }
    return '${_monto(cifra)} pesos';
  }

  /// "1.000" → "mil", "21.000" → "veintiún mil", "90.000" → "90 mil";
  /// montos que no son miles exactos quedan igual.
  static String _monto(String cifra) {
    final n = int.tryParse(cifra.replaceAll('.', ''));
    if (n == null || n < 1000 || n >= 1000000 || n % 1000 != 0) return cifra;
    final miles = n ~/ 1000;
    if (miles == 1) return 'mil';
    if (miles % 100 == 21 && miles == 21) return 'veintiún mil';
    const decenas = <int, String>{
      30: 'treinta',
      40: 'cuarenta',
      50: 'cincuenta',
      60: 'sesenta',
      70: 'setenta',
      80: 'ochenta',
      90: 'noventa',
    };
    if (miles > 20 && miles < 100 && miles % 10 == 1) {
      final dec = decenas[(miles ~/ 10) * 10];
      if (dec != null) return '$dec y un mil';
    }
    return '$miles mil';
  }
}
