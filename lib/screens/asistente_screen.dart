import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../data/comunas_santiago.dart';
import '../data/feriados_chile.dart';
import '../features/asistente/acciones_asistente.dart';
import '../features/asistente/respuesta_asistente.dart';
import '../models/clima_model.dart';
import '../models/evento_global_model.dart';
import '../services/asistente_service.dart';
import '../services/firestore_service.dart';
import '../shared/base/base.dart';

/// Abre el asistente como un Pop-Up / Modal interactivo sobre la pantalla actual.
Future<void> mostrarAsistentePopUp(BuildContext context) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (context) => const AsistentePopUp(),
  );
}

/// Pantalla completa de respaldo que envuelve el mismo componente interactivo.
class AsistenteScreen extends StatelessWidget {
  const AsistenteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7FF),
      appBar: AppBar(
        title: const Text(
          'Mi Asistente',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
        ),
        backgroundColor: const Color(0xFF009DFF),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: const SafeArea(child: AsistentePopUp(esPantallaCompleta: true)),
    );
  }
}

/// Widget interactivo del Asistente (sirve como Pop-Up Modal o vista completa).
class AsistentePopUp extends StatefulWidget {
  const AsistentePopUp({
    super.key,
    this.esPantallaCompleta = false,
    this.asistente,
    this.climaStream,
    this.feriadosStream,
    this.estadoConexion,
  });

  final bool esPantallaCompleta;

  /// Opcionales, para pruebas. Si no se entregan, se usan el servicio real y
  /// los datos de Firestore.
  final AsistenteService? asistente;
  final Stream<ClimaModel?>? climaStream;
  final Stream<List<EventoGlobalModel>>? feriadosStream;
  final ValueListenable<bool>? estadoConexion;

  @override
  State<AsistentePopUp> createState() => _AsistentePopUpState();
}

class _AsistentePopUpState extends State<AsistentePopUp> {
  late final AsistenteService _asistente =
      widget.asistente ?? AsistenteService();
  FirestoreService? _firestore;
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  StreamSubscription<ClimaModel?>? _climaSubscription;
  StreamSubscription<List<EventoGlobalModel>>? _feriadosSubscription;
  ClimaModel? _clima;
  String _comunaSuscrita = appState.comuna;
  List<EventoGlobalModel> _feriados = const [];
  /// Puente Billetera ➔ Salud ➔ Asistente: el saludo felicita el
  /// autocuidado del día cuando corresponde.
  static const saludoLogroCruzado =
      '¡Qué gran día! Cuidaste tu dinero y cumpliste tu meta de agua. '
      '¡Muy bien! 💧🪙';
  static const saludoBase =
      '¡Hola! Soy tu asistente. Puedes escribir, hablar por voz o tocar '
      'un botón.';

  /// Respuesta del modo manual cuando no hay un dato local para la pregunta.
  static const sinRespuestaManual =
      'Sin internet puedo contarte de tus tareas, tu calendario, el agua, '
      'tu dinero, el clima y los feriados. Toca uno de los botones.';

  late final ValueListenable<bool> _conexion =
      widget.estadoConexion ?? EstadoConexion.instancia;
  bool _sinConexionEnConsulta = false;

  bool get _sinConexion => !_conexion.value || _sinConexionEnConsulta;

  void _alCambiarConexion() {
    if (!mounted) return;
    if (_conexion.value) _sinConexionEnConsulta = false;
    setState(() {});
  }

  /// El asistente usa internet solo con permiso y fuera del modo manual.
  bool get _usarInternet =>
      appState.asistenteConsentimiento && !appState.asistenteModoManual;

  late String _mensaje = appState.ahorroYSaludHoy
      ? saludoLogroCruzado
      : saludoBase;
  String? _preguntaUsuario;
  bool _cargando = false;
  bool _escuchando = false;
  bool _vozActiva = false;
  double _nivelVoz = 0.0;
  String _textoParcialVoz = '';
  TipoFallo? _fallo;
  AccionAsistente? _accionPendiente;
  Timer? _timerEscucha;

