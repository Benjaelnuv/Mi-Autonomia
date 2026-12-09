part of 'asistente_screen.dart';

extension _AsistenteContextoLocal on _AsistentePopUpState {
  String? _respuestaDirectaFechaHora(String pregunta) {
    final p = pregunta
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .trim();
    // No intercepta si también pregunta por clima, tareas, calendario o feriados.
    if (p.contains('clima') ||
        p.contains('tiempo') ||
        p.contains('ropa') ||
        p.contains('tarea') ||
        p.contains('feriado') ||
        p.contains('turno') ||
        p.contains('evento')) {
      return null;
    }
    final pideDia = p.contains('que dia es') ||
        p.contains('que fecha es') ||
        p.contains('en que dia estamos') ||
        p.contains('cual es la fecha') ||
        p.contains('dia de hoy') ||
        p.contains('fecha de hoy');
    final pideHora = p.contains('que hora es') ||
        p.contains('hora actual') ||
        p.contains('dime la hora');
    if (!pideDia && !pideHora) return null;

    final ahora = DateTime.now();
    final diaSemana = weekdayNames[ahora.weekday - 1].toLowerCase();
    final mes = monthNames[ahora.month - 1].toLowerCase();
    final hh = ahora.hour.toString().padLeft(2, '0');
    final mm = ahora.minute.toString().padLeft(2, '0');

    if (pideDia && pideHora) {
      return 'Hoy es $diaSemana ${ahora.day} de $mes de ${ahora.year} y son las $hh:$mm.';
    }
    if (pideHora) {
      return 'Son las $hh:$mm.';
    }
    return 'Hoy es $diaSemana ${ahora.day} de $mes de ${ahora.year}.';
  }

