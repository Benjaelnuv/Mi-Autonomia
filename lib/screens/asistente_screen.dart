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
import '../services/voz/limpiador_habla_disfluente.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_dictado_input.dart';

part 'asistente_contexto_local.dart';
part 'asistente_widgets.dart';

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
            fecha: DateTime.now(),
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
  Future<void> _escucharPregunta() async {
    if (_cargando) return;
    // Si ya estaba escuchando y la persona toca de nuevo: envía lo captado o cancela.
    if (_escuchando) {
      HapticFeedback.selectionClick();
      final textoCaptado = limpiarHablaDisfluente(_textoParcialVoz);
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
        final limpia = limpiarHablaDisfluente(pregunta);
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivelVoz = 0.0;
          _textoParcialVoz = '';
        });
        if (limpia.isNotEmpty) {
          await _consultar(limpia);
        }
      },
      onPartial: (parcial) {
        if (!mounted || !_escuchando) return;
        final limpia = limpiarHablaDisfluente(parcial);
        if (limpia != _textoParcialVoz) {
          setState(() => _textoParcialVoz = limpia);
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
      _timerEscucha = Timer(const Duration(seconds: 60), () {
        if (!mounted || !_escuchando) return;
        final respaldo = limpiarHablaDisfluente(_textoParcialVoz);
        unawaited(_asistente.detenerEscucha());
        setState(() {
          _escuchando = false;
          _vozActiva = false;
          _nivelVoz = 0.0;
          _textoParcialVoz = '';
        });
        if (respaldo.isNotEmpty) {
          unawaited(_consultar(respaldo));
        }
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
                        BotonArmonioso(
                          key: const Key('asistente_confirmar_accion'),
                          texto: _accionPendiente!.etiquetaBoton,
                          icono: _accionPendiente!.icono,
                          color: _accionPendiente!.color,
                          variante: VarianteBoton.primario,
                          alTocar: _confirmarAccionPendiente,
                        ),
                        const SizedBox(height: 8),
                        BotonArmonioso(
                          key: const Key('asistente_cancelar_accion'),
                          texto: 'No, cancelar',
                          variante: VarianteBoton.contorno,
                          compacto: true,
                          alTocar: () {
                            setState(() {
                              _accionPendiente = null;
                              _mensaje = 'Entendido, no anoté nada.';
                            });
                          },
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
                        suffixIcon: BotonDictadoInput(
                          controller: _inputController,
                          compacto: true,
                          onDictado: (_) => setState(() {}),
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