  @override
  void initState() {
    super.initState();
    if (appState.ahorroYSaludHoy) {
      HapticFeedback.mediumImpact();
      if (appState.accessibilityAutoRead) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _asistente.hablar(_mensaje);
        });
      }
    }
    _suscribirClima(appState.comuna, usarInyectado: true);
    appState.addListener(_alCambiarEstadoApp);
    _conexion.addListener(_alCambiarConexion);
    if (widget.estadoConexion == null) {
      unawaited(EstadoConexion.instancia.revisar());
    }
    final eventosStream =
        widget.feriadosStream ??
        (_firestore ??= FirestoreService()).streamEventos();
    _feriadosSubscription = eventosStream.listen(
      (eventos) {
        if (!mounted) return;
        setState(() {
          _feriados = [
            for (final evento in eventos)
              if (evento.tipo.toLowerCase().trim() == 'feriado') evento,
          ];
        });
      },
      onError: (_) {
        // El asistente conserva el respaldo local si Firebase no responde.
      },
    );
  }

  void _suscribirClima(String comunaId, {bool usarInyectado = false}) {
    _comunaSuscrita = comunaId;
    _climaSubscription?.cancel();
    final stream = (usarInyectado && widget.climaStream != null)
        ? widget.climaStream!
        : (_firestore ??= FirestoreService()).streamClima(comunaId);
    _climaSubscription = stream.listen(
      (clima) {
        if (!mounted) return;
        setState(() => _clima = clima);
      },
      onError: (_) {
        // Sin clima, el asistente sigue funcionando.
      },
    );
  }

  void _alCambiarEstadoApp() {
    if (!mounted) return;
    if (widget.climaStream == null && appState.comuna != _comunaSuscrita) {
      _suscribirClima(appState.comuna);
    }
    setState(() {});
  }

  Future<void> _consultar(String pregunta) async {
    if (_cargando) return;
    HapticFeedback.lightImpact();

    final accion = detectarAccionAsistente(pregunta);
    if (accion != null) {
      await _asistente.detenerVoz();
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _fallo = null;
        _preguntaUsuario = pregunta;
        _accionPendiente = accion;
        _mensaje = accion.propuestaRespuesta;
      });
      if (appState.accessibilityAutoRead) {
        await _asistente.hablar(accion.propuestaRespuesta);
      }
      return;
    }

    setState(() {
      _cargando = true;
      _fallo = null;
      _accionPendiente = null;
      _preguntaUsuario = pregunta;
    });

    String? respuesta;
    TipoFallo? fallo;
    try {
      await _asistente.detenerVoz();
      if (!mounted) return;

      // Preguntas directas sobre la fecha, día de la semana u hora actual:
    // se responden al instante con el reloj real del teléfono para evitar
    // errores de zona horaria o confusiones del modelo.
    final respuestaFechaHora = _respuestaDirectaFechaHora(pregunta);
    if (respuestaFechaHora != null) {
      setState(() {
        _preguntaUsuario = pregunta;
        _mensaje = respuestaFechaHora;
        _cargando = false;
        _fallo = null;
        _accionPendiente = null;
      });
      if (appState.accessibilityAutoRead) {
        unawaited(_asistente.hablar(respuestaFechaHora));
      }
      return;
    }

    // Si la pregunta menciona otra comuna de Santiago, cargamos su clima
      // desde Firestore para responder con datos de esa comuna.
      ClimaModel? climaConsulta = _clima;
      final comunaMencionada = detectarComunaEnTexto(pregunta);
      if (comunaMencionada != null &&
          comunaMencionada.id != _comunaSuscrita &&
          widget.climaStream == null) {
        try {
          final remoto = await (_firestore ??= FirestoreService())
              .obtenerClima(comunaMencionada.id);
          if (remoto != null) climaConsulta = remoto;
        } catch (_) {
          // Si falla la consulta puntual, conserva el clima de la comuna activa.
        }
      }
      if (!mounted) return;

      // Si preguntó por feriados y Firestore aún no emitió eventos, intentamos
      // una lectura puntual antes de usar el respaldo oficial de Chile.
      if (pregunta.toLowerCase().contains('feriado') &&
          _feriados.isEmpty &&
          widget.feriadosStream == null) {
        try {
          final eventos =
              await (_firestore ??= FirestoreService()).obtenerEventos();
          if (mounted && eventos.isNotEmpty) {
            _feriados = [
              for (final e in eventos)
                if (e.tipo.toLowerCase().trim() == 'feriado') e,
            ];
          }
        } catch (_) {
          // Usa el respaldo oficial local de feriados de Chile.
        }
      }
      if (!mounted) return;

      final pLower = pregunta.toLowerCase();
      if (pLower.contains('agua') ||
          pLower.contains('hidrat') ||
          pLower.contains('sed') ||
          pLower.contains('litro') ||
          pLower.contains('vaso')) {
        await appState.recargarComidasDesdeDisco();
        if (!mounted) return;
      }

      final respaldoLocal = _respaldoLocal(pregunta, climaConsulta: climaConsulta);
      final esDatoPersonalTiempoReal =
          _esConsultaDatosLocalesTiempoReal(pregunta);
      if (esDatoPersonalTiempoReal && respaldoLocal != null) {
        // Los datos propios del teléfono (calendario, turnos, agua, tareas y
        // billetera) siempre se responden directo desde appState en tiempo real.
        respuesta = _sinConexion
            ? 'Sin conexión (datos de tu teléfono): $respaldoLocal'
            : respaldoLocal;
      } else if (!_conexion.value) {
        // Sin internet confirmado: no se consultan ni inventan datos actualizados
        // (como clima, panoramas o noticias) para evitar alucinaciones.
        fallo = TipoFallo.sinConexion;
      } else if (!_usarInternet) {
        // Modo manual: nada sale del teléfono.
        respuesta = respaldoLocal ?? sinRespuestaManual;
      } else {
        final resultado = await _asistente.consultar(
          pregunta,
          contexto: _crearContexto(pregunta, climaConsulta: climaConsulta),
        );
        if (!mounted) return;
        switch (resultado) {
          case ConsultaExitosa(:final texto):
            _sinConexionEnConsulta = false;
            final lower = texto.toLowerCase();
            final sinInfoRemota =
                lower.contains('no tengo esa información') ||
                lower.contains('no tengo esa informacion') ||
                lower.contains('no tengo acceso') ||
                lower.contains('no tengo el registro') ||
                lower.contains('no tengo registro') ||
                lower.contains('no puedo acceder') ||
                lower.contains('no puedo ver') ||
                lower.contains('no cuento con esa información');
            respuesta = (sinInfoRemota && respaldoLocal != null)
                ? respaldoLocal
                : texto;
          case ConsultaFallida(:final tipo):
            if (tipo == TipoFallo.sinConexion) {
              // Marca sin conexión de inmediato y evita entregar clima en caché
              // o respuestas genéricas como si fueran datos actualizados.
              _sinConexionEnConsulta = true;
              fallo = TipoFallo.sinConexion;
            } else if (respaldoLocal != null) {
              respuesta = respaldoLocal;
            } else {
              fallo = tipo;
            }
        }
      }
    } catch (error) {
      debugPrint('Asistente: error al consultar ($error).');
      fallo = TipoFallo.respuestaInvalida;
    } finally {
      if (mounted) {
        final textoFinal = respuesta;
        final falloFinal = textoFinal == null
            ? (fallo ?? TipoFallo.respuestaInvalida)
            : null;
        setState(() {
          _cargando = false;
          _fallo = falloFinal;
          if (textoFinal != null) _mensaje = textoFinal;
        });
      }
    }

    if (!mounted) return;
    final texto = respuesta;
    final tipoFallo = _fallo;
    if (texto == null) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    if (appState.accessibilityAutoRead) {
      await _asistente.hablar(
        texto ?? mensajeDeFallo(tipoFallo ?? TipoFallo.respuestaInvalida),
      );
    }
  }

  void _reintentar() {
    final pregunta = _preguntaUsuario;
    if (pregunta == null || pregunta.trim().isEmpty) return;
    _sinConexionEnConsulta = false;
    _consultar(pregunta);
  }

  Future<void> _confirmarAccionPendiente() async {
    final accion = _accionPendiente;
    if (accion == null) return;
    HapticFeedback.mediumImpact();
    var resultadoTexto = accion.mensajeConfirmado;
    switch (accion) {
      case AccionAgregarAgua(:final vasos):
        var agregados = 0;
        for (var i = 0; i < vasos; i++) {
          if (appState.limiteAguaAlcanzado) break;
          appState.registrarVasoDeAgua();
          agregados++;
        }
        if (agregados == 0) {
          resultadoTexto =
              'Precaución: ya llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos de agua (3,0 L). Descansa del agua por hoy.';
        } else if (appState.limiteAguaAlcanzado) {
          resultadoTexto =
              'Anoté $agregados ${agregados == 1 ? "vaso" : "vasos"}. Precaución: ya llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos (3,0 L).';
        } else if (appState.precaucionMuchaAgua) {
          resultadoTexto =
              '${accion.mensajeConfirmado} Precaución: ya llevas ${appState.waterGlassesToday} vasos hoy, no tomes de más si no tienes sed.';
        }
      case AccionAgregarTarea(:final titulo, :final hora):
        appState.addTask(
          ElementoTarea(
            title: titulo,
            icon: Icons.task_alt_rounded,
            color: kBlue,
            time: hora,
          ),
        );
      case AccionRegistrarGasto(:final monto, :final motivo):
        final ok = appState.retirarDinero(monto.toDouble(), motivo);
        if (!ok) {
          resultadoTexto =
              'No tienes suficiente dinero en tu billetera para anotar ese gasto de ${money(monto.toDouble())}.';
        }
      case AccionRegistrarIngreso(:final monto, :final motivo):
        appState.agregarSueldo(monto.toDouble(), motivo);
    }
    appState.actualizarWidgetAndroid();
    if (!mounted) return;
    setState(() {
      _accionPendiente = null;
      _mensaje = resultadoTexto;
    });
    if (appState.accessibilityAutoRead) {
      await _asistente.hablar(resultadoTexto);
    }
  }

  bool _esConsultaDatosLocalesTiempoReal(String pregunta) {
    final p = pregunta.toLowerCase();
    return p.contains('agua') ||
        p.contains('hidrat') ||
        p.contains('litro') ||
        p.contains('vaso') ||
        p.contains('feriado') ||
        p.contains('festivo') ||
        p.contains('calendario') ||
        p.contains('evento') ||
        p.contains('agenda') ||
        p.contains('compromiso') ||
        p.contains('que tengo') ||
        p.contains('qué tengo') ||
        p.contains('turno') ||
        p.contains('trabaj') ||
        p.contains('laboral') ||
        p.contains('tarea') ||
        p.contains('pendiente') ||
        p.contains('ahorro') ||
        p.contains('dinero') ||
        p.contains('billetera');
  }

  /// Responde de forma exacta e instantánea preguntas directas de día/fecha/hora
  /// usando el reloj local del dispositivo (sin riesgo de desfase UTC ni error del LLM).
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
      final pendientes = appState.tasks.where((tarea) => !tarea.done).toList();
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

  Future<void> _escucharPregunta() async {
    if (_cargando) return;
    // Si ya estaba escuchando y la persona toca de nuevo: envía lo captado o cancela.
    if (_escuchando) {
      HapticFeedback.selectionClick();
      final textoCaptado = _textoParcialVoz.trim();
      _timerEscucha?.cancel();
      await _asistente.detenerEscucha();
      if (!mounted) return;
      setState(() {
        _escuchando = false;
        _vozActiva = false;
        _nivelVoz = 0.0;
        _textoParcialVoz = '';
      });
      if (textoCaptado.isNotEmpty) {
        await _consultar(textoCaptado);
      }
      return;
    }

    HapticFeedback.mediumImpact();
    // Detiene cualquier lectura previa para no escucharse a sí mismo.
    await _asistente.detenerVoz();
    if (!mounted) return;
    setState(() {
      _escuchando = true;
      _vozActiva = false;
      _nivelVoz = 0.0;
      _textoParcialVoz = '';
    });

    final iniciado = await _asistente.escuchar(
      (pregunta) async {
        _timerEscucha?.cancel();
        if (!mounted) return;
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivelVoz = 0.0;
          _textoParcialVoz = '';
        });
        await _consultar(pregunta);
      },
      onPartial: (parcial) {
        if (!mounted || !_escuchando) return;
        if (parcial != _textoParcialVoz) {
          setState(() => _textoParcialVoz = parcial);
        }
      },
      onActividadVoz: (hablando, nivel) {
        if (!mounted || !_escuchando) return;
        if (hablando != _vozActiva || (nivel - _nivelVoz).abs() > 0.08) {
          setState(() {
            _vozActiva = hablando;
            _nivelVoz = nivel;
          });
        }
      },
      onFinalizadoSinTexto: () {
        _timerEscucha?.cancel();
        if (!mounted) return;
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivelVoz = 0.0;
          _textoParcialVoz = '';
          _mensaje =
              'No escuché tu voz. Toca «Hablar por voz» cuando quieras intentar de nuevo.';
        });
      },
    );
    if (!mounted) return;
    if (iniciado) {
      _timerEscucha?.cancel();
      _timerEscucha = Timer(const Duration(seconds: 26), () {
        if (!mounted || !_escuchando) return;
        unawaited(_asistente.detenerEscucha());
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivelVoz = 0.0;
          _textoParcialVoz = '';
        });
      });
    } else {
      setState(() {
        _escuchando = false;
        _vozActiva = false;
        _nivelVoz = 0.0;
        _textoParcialVoz = '';
        _mensaje = 'No pude activar el micrófono. Revisa el permiso de voz.';
      });
      HapticFeedback.heavyImpact();
    }
  }

  @override
  void dispose() {
    appState.removeListener(_alCambiarEstadoApp);
    _conexion.removeListener(_alCambiarConexion);
    _timerEscucha?.cancel();
    _climaSubscription?.cancel();
    _feriadosSubscription?.cancel();
    _asistente.detenerVoz();
    if (widget.asistente == null) _asistente.cerrar();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _enfocarTeclado() {
    HapticFeedback.selectionClick();
    _inputFocusNode.requestFocus();
  }

  void _enviarTextoTeclado() {
    final texto = _inputController.text.trim();
    if (texto.isEmpty || _cargando) return;
    _inputController.clear();
    _inputFocusNode.unfocus();
    _consultar(texto);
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
      final dias = (fijo.weekdays.toList()..sort())
          .map((d) => weekdayNames[(d - 1).clamp(0, 6)])
          .join(', ');
      return 'Tu turno laboral fijo es ${fijo.description} los días $dias, ${_rangoHora(fijo.start, fijo.end)}.';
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

    contexto['tareas'] = {
      'total': appState.tasks.length,
      'completadas': appState.tasksDone,
      'pendientes': [
        for (final tarea in appState.tasks.where((t) => !t.done)) tarea.title,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = appState.accessibilityReduceMotion;
    final size = MediaQuery.of(context).size;
    final viewInsets = MediaQuery.of(context).viewInsets;
    final maxHeight = widget.esPantallaCompleta
        ? size.height
        : (size.height - viewInsets.bottom) * 0.90;

    Widget contenido = Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101522) : const Color(0xFFF0F7FF),
        borderRadius: widget.esPantallaCompleta
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: widget.esPantallaCompleta
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, -6),
                ),
              ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Barra de arrastre y botón de cerrar (solo en Pop-up)
          if (!widget.esPantallaCompleta) ...[
            const SizedBox(height: 12),
            Container(
              width: 46,
              height: 5,
              decoration: BoxDecoration(
                color: isDark ? Colors.white30 : Colors.black26,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.support_agent_rounded,
                          color: AppTokens.azul,
                          size: 28,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: NoSplitText(
                            'Mi asistente',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppTokens.azul,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_rounded, size: 30),
                    tooltip: 'Cerrar',
                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                  ),
                ],
              ),
            ),
          ],

          // Lista desplazable con avatar animado, respuesta y botones
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                if (_sinConexion) ...[
                  Container(
                    key: const Key('asistente_banner_sin_conexion'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF451A03)
                          : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFD97706),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          color: isDark
                              ? const Color(0xFFFBBF24)
                              : const Color(0xFFB45309),
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              NoSplitText(
                                'Sin conexión a internet',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: isDark
                                      ? const Color(0xFFFDE68A)
                                      : const Color(0xFF78350F),
                                ),
                              ),
                              const SizedBox(height: 2),
                              NoSplitText(
                                'Solo puedo responder con los datos guardados en tu teléfono (tareas, agua, billetera y calendario). No puedo consultar clima ni datos actualizados de internet.',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF78350F),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                // Avatar con animación suave de flotación / respiración
                Center(
                  child: _GatitoAvatarAnimado(
                    cargando: _cargando,
                    escuchando: _escuchando,
                    reduceMotion: reduceMotion,
                  ),
                ),
                const SizedBox(height: 16),

                // Tarjeta de diálogo interactiva con animación
                AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  child: _BocadilloDialogo(
                    key: ValueKey(
                      '$_cargando-$_escuchando-$_fallo-$_mensaje-$_preguntaUsuario',
                    ),
                    cargando: _cargando,
                    escuchando: _escuchando,
                    vozActiva: _vozActiva,
                    nivelVoz: _nivelVoz,
                    textoParcialVoz: _textoParcialVoz,
                    fallo: _fallo,
                    onReintentar: _cargando ? null : _reintentar,
                    mensaje: _mensaje,
                    preguntaUsuario: _preguntaUsuario,
                    reduceMotion: reduceMotion,
                    onEscuchar: () {
                      HapticFeedback.selectionClick();
                      _asistente.hablar(_mensaje);
                    },
                    onHablar: _cargando ? null : _escucharPregunta,
                    onEscribir: _cargando ? null : _enfocarTeclado,
                  ),
                ),

                if (_accionPendiente != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _accionPendiente!.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _accionPendiente!.color,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.icon(
                          key: const Key('asistente_confirmar_accion'),
                          onPressed: _confirmarAccionPendiente,
                          style: FilledButton.styleFrom(
                            backgroundColor: _accionPendiente!.color,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 56),
                          ),
                          icon: Icon(_accionPendiente!.icono, size: 26),
                          label: NoSplitText(
                            _accionPendiente!.etiquetaBoton,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const Key('asistente_cancelar_accion'),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _accionPendiente = null;
                              _mensaje = 'Entendido, no anoté nada.';
                            });
                          },
                          child: const Text(
                            'No, cancelar',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Botones interactivos de acción rápida con animación de toque
                _BotonAsistenteInteractivo(
                  icono: Icons.checkroom_rounded,
                  color: const Color(0xFFC2410C),
                  texto: '¿Qué ropa me pongo hoy?',
                  reduceMotion: reduceMotion,
                  onTap: () {
                    final comuna = _clima?.comuna.isNotEmpty == true
                        ? _clima!.comuna
                        : nombreComunaPorId(appState.comuna);
                    _consultar(
                      'Dime qué ropa ponerme hoy según el clima de $comuna.',
                    );
                  },
                ),
                const SizedBox(height: 14),
                _BotonAsistenteInteractivo(
                  icono: Icons.directions_walk_rounded,
                  color: const Color(0xFF047857),
                  texto: '¿Qué panorama puedo hacer?',
                  reduceMotion: reduceMotion,
                  onTap: () => _consultar(
                    'Recomiéndame una actividad entretenida, segura y gratuita para hoy.',
                  ),
                ),
                const SizedBox(height: 14),
                _BotonAsistenteInteractivo(
                  icono: Icons.calendar_month_rounded,
                  color: const Color(0xFFA16207),
                  texto: '¿Qué tengo en mi calendario?',
                  reduceMotion: reduceMotion,
                  onTap: () => _consultar(
                    'Dime qué eventos y actividades tengo programadas en mi calendario.',
                  ),
                ),
                const SizedBox(height: 14),
                _BotonAsistenteInteractivo(
                  icono: Icons.water_drop_rounded,
                  color: const Color(0xFF0369A1),
                  texto: '¿Cómo voy con mi meta de agua?',
                  reduceMotion: reduceMotion,
                  onTap: () => _consultar(
                    'Dime cuántos vasos de agua tomé hoy y si cumplo mi meta.',
                  ),
                ),
                const SizedBox(height: 14),
                _BotonAsistenteInteractivo(
                  icono: Icons.celebration_rounded,
                  color: const Color(0xFF6D28D9),
                  texto: '¿Cuándo es feriado?',
                  reduceMotion: reduceMotion,
                  onTap: () => _consultar(
                    'Dime cuál es el próximo feriado oficial en Chile.',
                  ),
                ),
                const SizedBox(height: 14),
                _BotonAsistenteInteractivo(
                  icono: Icons.security_rounded,
                  color: const Color(0xFF475569),
                  texto: '¿Cómo cuidar mi celular y apps?',
                  reduceMotion: reduceMotion,
                  onTap: () => _consultar(
                    '¿Qué debo hacer si veo una aplicación desconocida o rara en mi celular?',
                  ),
                ),
                ],
              ),
            ),
          ),

          // Campo de texto accesible para conectar con el teclado
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF161F2E) : Colors.white,
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white12 : Colors.grey.shade300,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    textField: true,
                    label: 'Escribe tu pregunta para el asistente',
                    child: TextField(
                      controller: _inputController,
                      focusNode: _inputFocusNode,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _enviarTextoTeclado(),
                      style: TextStyle(
                        fontSize: 17,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Icons.keyboard_rounded,
                          color: Color(0xFF009DFF),
                          size: 24,
                        ),
                        hintText: 'Escribe tu pregunta aquí',
                        hintStyle: TextStyle(
                          fontSize: 17,
                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF222F3E)
                            : const Color(0xFFF1F5F9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _cargando ? null : _enviarTextoTeclado,
                  icon: const Icon(Icons.send_rounded, size: 22),
                  tooltip: 'Enviar pregunta escrita',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF009DFF),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(56, 56),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return widget.esPantallaCompleta
        ? contenido
        : Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: contenido,
          );
  }
}