  /// Respuesta rápida local para cuando la red está lenta o desconectada.
  String? _respaldoLocal(String pregunta, {ClimaModel? climaConsulta}) {
    String? respaldoLocal;
    final p = pregunta.toLowerCase();
    final clima = climaConsulta ?? _clima;
    if (p.contains('ropa') || p.contains('clima') || p.contains('tiempo')) {
      if (clima != null) {
        final nombreComuna = clima.comuna.isNotEmpty
            ? clima.comuna
            : nombreComunaPorId(_comunaSuscrita);
        final preguntaManana = p.contains('mañana') || p.contains('manana');
        if (preguntaManana) {
          final hoy = DateTime.now();
          final mananaDate = DateTime(hoy.year, hoy.month, hoy.day + 1);
          final diaManana = clima.pronosticoManana(ahora: hoy);
          final nombreDia =
              '${weekdayNames[mananaDate.weekday - 1].toLowerCase()} ${mananaDate.day}';
          if (diaManana != null) {
            respaldoLocal =
                'Mañana $nombreDia en $nombreComuna: ${diaManana.mensaje}, entre ${diaManana.tempMin}° y ${diaManana.tempMax}°. ${diaManana.recomendacion}';
          } else {
            respaldoLocal =
                'Todavía no tengo el pronóstico actualizado para mañana $nombreDia en $nombreComuna.';
          }
        } else {
          final diaHoy = clima.pronosticoHoy();
          final msg = diaHoy?.mensaje ?? clima.mensaje;
          final tMin = diaHoy?.tempMin ?? clima.tempMin;
          final tMax = diaHoy?.tempMax ?? clima.tempMax;
          final rec = diaHoy?.recomendacion ?? clima.recomendacionVestimenta;
          respaldoLocal =
              'Hoy en $nombreComuna el día está $msg, con temperatura entre $tMin° y $tMax°. $rec';
        }
      }
    } else if (p.contains('feriado') || p.contains('festivo')) {
      final hoy = DateTime.now();
      final feriadoHoy = _feriadoEnFecha(hoy);
      final siguiente = _siguienteFeriado();
      if (feriadoHoy != null) {
        respaldoLocal =
            'Hoy es feriado oficial en Chile: ${feriadoHoy.titulo}.';
      } else if (siguiente == null) {
        respaldoLocal =
            'Ahora no tengo el próximo feriado cargado. Podemos revisar el calendario de Mi autonomía.';
      } else {
        final diaSemana = weekdayNames[siguiente.fecha.weekday - 1];
        respaldoLocal =
            'El próximo feriado oficial es ${siguiente.titulo}, el $diaSemana ${siguiente.fecha.day} de ${monthNames[siguiente.fecha.month - 1]}.';
      }
    } else if (p.contains('turno') ||
        p.contains('trabaj') ||
        p.contains('laboral') ||
        p.contains('horario')) {
      respaldoLocal = _resumenTurnosLocal();
    } else if (p.contains('calendario') ||
        p.contains('evento') ||
        p.contains('agenda') ||
        p.contains('planes') ||
        p.contains('compromiso') ||
        p.contains('que tengo') ||
        p.contains('qué tengo')) {
      final hoy = DateTime.now();
      final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
      final evHoy = appState.eventsFor(hoy);
      final turnosHoy = appState.shiftsFor(hoy);
      final feriadoHoy = _feriadoEnFecha(hoy);
      final proximos = appState.calendarEvents.where((e) {
        final f = DateTime(e.date.year, e.date.month, e.date.day);
        return f.isAfter(hoySinHora) &&
            f.isBefore(hoySinHora.add(const Duration(days: 15)));
      }).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

      final partes = <String>[];
      if (feriadoHoy != null) {
        partes.add('Hoy es feriado: ${feriadoHoy.titulo}.');
      }
      if (turnosHoy.isNotEmpty) {
        final listaTurnos = turnosHoy
            .map((t) => '${t.title} (${_rangoHora(t.start, t.end)})')
            .join(', ');
        partes.add('Hoy tienes turno laboral: $listaTurnos.');
      }
      if (evHoy.isNotEmpty) {
        final lista = evHoy.map((e) {
          final h = e.time != null ? ' a las ${_horaTexto(e.time!)}' : '';
          return '${e.title}$h';
        }).join(', ');
        partes.add('Hoy tienes en tu calendario: $lista.');
      }
      if (proximos.isNotEmpty) {
        final listaProx = proximos.take(3).map((e) {
          final h = e.time != null ? ' (${_horaTexto(e.time!)})' : '';
          return '${e.title} el ${e.date.day} de ${monthNames[e.date.month - 1]}$h';
        }).join(', ');
        partes.add('Próximos eventos: $listaProx.');
      }
      respaldoLocal = partes.isEmpty
          ? 'No tienes turnos ni eventos anotados en los próximos días. Tienes el día libre para tus rutinas o descansar.'
          : partes.join(' ');
    } else if (p.contains('panorama') || p.contains('actividad')) {
      respaldoLocal =
          '¡Hoy es un gran día! Puedes dar un paseo por el parque con amigos, escuchar tu música preferida, dibujar o asistir al taller de la fundación.';
    } else if (p.contains('tarea') || p.contains('pendiente')) {
      final pendientes = appState
          .tareasDeHoy()
          .where((tarea) => !tarea.done)
          .toList();
      respaldoLocal = pendientes.isEmpty
          ? 'No tienes tareas pendientes. ¡Muy bien!'
          : 'Te quedan ${pendientes.length} tareas: ${pendientes.map((tarea) => tarea.title).take(3).join(', ')}.';
    } else if (p.contains('ahorro') ||
        p.contains('dinero') ||
        p.contains('billetera')) {
      respaldoLocal =
          'Tienes ${money(appState.saldoBilletera)} en tu billetera y ${money(appState.totalSaved)} guardados en tus deseos.';
    } else if (p.contains('agua') ||
        p.contains('hidrat') ||
        p.contains('sed') ||
        p.contains('litro') ||
        p.contains('vaso')) {
      final vasos = appState.waterGlassesToday;
      final meta = appState.metaVasos;
      final litros = appState.waterLitersToday.toStringAsFixed(2);
      if (appState.limiteAguaAlcanzado) {
        respaldoLocal =
            'Hoy llevas $vasos vasos de agua ($litros L). Precaución: ya llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos, descansa por hoy.';
      } else if (meta > 0 && vasos >= meta) {
        respaldoLocal =
            'Hoy ya cumpliste tu meta: llevas $vasos de $meta vasos de agua ($litros L). ¡Muy bien!';
      } else if (meta > 0) {
        final faltan = meta - vasos;
        respaldoLocal =
            'Hoy llevas $vasos ${vasos == 1 ? "vaso" : "vasos"} de agua ($litros L). Tu meta es $meta vasos, te faltan $faltan.';
      } else {
        respaldoLocal =
            'Hoy llevas $vasos ${vasos == 1 ? "vaso" : "vasos"} de agua ($litros L).';
      }
    } else if (p.contains('seguridad') ||
        p.contains('app rara') ||
        p.contains('aplicaci') ||
        p.contains('descargar') ||
        p.contains('tarjeta') ||
        p.contains('estafa') ||
        p.contains('virus') ||
        p.contains('peligro')) {
      respaldoLocal =
          'Si ves una aplicación rara o te piden dinero, no descargues nada ni pongas tus datos. Cierra esa pantalla y revísalo con tu contacto de emergencia o alguien que tú elijas.';
    }
    return respaldoLocal;
  }

