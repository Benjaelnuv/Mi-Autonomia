import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../services/alarma_rutinas_service.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_fisico_spring.dart';
import '../shared/widgets/celebracion_logro.dart';

/// Despertador a pantalla completa: aparece cuando llega la hora de una
/// rutina (notificación `fullScreenIntent`), incluso con el teléfono
/// bloqueado o con la pantalla apagada.
///
/// La melodía suave y la vibración rítmica las mantiene la notificación
/// (FLAG_INSISTENT) hasta que la persona elige un botón; aquí además se
/// repite un pulso háptico por si el sonido del teléfono está bajo.
class AlarmaEmergenteScreen extends StatefulWidget {
  const AlarmaEmergenteScreen({super.key, required this.datos});

  final DatosAlarma datos;

  @override
  State<AlarmaEmergenteScreen> createState() => _EstadoAlarmaEmergente();
}

class _EstadoAlarmaEmergente extends State<AlarmaEmergenteScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _campana = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  Timer? _reloj;
  Timer? _pulso;
  DateTime _ahora = DateTime.now();
  bool _atendida = false;
  int _pulsos = 0;

  @override
  void initState() {
    super.initState();
    if (!appState.accessibilityReduceMotion) {
      _campana.repeat(reverse: true);
    }
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _ahora = DateTime.now());
    });
    // Vibración rítmica de respaldo: dos golpes y pausa, máximo 5 minutos.
    _pulso = Timer.periodic(const Duration(milliseconds: 1600), (t) {
      if (_atendida || ++_pulsos > 190) {
        t.cancel();
        return;
      }
      HapticFeedback.heavyImpact();
      Future<void>.delayed(
        const Duration(milliseconds: 220),
        HapticFeedback.heavyImpact,
      );
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _pulso?.cancel();
    _campana.dispose();
    super.dispose();
  }

  Future<void> _detenerAlarma() async {
    _atendida = true;
    _pulso?.cancel();
    await AlarmaRutinasService.instance.detener(widget.datos.notificationId);
  }

  Future<void> _comenzar() async {
    HapticFeedback.mediumImpact();
    await _detenerAlarma();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PantallaPasosRutina(
          rutinaId: widget.datos.rutinaId,
          tituloRespaldo: widget.datos.titulo,
        ),
      ),
    );
  }

  Future<void> _posponer() async {
    HapticFeedback.selectionClick();
    await _detenerAlarma();
    final cuando = await AlarmaRutinasService.instance.posponer(widget.datos);
    if (!mounted) return;
    final texto = cuando == null
        ? 'No se pudo programar el aviso. Revisa los permisos del teléfono.'
        : 'Te recuerdo a las ${_hora(cuando)}. ¡Descansa un poquito!';
    showNotice(
      texto,
      color: cuando == null ? kRed : kBlue,
      icon: Icons.snooze_rounded,
    );
    _cerrar();
  }

  void _cerrar() {
    final navegador = Navigator.of(context);
    if (navegador.canPop()) {
      navegador.pop();
    } else {
      SystemNavigator.pop();
    }
  }

  static String _hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final reducir = appState.accessibilityReduceMotion;
    final altoContraste = appState.accessibilityHighContrast;
    final datos = widget.datos;
    final horaRutina =
        '${datos.hora.toString().padLeft(2, '0')}:'
        '${datos.minuto.toString().padLeft(2, '0')}';

    return PopScope(
      // "Atrás" no apaga la alarma en silencio: la deja para 10 minutos.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _posponer();
      },
      child: Scaffold(
        backgroundColor: altoContraste ? Colors.black : const Color(0xFF0B1A33),
        body: Container(
          decoration: altoContraste
              ? null
              : const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF1E3A8A), Color(0xFF0B1A33)],
                  ),
                ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 44).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          Center(
                            child: AnimatedBuilder(
                              animation: _campana,
                              builder: (context, child) => Transform.rotate(
                                angle: reducir
                                    ? 0
                                    : (_campana.value - 0.5) * 0.5,
                                child: child,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: kYellow,
                                  border: altoContraste
                                      ? Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: const Icon(
                                  Icons.alarm_rounded,
                                  size: 64,
                                  color: kInk,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          // Reloj gigante (hora actual del teléfono).
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _hora(_ahora),
                              style: const TextStyle(
                                fontSize: 96,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const NoSplitText(
                            'Es la hora de tu rutina',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(
                                alpha: altoContraste ? 1 : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white,
                                width: altoContraste ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                NoSplitText(
                                  datos.titulo,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                    color: altoContraste
                                        ? Colors.black
                                        : kYellow,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                NoSplitText(
                                  'Programada a las $horaRutina',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: altoContraste
                                        ? Colors.black
                                        : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BotonFisicoSpring(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 68),
                              child: FilledButton.icon(
                                onPressed: _comenzar,
                                style: FilledButton.styleFrom(
                                  backgroundColor: kGreen,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    side: altoContraste
                                        ? const BorderSide(
                                            color: Colors.white,
                                            width: 2,
                                          )
                                        : BorderSide.none,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.play_circle_fill_rounded,
                                  size: 34,
                                ),
                                label: const NoSplitText(
                                  '¡Comenzar mi rutina!',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          BotonFisicoSpring(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: FilledButton.icon(
                                onPressed: _posponer,
                                style: FilledButton.styleFrom(
                                  backgroundColor: kYellow,
                                  foregroundColor: kInk,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: altoContraste
                                        ? const BorderSide(
                                            color: Colors.white,
                                            width: 2,
                                          )
                                        : BorderSide.none,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.snooze_rounded,
                                  size: 28,
                                ),
                                label: const NoSplitText(
                                  'Recordar en 10 minutos',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pasos de una rutina en letra grande, para seguirlos uno por uno después
/// de la alarma. Al completar todos se celebra el logro.
class PantallaPasosRutina extends StatefulWidget {
  const PantallaPasosRutina({
    super.key,
    required this.rutinaId,
    required this.tituloRespaldo,
  });

  final String rutinaId;
  final String tituloRespaldo;

  @override
  State<PantallaPasosRutina> createState() => _EstadoPantallaPasosRutina();
}

class _EstadoPantallaPasosRutina extends State<PantallaPasosRutina> {
  @override
  void initState() {
    super.initState();
    final rutina = appState.rutinaPorId(widget.rutinaId);
    if (rutina != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => appState.prepararRutinaParaHoy(rutina),
      );
    }
  }

  void _marcar(Rutina rutina, PasoRutina paso) {
    final completa = appState.togglePasoRutina(rutina, paso);
    if (completa) {
      CelebracionLogro.mostrar(
        context,
        mensaje: '¡Completaste "${rutina.title}"!',
      );
    } else {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final rutina = appState.rutinaPorId(widget.rutinaId);
        return Scaffold(
          appBar: AppBar(
            title: Text(rutina?.title ?? widget.tituloRespaldo),
            backgroundColor: kGreen,
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            child: rutina == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Text(
                        'Esta rutina ya no está guardada.\n'
                        'Puedes revisarla en "Mis rutinas".',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      Text(
                        rutina.exitosa
                            ? '¡Completaste todos los pasos! 🌟'
                            : 'Paso ${rutina.pasosCompletados + 1} de '
                                  '${rutina.pasos.length}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: rutina.exitosa ? kGreen : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          minHeight: 16,
                          value: rutina.pasos.isEmpty
                              ? 0
                              : rutina.pasosCompletados / rutina.pasos.length,
                          color: kGreen,
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (var i = 0; i < rutina.pasos.length; i++) ...[
                        _FichaPaso(
                          numero: i + 1,
                          paso: rutina.pasos[i],
                          onTap: () => _marcar(rutina, rutina.pasos[i]),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 8),
                      BotonGrande(
                        label: rutina.exitosa ? '¡Listo!' : 'Volver',
                        icon: rutina.exitosa
                            ? Icons.celebration_rounded
                            : Icons.arrow_back_rounded,
                        color: rutina.exitosa ? kGreen : kBlue,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _FichaPaso extends StatelessWidget {
  const _FichaPaso({
    required this.numero,
    required this.paso,
    required this.onTap,
  });

  final int numero;
  final PasoRutina paso;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final altoContraste = appState.accessibilityHighContrast;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return BotonFisicoSpring(
      onTap: onTap,
      haptico: false,
      etiquetaSemantica:
          'Paso $numero: ${paso.title}. ${paso.done ? 'Hecho' : 'Pendiente'}',
      child: AnimatedContainer(
        duration: appState.accessibilityReduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: paso.done
              ? kGreen.withValues(alpha: 0.16)
              : surfaceColor(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: altoContraste
                ? (oscuro ? Colors.white : Colors.black)
                : (paso.done ? kGreen : paso.color),
            width: altoContraste ? 2 : 3,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: paso.color,
              child: Text(
                '$numero',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                paso.title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  decoration: paso.done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: paso.done ? kGreen : Colors.transparent,
                border: Border.all(
                  color: paso.done ? kGreen : Theme.of(context).hintColor,
                  width: 3,
                ),
              ),
              child: paso.done
                  ? const Icon(Icons.check, color: Colors.white, size: 34)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
