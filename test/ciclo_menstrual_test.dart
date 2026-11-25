import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/features/ciclo/ciclo_menstrual.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  test('sin reglas anotadas no hay estimación', () {
    final c = CicloMenstrual(inicios: const []);
    expect(c.estado(d(2026, 11, 15)), isA<SinDatos>());
    expect(c.proximoInicio, isNull);
    expect(c.esDiaPrevisto(d(2026, 11, 20)), isFalse);
  });

  test('con una sola regla usa 28 días', () {
    final c = CicloMenstrual(inicios: [d(2026, 11, 1)]);
    expect(c.duracionCiclo, 28);
    expect(c.proximoInicio, DateTime.utc(2026, 11, 29));
  });

  test('promedia los ciclos anotados', () {
    final c = CicloMenstrual(
      inicios: [d(2026, 8, 1), d(2026, 8, 31), d(2026, 9, 30), d(2026, 10, 30)],
    );
    expect(c.duracionCiclo, 30);
    expect(c.proximoInicio, DateTime.utc(2026, 11, 29));
  });

  test('ignora ciclos imposibles (anotaciones erróneas)', () {
    final c = CicloMenstrual(
      inicios: [d(2026, 6, 1), d(2026, 6, 29), d(2026, 7, 3), d(2026, 10, 3)],
    );
    // 28 es válido; 4 y 92 días se descartan.
    expect(c.duracionCiclo, 28);
  });

  test('marca los días de regla desde el inicio anotado', () {
    final c = CicloMenstrual(inicios: [d(2026, 11, 10)], duracionRegla: 5);
    expect(c.diaDeRegla(d(2026, 11, 9)), isNull);
    expect(c.diaDeRegla(d(2026, 11, 10)), 1);
    expect(c.diaDeRegla(d(2026, 11, 14)), 5);
    expect(c.diaDeRegla(d(2026, 11, 15)), isNull);
    expect(c.estado(d(2026, 11, 12)), isA<EnRegla>());
  });

  test('marca la próxima regla prevista en el calendario', () {
    final c = CicloMenstrual(inicios: [d(2026, 11, 1)], duracionRegla: 5);
    final hoy = d(2026, 11, 15);
    expect(c.esDiaPrevisto(d(2026, 11, 28), hoy: hoy), isFalse);
    expect(c.esDiaPrevisto(d(2026, 11, 29), hoy: hoy), isTrue);
    expect(c.esDiaPrevisto(d(2026, 12, 3), hoy: hoy), isTrue);
    expect(c.esDiaPrevisto(d(2026, 12, 4), hoy: hoy), isFalse);
    // Y la siguiente, 28 días después.
    expect(c.esDiaPrevisto(d(2026, 12, 27), hoy: hoy), isTrue);
    final estado = c.estado(hoy) as Faltan;
    expect(estado.dias, 14);
  });

  test('regla atrasada: avisa y corre la estimación a hoy', () {
    final c = CicloMenstrual(inicios: [d(2026, 10, 1)], duracionRegla: 5);
    final hoy = d(2026, 11, 2); // tocaba el 29 de octubre
    final estado = c.estado(hoy) as Atrasada;
    expect(estado.dias, 4);
    expect(c.esDiaPrevisto(hoy, hoy: hoy), isTrue);
    expect(c.proximoInicioMostrado(hoy: hoy), DateTime.utc(2026, 11, 2));
  });

  test('cruza cambio de año y horario de verano sin errores', () {
    final c = CicloMenstrual(inicios: [d(2026, 12, 20)]);
    expect(c.proximoInicio, DateTime.utc(2027, 1, 17));
    final c2 = CicloMenstrual(inicios: [d(2026, 3, 20)]);
    expect(c2.proximoInicio, DateTime.utc(2026, 4, 17));
  });
}