  List<EventoGlobalModel> _proximosFeriados() =>
      proximosFeriadosChile(remotos: _feriados);

  EventoGlobalModel? _siguienteFeriado() {
    final lista = _proximosFeriados();
    return lista.isEmpty ? null : lista.first;
  }

  EventoGlobalModel? _feriadoEnFecha(DateTime fecha) {
    for (final f in _proximosFeriados()) {
      if (f.fecha.year == fecha.year &&
          f.fecha.month == fecha.month &&
          f.fecha.day == fecha.day) {
        return f;
      }
    }
    return null;
  }

  String _horaTexto(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _rangoHora(TimeOfDay? inicio, TimeOfDay? fin) {
    if (inicio == null && fin == null) return 'horario flexible';
    if (inicio != null && fin != null) {
      return 'de ${_horaTexto(inicio)} a ${_horaTexto(fin)}';
    }
    return 'desde ${_horaTexto(inicio ?? fin!)}';
  }

  String _resumenTurnosLocal() {
    final hoy = DateTime.now();
    final feriadoHoy = _feriadoEnFecha(hoy);
    final turnosHoy = appState.shiftsFor(hoy);
    if (turnosHoy.isNotEmpty) {
      final t = turnosHoy.first;
      final notaFeriado = feriadoHoy != null
          ? ' Ojo: hoy es feriado (${feriadoHoy.titulo}), confirma si debes asistir.'
          : '';
      return 'Hoy tienes turno laboral: ${t.title}, ${_rangoHora(t.start, t.end)}.$notaFeriado';
    }

    for (var i = 1; i <= 7; i++) {
      final dia = DateTime(hoy.year, hoy.month, hoy.day + i);
      final turnos = appState.shiftsFor(dia);
      if (turnos.isNotEmpty) {
        final t = turnos.first;
        final nombreDia = i == 1 ? 'mañana' : 'el ${weekdayNames[dia.weekday - 1]} ${dia.day}';
        return 'Hoy no tienes turno. Tu próximo turno laboral es $nombreDia: ${t.title}, ${_rangoHora(t.start, t.end)}.';
      }
    }

    final fijo = appState.workShift;
    if (fijo != null && fijo.weekdays.isNotEmpty) {
      final ordenados = fijo.weekdays.toList()..sort();
      if (fijo.tieneHorariosDistintos) {
        final detalle = ordenados
            .map((d) {
              final nom = weekdayNames[(d - 1).clamp(0, 6)];
              return '$nom ${_rangoHora(fijo.inicioParaDia(d), fijo.finParaDia(d))}';
            })
            .join('; ');
        return 'Tu turno laboral semanal (${fijo.description}) es: $detalle.';
      }
      final dias = ordenados.map((d) => weekdayNames[(d - 1).clamp(0, 6)]).join(', ');
      final uno = ordenados.first;
      return 'Tu turno laboral fijo es ${fijo.description} los días $dias, ${_rangoHora(fijo.inicioParaDia(uno), fijo.finParaDia(uno))}.';
    }

    return 'No tienes turnos laborales guardados todavía. Puedes agregarlos en Mi calendario o en Ajustes.';
  }

  Map<String, dynamic> _crearContexto(
    String pregunta, {
    ClimaModel? climaConsulta,
  }) {
    final consulta = pregunta.toLowerCase();
    final clima = climaConsulta ?? _clima;
    final hoy = DateTime.now();
    final manana = DateTime(hoy.year, hoy.month, hoy.day + 1);
    final horaActual =
        '${hoy.hour.toString().padLeft(2, '0')}:${hoy.minute.toString().padLeft(2, '0')}';
    final fechaHoyLegible =
        '${weekdayNames[hoy.weekday - 1].toLowerCase()} ${hoy.day} de ${monthNames[hoy.month - 1].toLowerCase()} de ${hoy.year}';
    final fechaMananaLegible =
        '${weekdayNames[manana.weekday - 1].toLowerCase()} ${manana.day} de ${monthNames[manana.month - 1].toLowerCase()} de ${manana.year}';

    final contexto = <String, dynamic>{
      'fechaHoyLegible': fechaHoyLegible,
      'fechaMananaLegible': fechaMananaLegible,
      'horaActual': horaActual,
      'instrucciones': [
        'Responde en español de Chile. Máximo 2 frases cortas y directas.',
        'Sin repetir palabras. Sin tecnicismos. Si no sabes, dilo claro.',
        'Trato digno de adulto autónomo (normativa SENADIS): habla en segunda persona directa ("tú"). Nunca uses palabras infantilizantes ni menciones "monitores de apoyo" ni "personas de confianza"; si hace falta ayuda, menciona "tu contacto de emergencia" o "alguien que tú elijas".',
        'Fechas y clima: hoy es $fechaHoyLegible y mañana es $fechaMananaLegible. Si preguntan por el tiempo de mañana, usa estrictamente clima.manana (nunca uses fechas pasadas ni digas que ayer es mañana).',
        'Vestimenta (Lectura Fácil SENADIS): di literalmente qué prendas ponerse y cómo usarlas (ej. polera manga corta, pantalón largo, chaqueta cerrada, llevar paraguas en la mochila).',
        'Agua: usa solo la meta de vasos que eligió la persona (dato metaVasos) y recuerda el límite máximo seguro de 12 vasos diarios (3,0 L). No des cantidades médicas.',
        'Turnos y feriados: considera siempre turnosLaborales, feriadoHoy, proximoFeriado y proximosFeriados para responder cuándo trabaja o cuándo es feriado.',
        'Seguridad digital: si preguntan por apps raras, links extraños o dinero, advierte no descargar nada ni dar claves, cerrar esa pantalla y revisarlo con su contacto de emergencia o alguien que elija.',
      ],
    };

    if (clima != null) {
      final diaHoy = clima.pronosticoHoy(ahora: hoy);
      final diaManana = clima.pronosticoManana(ahora: hoy);
      final proximos = clima.proximosDiasDesde(ahora: hoy);
      final nombreComuna = clima.comuna.isNotEmpty
          ? clima.comuna
          : nombreComunaPorId(_comunaSuscrita);

      contexto['clima'] = {
        'comuna': nombreComuna,
        'fecha': diaHoy?.fecha ?? clima.fecha,
        'probabilidadLluvia': diaHoy?.probLluvia ?? clima.probLluvia,
        'temperaturaMaxima': diaHoy?.tempMax ?? clima.tempMax,
        'temperaturaMinima': diaHoy?.tempMin ?? clima.tempMin,
        'mensaje': diaHoy?.mensaje ?? clima.mensaje,
        'recomendacionVestimenta':
            diaHoy?.recomendacion ?? clima.recomendacionVestimenta,
        if (diaManana != null)
          'manana': {
            'dia': fechaMananaLegible,
            'fecha': diaManana.fecha,
            'probabilidadLluvia': diaManana.probLluvia,
            'temperaturaMaxima': diaManana.tempMax,
            'temperaturaMinima': diaManana.tempMin,
            'mensaje': diaManana.mensaje,
            'recomendacion': diaManana.recomendacion,
          },
        'proximosDias': [
          for (final dia in proximos)
            {
              'dia': dia.fechaFormateada,
              'fecha': dia.fecha,
              'temperaturaMaxima': dia.tempMax,
              'temperaturaMinima': dia.tempMin,
              'mensaje': dia.mensaje,
              'recomendacion': dia.recomendacion,
            },
        ],
      };
    }

    final tareasHoy = appState.tareasDeHoy(ahora: hoy);
    contexto['tareas'] = {
      'total': tareasHoy.length,
      'completadas': tareasHoy.where((t) => t.done).length,
      'pendientes': [
        for (final tarea in tareasHoy.where((t) => !t.done)) tarea.title,
      ],
    };

    final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
    final eventosHoy = appState.eventsFor(hoy);
    final proximosEventos = appState.calendarEvents.where((e) {
      final f = DateTime(e.date.year, e.date.month, e.date.day);
      return f.isAfter(hoySinHora) &&
          f.isBefore(hoySinHora.add(const Duration(days: 8)));
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    contexto['calendario'] = <String, dynamic>{
      'eventosHoy': [
        for (final evento in eventosHoy)
          {
            'titulo': evento.title,
            'hora': evento.time == null
                ? 'Todo el día'
                : '${evento.time!.hour.toString().padLeft(2, '0')}:'
                      '${evento.time!.minute.toString().padLeft(2, '0')}',
            'descripcion': evento.description ?? '',
          },
      ],
      'proximosDias': [
        for (final evento in proximosEventos.take(8))
          {
            'titulo': evento.title,
            'fecha':
                '${evento.date.day} de ${monthNames[evento.date.month - 1]}',
            'hora': evento.time == null
                ? 'Todo el día'
                : '${evento.time!.hour.toString().padLeft(2, '0')}:'
                      '${evento.time!.minute.toString().padLeft(2, '0')}',
          },
      ],
      'rutinas': [
        for (final r in appState.routines)
          {
            'nombre': r.title,
            'hora': r.time != null
                ? '${r.time!.hour.toString().padLeft(2, '0')}:${r.time!.minute.toString().padLeft(2, '0')}'
                : 'Horario flexible',
            'pasos': r.tasks,
          },
      ],
    };

    contexto['alimentacion'] = {
      'comidasRegistradasHoy': appState.mealsToday.length,
      'dulcesHoy': appState.sweetsToday,
      'limiteDulces': EstadoAplicacion.sweetLimit,
      'vasosAguaHoy': appState.waterGlassesToday,
      'litrosAguaHoy': appState.waterLitersToday,
      'metaVasos': appState.metaVasos,
    };

    contexto['ahorros'] = {
      'billetera': appState.saldoBilletera,
      'guardadoEnDeseos': appState.totalSaved,
    };

    final turnosHoy = appState.shiftsFor(hoy);
    final proximosTurnos = <Map<String, dynamic>>[];
    for (var i = 1; i <= 7; i++) {
      final dia = DateTime(hoy.year, hoy.month, hoy.day + i);
      for (final turno in appState.shiftsFor(dia)) {
        proximosTurnos.add({
          'titulo': turno.title,
          'fecha':
              '${weekdayNames[dia.weekday - 1]} ${dia.day} de ${monthNames[dia.month - 1]}',
          'horario': _rangoHora(turno.start, turno.end),
        });
      }
    }
    final fijo = appState.workShift;
    final datosTurnos = <String, dynamic>{
      'turnosHoy': [
        for (final t in turnosHoy)
          {'titulo': t.title, 'horario': _rangoHora(t.start, t.end)},
      ],
      'proximosTurnos': proximosTurnos,
      if (fijo != null)
        'turnoFijo': {
          'descripcion': fijo.description,
          'dias': [
            for (final d in (fijo.weekdays.toList()..sort()))
              weekdayNames[(d - 1).clamp(0, 6)],
          ],
          'horario': _rangoHora(fijo.start, fijo.end),
          if (fijo.tieneHorariosDistintos)
            'horariosPorDia': {
              for (final d in (fijo.weekdays.toList()..sort()))
                weekdayNames[(d - 1).clamp(0, 6)]: _rangoHora(
                  fijo.inicioParaDia(d),
                  fijo.finParaDia(d),
                ),
            },
          'flexible': fijo.flexible,
        },
    };
    contexto['turnosLaborales'] = datosTurnos;
    (contexto['calendario'] as Map<String, dynamic>)['turnosLaborales'] =
        datosTurnos;

    final feriadoHoy = _feriadoEnFecha(hoy);
    if (feriadoHoy != null) {
      contexto['feriadoHoy'] = feriadoHoy.titulo;
      (contexto['calendario'] as Map<String, dynamic>)['feriadoHoy'] =
          feriadoHoy.titulo;
    }

    // Logro cruzado del día (agua ≥ 8 vasos y cero dulces).
    contexto['logroCruzadoHoy'] = appState.ahorroYSaludHoy;
    contexto['fechaActual'] =
        '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}-${hoy.day.toString().padLeft(2, '0')}';

    final proximosFeriados = _proximosFeriados();
    if (proximosFeriados.isNotEmpty) {
      final siguienteFeriado = proximosFeriados.first;
      final datosFeriado = {
        'titulo': siguienteFeriado.titulo,
        'fecha':
            '${siguienteFeriado.fecha.year}-'
            '${siguienteFeriado.fecha.month.toString().padLeft(2, '0')}-'
            '${siguienteFeriado.fecha.day.toString().padLeft(2, '0')}',
        'fechaLegible':
            '${siguienteFeriado.fecha.day} de ${monthNames[siguienteFeriado.fecha.month - 1]} de ${siguienteFeriado.fecha.year}',
      };
      contexto['proximoFeriado'] = datosFeriado;
      (contexto['calendario'] as Map<String, dynamic>)['proximoFeriado'] =
          datosFeriado;
      contexto['proximosFeriados'] = [
        for (final f in proximosFeriados.take(3))
          {
            'titulo': f.titulo,
            'fecha':
                '${f.fecha.year}-${f.fecha.month.toString().padLeft(2, '0')}-${f.fecha.day.toString().padLeft(2, '0')}',
            'fechaLegible':
                '${f.fecha.day} de ${monthNames[f.fecha.month - 1]} de ${f.fecha.year}',
          },
      ];
    }

    contexto['consultaRelacionada'] = consulta;

    return contexto;
  }
}