/// Avatar con animación sutil de flotación y resplandor al pensar o escuchar.
class _GatitoAvatarAnimado extends StatefulWidget {
  const _GatitoAvatarAnimado({
    required this.cargando,
    required this.escuchando,
    required this.reduceMotion,
  });

  final bool cargando;
  final bool escuchando;
  final bool reduceMotion;

  @override
  State<_GatitoAvatarAnimado> createState() => _GatitoAvatarAnimadoState();
}

class _GatitoAvatarAnimadoState extends State<_GatitoAvatarAnimado>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulso;

  bool get _debeAnimar =>
      !widget.reduceMotion && (widget.escuchando || widget.cargando);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulso = Tween<double>(
      begin: 1.0,
      end: 1.06,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    if (_debeAnimar) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _GatitoAvatarAnimado oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_debeAnimar) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else if (_controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cuerpo = _buildContainer(0, 1.0);
    if (!_debeAnimar) {
      return RepaintBoundary(child: cuerpo);
    }
    return RepaintBoundary(
      child: ScaleTransition(
        scale: _pulso,
        child: cuerpo,
      ),
    );
  }

  Widget _buildContainer(double dy, double scale) {
    final colorBorde = widget.escuchando
        ? Colors.redAccent
        : widget.cargando
        ? Colors.orangeAccent
        : const Color(0xFF009DFF);

    return Transform.translate(
      offset: Offset(0, dy),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: colorBorde, width: 3.5),
            boxShadow: [
              BoxShadow(
                color: colorBorde.withValues(alpha: 0.35),
                blurRadius: widget.escuchando ? 22 : 14,
                spreadRadius: widget.escuchando ? 3 : 1,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/Asistente/asistente.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.support_agent,
                size: 70,
                color: Color(0xFF009DFF),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bocadillo de diálogo con feedback visual interactivo.
class _BocadilloDialogo extends StatelessWidget {
  const _BocadilloDialogo({
    super.key,
    required this.cargando,
    required this.escuchando,
    this.vozActiva = false,
    this.nivelVoz = 0.0,
    this.textoParcialVoz = '',
    required this.mensaje,
    this.fallo,
    this.onReintentar,
    this.preguntaUsuario,
    required this.reduceMotion,
    required this.onEscuchar,
    required this.onHablar,
    this.onEscribir,
  });

  final bool cargando;
  final bool escuchando;
  final bool vozActiva;
  final double nivelVoz;
  final String textoParcialVoz;
  final String mensaje;
  final TipoFallo? fallo;
  final VoidCallback? onReintentar;
  final String? preguntaUsuario;
  final bool reduceMotion;
  final VoidCallback onEscuchar;
  final VoidCallback? onHablar;
  final VoidCallback? onEscribir;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      elevation: 4,
      color: isDark ? const Color(0xFF1C2433) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: appState.accessibilityHighContrast
              ? (isDark ? Colors.white : Colors.black)
              : escuchando
              ? Colors.redAccent
              : cargando
              ? Colors.orange.shade300
              : (isDark
                    ? Colors.white24
                    : const Color(0xFF009DFF).withValues(alpha: 0.25)),
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: cargando
            ? Semantics(
                liveRegion: true,
                label: 'Pensando',
                excludeSemantics: true,
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    if (reduceMotion)
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 40,
                        color: Color(0xFF009DFF),
                      )
                    else
                      const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(
                          color: Color(0xFF009DFF),
                          strokeWidth: 3.5,
                        ),
                      ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!reduceMotion) ...[
                          Icon(
                            Icons.hourglass_top_rounded,
                            size: 24,
                            color: isDark ? Colors.white : Colors.grey.shade800,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            'Pensando…',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? Colors.white
                                  : Colors.grey.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              )
            : fallo != null
            ? _TarjetaFallo(tipo: fallo!, onReintentar: onReintentar)
            : Column(
                children: [
                  if (preguntaUsuario != null &&
                      preguntaUsuario!.trim().isNotEmpty) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF263345)
                            : const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.person_rounded,
                            size: 18,
                            color: Color(0xFF009DFF),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Tú: "$preguntaUsuario"',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                fontStyle: FontStyle.italic,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (escuchando) ...[
                    RepaintBoundary(
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: vozActiva
                              ? kGreen.withValues(alpha: isDark ? 0.22 : 0.12)
                              : Colors.redAccent.withValues(
                                  alpha: isDark ? 0.18 : 0.09,
                                ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: vozActiva ? kGreen : Colors.redAccent,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  vozActiva
                                      ? Icons.graphic_eq_rounded
                                      : Icons.mic_rounded,
                                  size: 22,
                                  color: vozActiva ? kGreen : Colors.redAccent,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: NoSplitText(
                                    vozActiva
                                        ? 'Te escucho hablar...'
                                        : 'Háblame ahora (en silencio)',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: vozActiva
                                          ? (isDark
                                                ? const Color(0xFF4ADE80)
                                                : const Color(0xFF15803D))
                                          : Colors.redAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (!reduceMotion) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final mult in const [
                                    0.45,
                                    0.85,
                                    1.0,
                                    0.80,
                                    0.50,
                                  ])
                                    AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 110,
                                      ),
                                      width: 6,
                                      height: vozActiva
                                          ? (10 + (nivelVoz * 20 * mult))
                                                .clamp(8.0, 30.0)
                                          : 6,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: vozActiva
                                            ? kGreen
                                            : Colors.redAccent.withValues(
                                                alpha: 0.45,
                                              ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (textoParcialVoz.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                '«$textoParcialVoz»',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  fontStyle: FontStyle.italic,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF1E293B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  NoSplitText(
                    mensaje,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: onEscuchar,
                        icon: const Icon(Icons.volume_up_rounded, size: 26),
                        label: const NoSplitText(
                          'Escuchar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? const Color(0xFF1E3A5F)
                              : const Color(0xFFE0F2FE),
                          foregroundColor: isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF0284C7),
                          elevation: 0,
                          minimumSize: const Size(56, 56),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: onHablar,
                        icon: Icon(
                          escuchando
                              ? (vozActiva
                                    ? Icons.graphic_eq_rounded
                                    : Icons.stop_circle_rounded)
                              : Icons.mic_none_rounded,
                          color: escuchando
                              ? (vozActiva ? kGreen : Colors.redAccent)
                              : (isDark
                                    ? const Color(0xFF60A5FA)
                                    : const Color(0xFF009DFF)),
                          size: 26,
                        ),
                        label: NoSplitText(
                          escuchando
                              ? (vozActiva
                                    ? 'Te escucho... (toca para enviar)'
                                    : 'Listo, háblame...')
                              : 'Hablar por voz',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: escuchando
                                ? Colors.redAccent
                                : (isDark
                                      ? const Color(0xFF60A5FA)
                                      : const Color(0xFF009DFF)),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: escuchando
                                ? Colors.redAccent
                                : (isDark
                                      ? const Color(0xFF60A5FA)
                                      : const Color(0xFF009DFF)),
                            width: 2,
                          ),
                          backgroundColor: isDark
                              ? const Color(0xFF1E2638)
                              : Colors.transparent,
                          minimumSize: const Size(56, 56),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: onEscribir,
                        icon: Icon(
                          Icons.keyboard_rounded,
                          color: isDark
                              ? const Color(0xFF38BDF8)
                              : const Color(0xFF0284C7),
                          size: 26,
                        ),
                        label: NoSplitText(
                          'Escribir pregunta',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF0284C7),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF0284C7),
                            width: 2,
                          ),
                          backgroundColor: isDark
                              ? const Color(0xFF1E2638)
                              : Colors.transparent,
                          minimumSize: const Size(56, 56),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

/// Botón interactivo con micro-animación de escala y feedback háptico.
class _BotonAsistenteInteractivo extends StatefulWidget {
  const _BotonAsistenteInteractivo({
    required this.icono,
    required this.color,
    required this.texto,
    required this.onTap,
    required this.reduceMotion,
  });

  final IconData icono;
  final Color color;
  final String texto;
  final VoidCallback onTap;
  final bool reduceMotion;

  @override
  State<_BotonAsistenteInteractivo> createState() =>
      _BotonAsistenteInteractivoState();
}

class _BotonAsistenteInteractivoState
    extends State<_BotonAsistenteInteractivo> {
  final bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: widget.reduceMotion || !_presionado ? 1.0 : 0.96,
      duration: widget.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.color,
            foregroundColor: Colors.white,
            elevation: _presionado ? 1 : 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: appState.accessibilityHighContrast
                  ? BorderSide(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black,
                      width: 2,
                    )
                  : BorderSide.none,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: Icon(widget.icono, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: NoSplitText(
                  widget.texto,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 20),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

/// Falla visible: ícono + texto + botón grande para reintentar.
class _TarjetaFallo extends StatelessWidget {
  const _TarjetaFallo({required this.tipo, required this.onReintentar});

  final TipoFallo tipo;
  final VoidCallback? onReintentar;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = isDark ? Colors.white : const Color(0xFF1E293B);
    final icono = switch (tipo) {
      TipoFallo.sinConexion => Icons.wifi_off_rounded,
      TipoFallo.tiempoAgotado => Icons.timer_off_rounded,
      TipoFallo.respuestaInvalida => Icons.error_outline_rounded,
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        children: [
          Icon(
            icono,
            size: 44,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          ),
          const SizedBox(height: 12),
          NoSplitText(
            mensajeDeFallo(tipo),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorTexto,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh_rounded, size: 26),
              label: const NoSplitText(
                'Intentar de nuevo',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0369A1),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
