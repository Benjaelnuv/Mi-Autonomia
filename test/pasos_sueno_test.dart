import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';

void main() {
  group('Pasos y sueño en EstadoAplicacion', () {
    test('calcula pasos del día desde el sensor acumulado y resiste reinicio', () {
      final estado = EstadoAplicacion();
      final dia = DateTime(2026, 11, 24, 10, 0);

      estado.actualizarPasosDesdeSensor(1000, ahora: dia);
      expect(estado.pasosHoy, 0);

      estado.actualizarPasosDesdeSensor(1450, ahora: dia);
      expect(estado.pasosHoy, 450);

      // Nuevo día reinicia el contador automáticamente
      final manana = DateTime(2026, 11, 25, 9, 0);
      estado.actualizarPasosDesdeSensor(1500, ahora: manana);
      expect(estado.pasosHoy, 0);
      estado.actualizarPasosDesdeSensor(1800, ahora: manana);
      expect(estado.pasosHoy, 300);
    });

    test('mide sueño real entre acostarse y despertar', () {
      final estado = EstadoAplicacion();
      final noche = DateTime(2026, 11, 23, 23, 0);
      final manana = DateTime(2026, 11, 24, 7, 30);

      estado.iniciarSueno(ahora: noche);
      expect(estado.inicioSueno, noche);

      final minutos = estado.finalizarSueno(ahora: manana);
      expect(minutos, 510); // 8 h 30 min
      expect(estado.minutosSuenoHoy, 510);
      expect(estado.inicioSueno, isNull);
    });

    test('permite registro manual de horas de sueño', () {
      final estado = EstadoAplicacion();
      estado.registrarSuenoManual(480, ahora: DateTime(2026, 11, 24, 8, 0));
      expect(estado.minutosSuenoHoy, 480);
    });
  });
}
