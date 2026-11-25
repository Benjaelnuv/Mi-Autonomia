import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/services/alarma_rutinas_service.dart';
import 'package:itsmylife/services/phone_notification_service.dart';

Rutina _rutina({
  String id = 'rutina-1',
  TipoRutina tipo = TipoRutina.diaria,
  TimeOfDay? hora = const TimeOfDay(hour: 8, minute: 0),
  Set<int> dias = const {},
  DateTime? especial,
}) => Rutina(
  id: id,
  title: 'Prepararme para salir',
  type: tipo,
  time: hora,
  weekdays: dias,
  specialDate: especial,
  pasos: [
    PasoRutina(title: 'Ducharme'),
    PasoRutina(title: 'Vestirme'),
  ],
);

void main() {
  group('Cálculo de la próxima ocurrencia', () {
    test('una hora que todavía no llega es hoy', () {
      final ahora = DateTime(2026, 11, 23, 7, 30); // lunes
      expect(
        AlarmaRutinasService.proximaOcurrencia(
          ahora: ahora,
          hora: 8,
          minuto: 0,
        ),
        DateTime(2026, 11, 23, 8, 0),
      );
    });

    test('una hora que ya pasó (o es exactamente ahora) es mañana', () {
      expect(
        AlarmaRutinasService.proximaOcurrencia(
          ahora: DateTime(2026, 11, 23, 9, 0),
          hora: 8,
          minuto: 0,
        ),
        DateTime(2026, 11, 24, 8, 0),
      );
      expect(
        AlarmaRutinasService.proximaOcurrencia(
          ahora: DateTime(2026, 11, 23, 8, 0),
          hora: 8,
          minuto: 0,
        ),
        DateTime(2026, 11, 24, 8, 0),
      );
    });

    test('busca el día de la semana pedido', () {
      final ahora = DateTime(2026, 11, 23, 10, 0); // lunes
      final miercoles = AlarmaRutinasService.proximaOcurrencia(
        ahora: ahora,
        hora: 9,
        minuto: 15,
        diaSemana: DateTime.wednesday,
      );
      expect(miercoles, DateTime(2026, 11, 25, 9, 15));
      expect(miercoles.weekday, DateTime.wednesday);

      // El mismo lunes, pero la hora ya pasó: el próximo lunes.
      expect(
        AlarmaRutinasService.proximaOcurrencia(
          ahora: ahora,
          hora: 9,
          minuto: 0,
          diaSemana: DateTime.monday,
        ),
        DateTime(2026, 11, 30, 9, 0),
      );
    });

    test('cruza el fin de mes y de año', () {
      expect(
        AlarmaRutinasService.proximaOcurrencia(
          ahora: DateTime(2026, 12, 31, 23, 0),
          hora: 7,
          minuto: 0,
        ),
        DateTime(2027, 1, 1, 7, 0),
      );
    });
  });

  group('Programación de alarmas por rutina', () {
    final ahora = DateTime(2026, 11, 23, 7, 0); // lunes

    test('rutina diaria: una alarma que se repite cada día', () {
      final plan = AlarmaRutinasService.planificar(_rutina(), ahora);
      expect(plan, hasLength(1));
      expect(plan.single.repeticion, RepeticionAlarma.diaria);
      expect(plan.single.fecha, DateTime(2026, 11, 23, 8, 0));
      expect(plan.single.id, AlarmaRutinasService.idParaRutina('rutina-1', 0));
    });

    test('rutina semanal: una alarma por cada día elegido', () {
      final plan = AlarmaRutinasService.planificar(
        _rutina(tipo: TipoRutina.semanal, dias: {5, 1, 3}),
        ahora,
      );
      expect(plan.map((a) => a.fecha.weekday), [1, 3, 5]);
      expect(plan.every((a) => a.repeticion == RepeticionAlarma.semanal), isTrue);
      expect(plan.map((a) => a.id).toSet(), hasLength(3));
      expect(plan.first.fecha, DateTime(2026, 11, 23, 8, 0));
    });

    test('día especial: solo si todavía no pasa', () {
      final futura = AlarmaRutinasService.planificar(
        _rutina(tipo: TipoRutina.diaEspecial, especial: DateTime(2026, 12, 24)),
        ahora,
      );
      expect(futura.single.fecha, DateTime(2026, 12, 24, 8, 0));
      expect(futura.single.repeticion, RepeticionAlarma.unaVez);

      final pasada = AlarmaRutinasService.planificar(
        _rutina(tipo: TipoRutina.diaEspecial, especial: DateTime(2026, 1, 1)),
        ahora,
      );
      expect(pasada, isEmpty);
    });

    test('horario flexible (sin hora) no programa alarma', () {
      expect(
        AlarmaRutinasService.planificar(_rutina(hora: null), ahora),
        isEmpty,
      );
    });

    test('los ids son estables, distintos por ranura y caben en int32', () {
      final a = AlarmaRutinasService.idParaRutina('rutina-1', 0);
      expect(AlarmaRutinasService.idParaRutina('rutina-1', 0), a);
      expect(AlarmaRutinasService.idParaRutina('rutina-1', 3), a + 3);
      expect(
        AlarmaRutinasService.idParaRutina('rutina-2', 0),
        isNot(equals(a)),
      );
      for (final id in [
        a,
        AlarmaRutinasService.idParaRutina(
          'r1730000000000000_99',
          AlarmaRutinasService.ranuraPosponer,
        ),
      ]) {
        expect(id, greaterThanOrEqualTo(50000000));
        expect(id, lessThan(0x7fffffff));
      }
    });

    test('el payload viaja hasta la pantalla de alarma sin perder datos', () {
      final alarma = AlarmaRutinasService.planificar(_rutina(), ahora).single;
      final datos = DatosAlarma.desdePayload(alarma.payload, notificationId: 7);
      expect(datos, isNotNull);
      expect(datos!.rutinaId, 'rutina-1');
      expect(datos.titulo, 'Prepararme para salir');
      expect(datos.hora, 8);
      expect(datos.minuto, 0);
      expect(datos.notificationId, 7);

      // El payload del agua u otros avisos no abre la alarma.
      expect(DatosAlarma.desdePayload('{"tipo":"agua"}'), isNull);
      expect(DatosAlarma.desdePayload('no es json'), isNull);
      expect(DatosAlarma.desdePayload(null), isNull);
    });
  });

  group('Recordar en 10 minutos', () {
    test('suma 10 minutos y descarta los segundos', () {
      expect(
        AlarmaRutinasService.horaPostergada(DateTime(2026, 11, 23, 8, 0, 42)),
        DateTime(2026, 11, 23, 8, 10),
      );
    });

    test('cruza la medianoche', () {
      expect(
        AlarmaRutinasService.horaPostergada(DateTime(2026, 11, 23, 23, 55)),
        DateTime(2026, 11, 24, 0, 5),
      );
    });

    test('usa su propia ranura para no pisar la alarma diaria', () {
      expect(
        AlarmaRutinasService.idParaRutina('rutina-1', 8),
        isNot(AlarmaRutinasService.idParaRutina('rutina-1', 0)),
      );
    });
  });

  group('Rutinas en el estado de la app', () {
    test('se guardan y se leen con el mismo id (la alarma no se pierde)', () {
      final original = _rutina(
        tipo: TipoRutina.semanal,
        dias: {1, 5},
        hora: const TimeOfDay(hour: 18, minute: 45),
      );
      final copia = Rutina.fromJson(original.toJson())!;
      expect(copia.id, original.id);
      expect(copia.time, const TimeOfDay(hour: 18, minute: 45));
      expect(copia.weekdays, {1, 5});
      expect(copia.tasks, ['Ducharme', 'Vestirme']);
    });

    test('al cambiar las rutinas se avisa para reprogramar alarmas', () {
      final estado = EstadoAplicacion();
      final recibidas = <List<Rutina>>[];
      estado.alCambiarRutinas = recibidas.add;

      final rutina = _rutina();
      estado.addRoutine(rutina);
      expect(recibidas.last.single.id, 'rutina-1');

      final editada = _rutina(id: 'otro-id');
      estado.updateRoutine(rutina, editada);
      // La edición conserva el id original: la alarma sigue siendo la misma.
      expect(recibidas.last.single.id, 'rutina-1');

      estado.removeRoutine(editada);
      expect(recibidas.last, isEmpty);
    });

    test('completar el último paso avisa el logro (para el confeti)', () {
      final estado = EstadoAplicacion();
      final rutina = _rutina();
      estado.addRoutine(rutina);
      expect(estado.togglePasoRutina(rutina, rutina.pasos[0]), isFalse);
      expect(estado.togglePasoRutina(rutina, rutina.pasos[1]), isTrue);
      expect(estado.algunaRutinaCompletadaHoy, isTrue);

      // Otro día la rutina parte de cero.
      rutina.diaPasos = '2000-1-1';
      estado.prepararRutinaParaHoy(rutina);
      expect(rutina.pasosCompletados, 0);
    });
  });

  group('Aviso previo del ciclo (08:30)', () {
    test('se programa 2 días antes de la fecha estimada, a las 08:30', () {
      final ciclo = CicloMenstrual(
        inicios: [DateTime(2026, 10, 1), DateTime(2026, 10, 29)],
      );
      final ahora = DateTime(2026, 11, 5, 12);
      final proximo = ciclo.proximoInicioMostrado(hoy: ahora)!;
      final aviso = PhoneNotificationService.fechaAvisoCiclo(ciclo, ahora)!;
      expect(
        aviso,
        DateTime(proximo.year, proximo.month, proximo.day - 2, 8, 30),
      );
    });

    test('sin reglas anotadas no hay aviso', () {
      expect(
        PhoneNotificationService.fechaAvisoCiclo(
          CicloMenstrual(inicios: const []),
          DateTime(2026, 11, 5),
        ),
        isNull,
      );
    });
  });
}
