import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/features/validaciones.dart';

void main() {
  // BUG-01 / BUG-11: duración personalizada
  group('validarDuracion', () {
    void acepta(String h, String m, Duration esperada) => test(
      'acepta "$h" h "$m" min',
      () => expect(validarDuracion(h, m).duracion, esperada),
    );
    void rechaza(String h, String m) => test('rechaza "$h" h "$m" min', () {
      final r = validarDuracion(h, m);
      expect(r.duracion, isNull);
      expect(r.error, isNotNull);
    });

    acepta('0', '30', const Duration(minutes: 30));
    acepta('1', '0', const Duration(hours: 1));
    acepta('23', '0', const Duration(hours: 23));
    acepta('23', '59', const Duration(hours: 23, minutes: 59));
    acepta('', '15', const Duration(minutes: 15)); // horas vacías = 0
    rechaza('0', '0');
    rechaza('24', '0'); // el caso reportado
    rechaza('25', '0'); // el caso reportado
    rechaza('48', '0');
    rechaza('99', '59');
    rechaza('1', '60');
    rechaza('-1', '0');
    rechaza('+5', '0');
    rechaza('0.5', '0');
    rechaza('1,5', '0');
    rechaza('abc', '0');
    rechaza('100', '0');
    rechaza('', '');
  });

  // BUG-03: PIN
  group('pinValido', () {
    for (final pin in ['1234', '0000', '9999']) {
      test('acepta "$pin"', () => expect(pinValido(pin), isTrue));
    }
    for (final pin in [' 123', '-123', '+123', '12 3', '123', '12345', '١٢٣٤', '']) {
      test('rechaza "$pin"', () => expect(pinValido(pin), isFalse));
    }
  });

  // BUG-02 / BUG-14: montos
  group('montoDesdeTexto', () {
    test('acepta montos normales y formateados con puntos de miles', () {
      expect(montoDesdeTexto('1500'), 1500);
      expect(montoDesdeTexto('1.500'), 1500);
      expect(montoDesdeTexto('20.000'), 20000);
      expect(montoDesdeTexto('999999999'), 999999999);
      expect(montoDesdeTexto('999.999.999'), 999999999);
    });
    test('rechaza 0, vacío, texto, decimales y montos gigantes', () {
      for (final t in ['0', '0.000', '', 'abc', '-5', '1.5', '1.50', '9' * 10, '9.999.999.999', '9' * 400]) {
        expect(montoDesdeTexto(t), isNull, reason: 'texto de ${t.length} chars');
      }
    });
  });

  group('formatearMontoMiles', () {
    test('inserta puntos de miles y limita a maxDigitosMonto', () {
      expect(formatearMontoMiles(''), '');
      expect(formatearMontoMiles('500'), '500');
      expect(formatearMontoMiles('1000'), '1.000');
      expect(formatearMontoMiles('20000'), '20.000');
      expect(formatearMontoMiles('1250000'), '1.250.000');
      expect(formatearMontoMiles('001500'), '1.500');
      expect(formatearMontoMiles('999999999999'), '999.999.999');
    });
  });

  // BUG-16: semana con cambio de horario (Chile: 6 sep 2026)
  group('semana y cambio de horario', () {
    test('el lunes siguiente no cuenta en la semana del cambio de hora', () {
      final lunes = inicioSemana(DateTime(2026, 9, 2));
      expect(lunes, DateTime(2026, 8, 31));
      expect(enSemana(DateTime(2026, 9, 6), lunes), isTrue);
      expect(enSemana(DateTime(2026, 9, 7), lunes), isFalse);
    });
    test('semana normal', () {
      final lunes = inicioSemana(DateTime(2026, 11, 15));
      expect(lunes, DateTime(2026, 11, 9));
      expect(enSemana(DateTime(2026, 11, 15), lunes), isTrue);
      expect(enSemana(DateTime(2026, 11, 16), lunes), isFalse);
    });
  });

  // BUG-06: fecha especial ya pasada
  group('fechaInicialNoPasada', () {
    final ahora = DateTime(2026, 11, 16, 15, 30);
    test('fecha pasada -> hoy', () {
      expect(fechaInicialNoPasada(DateTime(2026, 11, 10), ahora), DateTime(2026, 11, 16));
    });
    test('hoy a medianoche se mantiene', () {
      expect(fechaInicialNoPasada(DateTime(2026, 11, 16), ahora), DateTime(2026, 11, 16));
    });
    test('fecha futura se mantiene', () {
      expect(fechaInicialNoPasada(DateTime(2027, 2, 28), ahora), DateTime(2027, 2, 28));
    });
    test('sin fecha -> hoy', () {
      expect(fechaInicialNoPasada(null, ahora), DateTime(2026, 11, 16));
    });
  });
}
