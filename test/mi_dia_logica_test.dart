import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/core/theme.dart';
import 'package:itsmylife/features/mi_dia/constantes_remedios.dart';
import 'package:itsmylife/features/mi_dia/mi_dia_logica.dart';
import 'package:itsmylife/features/mi_dia/pantalla_mi_dia.dart';

/// Domingo 22 de noviembre de 2026, 20:14 (el boceto).
final DateTime kAhora = DateTime(2026, 11, 22, 20, 14);

ElementoTarea tarea(
  String titulo,
  int? hora, [
  int minuto = 0,
  bool hecha = false,
  String? sprite,
]) => ElementoTarea(
  title: titulo,
  icon: Icons.star,
  color: Colors.blue,
  sprite: sprite,
  time: hora == null ? null : TimeOfDay(hour: hora, minute: minuto),
  done: hecha,
);

ItemDelDia item(String titulo, int hora, [int minuto = 0]) =>
    itemDesdeTarea(tarea(titulo, hora, minuto));

DateTime a(int h, int m) => DateTime(2026, 11, 22, h, m);

void main() {
  group('bloques y estados', () {
    test('cortes de bloque: 12:00 y 20:00', () {
      expect(momentoDe(const TimeOfDay(hour: 11, minute: 59)), MomentoDia.manana);
      expect(momentoDe(const TimeOfDay(hour: 12, minute: 0)), MomentoDia.tarde);
      expect(momentoDe(const TimeOfDay(hour: 19, minute: 59)), MomentoDia.tarde);
      expect(momentoDe(const TimeOfDay(hour: 20, minute: 0)), MomentoDia.noche);
      expect(momentoDe(null), MomentoDia.sinHora);
    });

    test('atrasado, pronto (15 min), pendiente y hecho', () {
      expect(estadoDe(item('A', 20, 0), kAhora), EstadoItem.atrasado);
      expect(estadoDe(item('B', 20, 14), kAhora), EstadoItem.pronto);
      expect(estadoDe(item('C', 20, 29), kAhora), EstadoItem.pronto);
      expect(estadoDe(item('D', 20, 30), kAhora), EstadoItem.pendiente);
      expect(
        estadoDe(itemDesdeTarea(tarea('E', 19, 0, true)), kAhora),
        EstadoItem.hecho,
      );
      final evento = itemDesdeEvento(
        EventoCalendario(
          title: 'Cita',
          date: kAhora,
          time: const TimeOfDay(hour: 19, minute: 0),
        ),
      );
      expect(estadoDe(evento, kAhora), EstadoItem.pendiente);
    });

    test('el contador incluye el ítem de la tarjeta urgente ("0 de 4")', () {
      final items = itemsDelDia(
        dia: kAhora,
        ahora: kAhora,
        tareas: [
          tarea('Tomar mis remedios', 20, 0, false, 'remedios'),
          tarea('Cenar', 20, 30),
          tarea('Lavarme los dientes', 22),
          tarea('Ir a dormir', 22, 30),
        ],
        rutinas: const [],
        eventos: const [],
      );
      final urgente = elegirUrgente(items, kAhora);
      expect(urgente!.titulo, 'Tomar mis remedios');
      final noche = agruparEnBloques(items).single;
      expect(noche.momento, MomentoDia.noche);
      expect(textoContador(noche.completados, noche.total), '0 de 4 completadas');
    });

    test('los bloques vacíos no aparecen y "Cuando quiera" va al final', () {
      final bloques = agruparEnBloques([
        item('Tarde', 15),
        itemDesdeTarea(tarea('Sin hora', null)),
        item('Mañana', 8),
      ]);
      expect(bloques.map((b) => b.momento), [
        MomentoDia.manana,
        MomentoDia.tarde,
        MomentoDia.sinHora,
      ]);
    });
  });

  group('tarjeta urgente', () {
    test('remedios atrasados van primero', () {
      final items = [
        item('Cenar', 19, 0),
        itemDesdeTarea(tarea('Tomar mis remedios', 20, 0, false, 'remedios')),
      ];
      expect(elegirUrgente(items, kAhora)!.titulo, 'Tomar mis remedios');
    });

    test('sin remedios: el atrasado más antiguo; si no hay, el "pronto"', () {
      expect(
        elegirUrgente([item('B', 19, 30), item('A', 18, 0)], kAhora)!.titulo,
        'A',
      );
      expect(
        elegirUrgente([item('Luego', 20, 25), item('Lejos', 23)], kAhora)!.titulo,
        'Luego',
      );
      expect(elegirUrgente([item('Lejos', 23)], kAhora), isNull);
    });

    test('pospuesto: sale de la tarjeta 10 min y vuelve como atrasado', () {
      final cenar = item('Cenar', 20, 0);
      final pospuestos = {cenar.id: a(20, 24)};
      expect(elegirUrgente([cenar], kAhora, pospuestos: pospuestos), isNull);
      final despues = elegirUrgente([cenar], a(20, 24), pospuestos: pospuestos);
      expect(despues!.titulo, 'Cenar');
      expect(estadoDe(despues, a(20, 24)), EstadoItem.atrasado);
    });

    test('textos de la píldora con singular y plural', () {
      final ocho = item('Cenar', 20, 0);
      expect(textoPildora(ocho, a(20, 1)), 'Atrasado 1 minuto');
      expect(textoPildora(ocho, a(20, 14)), 'Atrasado 14 minutos');
      expect(textoPildora(ocho, a(21, 5)), 'Atrasado 1 hora 5 minutos');
      expect(textoPildora(ocho, a(22, 0)), 'Atrasado 2 horas');
      expect(textoPildora(ocho, a(19, 48)), 'En 12 minutos');
      expect(textoPildora(ocho, a(20, 0)), 'Ahora');
      expect(subtextoUrgente(ocho, a(20, 14)), 'Eran a las 20:00');
    });

    test('etiquetas de acción', () {
      expect(
        etiquetaAccion(itemDesdeTarea(tarea('Remedio', 8, 0, false, 'remedios'))),
        'Ya los tomé',
      );
      expect(etiquetaAccion(item('Cenar', 20)), 'Ya lo hice');
    });

    test('kMaxAtrasoRemedioMin: sin minutos, sin posponer y aviso médico', () {
      final remedio = itemDesdeTarea(
        tarea('Tomar mis remedios', 17, 0, false, 'remedios'),
      );
      final limite = a(17, 0).add(const Duration(minutes: kMaxAtrasoRemedioMin));
      expect(superoAtrasoMaximo(remedio, limite), isFalse);
      expect(puedePosponer(remedio, limite, 0), isTrue);

      final pasado = limite.add(const Duration(minutes: 1));
      expect(superoAtrasoMaximo(remedio, pasado), isTrue);
      expect(textoPildora(remedio, pasado), 'Atrasado desde las 17:00');
      expect(puedePosponer(remedio, pasado, 0), isFalse);

      // A lo que no es remedio no se le aplica.
      expect(superoAtrasoMaximo(item('Cenar', 17), pasado), isFalse);
    });

    test('kMaxPosponer: al agotarse se oculta "En 10 min"', () {
      final cenar = item('Cenar', 20, 0);
      expect(puedePosponer(cenar, kAhora, kMaxPosponer - 1), isTrue);
      expect(puedePosponer(cenar, kAhora, kMaxPosponer), isFalse);
    });
  });

  group('filas, semana, nombre y voz', () {
    test('texto de las filas', () {
      expect(textoFila(item('Cenar', 20, 30), kAhora, esHoy: true),
          '20:30 · En 16 minutos');
      expect(textoFila(item('Dientes', 22), kAhora, esHoy: true),
          '22:00 · Más tarde');
      expect(textoFila(item('Remedio', 20), kAhora, esHoy: true),
          '20:00 · Atrasado');
      expect(textoFila(item('Otro día', 9), kAhora, esHoy: false), '09:00');
    });

    test('semana de lunes a domingo con abreviaturas legibles', () {
      final semana = diasDeLaSemana(kAhora);
      expect(semana.first, DateTime(2026, 11, 16));
      expect(semana.last, DateTime(2026, 11, 22));
      expect(semana.map(abreviaturaDia),
          ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom']);
      expect(nombreCompletoDia(kAhora), 'domingo 22');
      expect(diasDeLaSemana(kAhora, primerDia: DateTime.sunday).first,
          DateTime(2026, 11, 22));
    });

    test('encabezado de fecha', () {
      expect(textoFechaEncabezado(kAhora), 'Domingo 22 de noviembre · 20:14');
    });

    test('capitalizarNombre', () {
      expect(capitalizarNombre('pamela'), 'Pamela');
      expect(capitalizarNombre('  maría   josé '), 'María José');
      expect(capitalizarNombre(null), '');
    });

    test('resumen para voz', () {
      final remedio = itemDesdeTarea(
        tarea('Tomar mis remedios', 20, 0, false, 'remedios'),
      );
      expect(
        resumenParaVoz(
          nombre: 'pamela',
          urgente: remedio,
          ahora: kAhora,
          completadas: 5,
          total: 9,
        ),
        'Hola, Pamela. Te falta tomar tus remedios, estaban a las 20:00. '
        'Hoy llevas 5 de 9 tareas completadas.',
      );
      expect(
        resumenParaVoz(
          nombre: 'pamela',
          urgente: null,
          ahora: kAhora,
          completadas: 9,
          total: 9,
        ),
        'Hola, Pamela. Vas muy bien. Hoy llevas 9 de 9 completadas.',
      );
    });

    test('otros días: sin tareas; rutinas y eventos de esa fecha', () {
      final manana = DateTime(2026, 11, 23);
      final items = itemsDelDia(
        dia: manana,
        ahora: kAhora,
        tareas: [tarea('Cenar', 20)],
        rutinas: [
          Rutina(title: 'Diaria', type: TipoRutina.diaria, tasks: ['a', 'b']),
          Rutina(
            title: 'Solo domingo',
            type: TipoRutina.semanal,
            weekdays: {DateTime.sunday},
          ),
        ],
        eventos: [
          EventoCalendario(title: 'Dentista', date: manana),
          EventoCalendario(
            title: 'Rutina: Diaria',
            date: manana,
            origen: OrigenDato.rutina,
          ),
        ],
      );
      expect(items.map((i) => i.titulo), ['Diaria', 'Dentista']);
      expect(elegirUrgente(items, kAhora), isNull);
    });

    test('rutina de otro día no arrastra el avance de hoy', () {
      final r = Rutina(title: 'R', type: TipoRutina.diaria, tasks: ['a'])
        ..pasos.first.done = true
        ..diaPasos = dayKey(kAhora);
      expect(itemDesdeRutina(r, kAhora).hecho, isTrue);
      expect(itemDesdeRutina(r, DateTime(2026, 11, 23)).pasosCompletados, 0);
    });
  });

  group('contraste', () {
    test('razonContraste: negro sobre blanco es 21', () {
      expect(razonContraste(Colors.black, Colors.white), closeTo(21, 0.01));
    });

    test('textos de Mi día cumplen 4.5:1 en claro y oscuro', () {
      for (final p in [PaletaMiDia.claro, PaletaMiDia.oscuro]) {
        for (final (texto, fondo) in [
          (p.texto, p.tarjeta),
          (p.secundario, p.tarjeta),
          (p.rojoTexto, p.rojoFondo),
          (p.rojoTexto, p.tarjeta),
          (p.amarilloTexto, p.amarilloFondo),
          (p.amarilloTexto, p.tarjeta),
          (p.verdeTexto, p.verdeFondo),
          (p.azulTexto, p.tarjeta),
        ]) {
          expect(
            razonContraste(texto, fondo),
            greaterThanOrEqualTo(4.5),
            reason: '$texto sobre $fondo',
          );
        }
      }
      expect(razonContraste(Colors.white, kVerdeBoton), greaterThanOrEqualTo(4.5));
      expect(razonContraste(kInk, kAmarilloBoton), greaterThanOrEqualTo(4.5));
      expect(razonContraste(Colors.white, kBlue), greaterThanOrEqualTo(4.5));
    });
  });
}
