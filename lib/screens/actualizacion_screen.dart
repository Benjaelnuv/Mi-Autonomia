import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../services/actualizacion_service.dart';
import '../services/voz/tts_service.dart';
import '../shared/base/base.dart';

/// Abre la pantalla guiada de actualización nativa (estilo juego + estándar
/// SENADIS / Lectura Fácil) sin salir a Chrome.
Future<void> mostrarActualizacionGuiada(
  BuildContext context,
  InfoActualizacion info, {
  bool iniciarDescargaAlAbrir = false,
}) {
  ActualizacionService.instancia.pantallaMostradaEnEstaSesion = true;
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PantallaActualizacionGuiada(
        info: info,
        iniciarDescargaAlAbrir: iniciarDescargaAlAbrir,
      ),
    ),
  );
}

/// Pantalla guiada paso a paso para descargar e instalar una nueva versión de
/// Mi Autonomía directamente dentro de la app (sin abrir Chrome).
///
/// Diseñada bajo estándar SENADIS Chile y WCAG 2.2 AA/AAA:
/// - 3 pasos numerados y claros (Descargar → Permiso → Instalar).
/// - Barra de progreso grande en tiempo real con porcentaje y megabytes.
/// - Botón "Escuchar explicación" en cada paso (TTS en español claro).
/// - Sin jerga técnica ni palabras cortadas (`NoSplitText`).
class PantallaActualizacionGuiada extends StatefulWidget {
  const PantallaActualizacionGuiada({
    super.key,
    required this.info,
    this.iniciarDescargaAlAbrir = false,
    this.instalador,
  });

  final InfoActualizacion info;
  final bool iniciarDescargaAlAbrir;
  final InstaladorNativoApk? instalador;

  @override
  State<PantallaActualizacionGuiada> createState() =>
      _EstadoPantallaActualizacionGuiada();
}

class _EstadoPantallaActualizacionGuiada
    extends State<PantallaActualizacionGuiada>
    with WidgetsBindingObserver {
  InstaladorNativoApk get _instalador =>
      widget.instalador ?? ActualizacionService.instancia.instalador;

  StreamSubscription<ProgresoActualizacion>? _subProgreso;
  ProgresoActualizacion _estado = const ProgresoActualizacion(
    fase: FaseActualizacion.disponible,
  );
  String? _rutaApkDescargado;
  bool _esperandoRetornoPermiso = false;
  bool _verificandoPermiso = false;
  bool _instaladorEnCurso = false;
  DateTime? _ultimoLanzamientoInstalador;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.iniciarDescargaAlAbrir) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_iniciarActualizacion());
      });
    } else if (appState.accessibilityAutoRead) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _leerPasoActual();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subProgreso?.cancel();
    if (_estado.fase == FaseActualizacion.descargando) {
      unawaited(_instalador.cancelarDescarga());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Si la persona volvió desde los Ajustes del teléfono tras activar
    // "Permitir desde esta fuente", lanzamos el instalador automáticamente.
    if (state == AppLifecycleState.resumed &&
        _esperandoRetornoPermiso &&
        _rutaApkDescargado != null) {
      unawaited(_verificarPermisoYContinuar());
    }
  }

  int get _pasoActual => switch (_estado.fase) {
    FaseActualizacion.disponible ||
    FaseActualizacion.descargando ||
    FaseActualizacion.cancelado ||
    FaseActualizacion.error => 1,
    FaseActualizacion.requierePermiso => 2,
    FaseActualizacion.listoParaInstalar => 3,
  };

  String get _textoVozPasoActual => switch (_estado.fase) {
    FaseActualizacion.disponible =>
      'Hay una mejora lista para tu aplicación, versión ${widget.info.version}. '
          'No se borran tus tareas ni tus datos. '
          'Toca el botón azul Actualizar ahora para empezar.',
    FaseActualizacion.descargando =>
      'Estamos descargando la mejora. Lleva ${_estado.porcentajeEntero} por ciento. '
          'Espera un momento sin cerrar la aplicación.',
    FaseActualizacion.requierePermiso =>
      'Falta un permiso del teléfono para instalar la mejora. '
          'Paso 1: toca el botón Activar permiso. '
          'Paso 2: enciende Permitir desde esta fuente. '
          'Paso 3: vuelve atrás.',
    FaseActualizacion.listoParaInstalar =>
      'La descarga está lista. Toca Actualizar o Instalar en la ventana que aparece en tu pantalla.',
    FaseActualizacion.cancelado =>
      'Descarga cancelada. Puedes volver a intentarlo cuando quieras.',
    FaseActualizacion.error =>
      'No se pudo descargar la mejora. Revisa tu conexión a internet e intenta otra vez.',
  };

  void _leerPasoActual() {
    unawaited(TtsService.instancia.hablar(_textoVozPasoActual));
  }

  Future<void> _iniciarActualizacion() async {
    HapticFeedback.mediumImpact();

    // Si el dispositivo no es Android nativo, cae limpio al navegador.
    if (!_instalador.disponibleEnPlataforma) {
      final ok = await ActualizacionService.instancia.abrirDescargaNavegador(
        widget.info,
      );
      if (!ok && mounted) {
        setState(() {
          _estado = const ProgresoActualizacion(
            fase: FaseActualizacion.error,
            mensajeError: 'No se pudo abrir la descarga.',
          );
        });
      }
      return;
    }

    await _subProgreso?.cancel();
    setState(() {
      _rutaApkDescargado = null;
      _esperandoRetornoPermiso = false;
      _instaladorEnCurso = false;
      _estado = ProgresoActualizacion(
        fase: FaseActualizacion.descargando,
        porcentaje: 0,
        descargados: 0,
        total: widget.info.tamanoBytes ?? -1,
      );
    });

    if (appState.accessibilityAutoRead) {
      _leerPasoActual();
    }

    _subProgreso = _instalador.flujoProgreso.listen(
      (evento) {
        if (!mounted) return;
        if (evento.fase == FaseActualizacion.listoParaInstalar &&
            evento.rutaApk != null) {
          _rutaApkDescargado = evento.rutaApk;
          unawaited(_alTerminarDescarga(evento));
          return;
        }
        if (evento.fase == FaseActualizacion.cancelado) {
          setState(() {
            _estado = const ProgresoActualizacion(
              fase: FaseActualizacion.disponible,
            );
          });
          return;
        }
        setState(() => _estado = evento);
        if (evento.fase == FaseActualizacion.error &&
            appState.accessibilityAutoRead) {
          _leerPasoActual();
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _estado = const ProgresoActualizacion(
            fase: FaseActualizacion.error,
            mensajeError: 'Se interrumpió la conexión durante la descarga.',
          );
        });
      },
    );

    final inicioOk = await _instalador.iniciarDescarga(widget.info);
    if (!inicioOk && mounted) {
      setState(() {
        _estado = const ProgresoActualizacion(
          fase: FaseActualizacion.error,
          mensajeError: 'No se pudo iniciar la descarga.',
        );
      });
    }
  }

  Future<void> _alTerminarDescarga(ProgresoActualizacion evento) async {
    final puede = await _instalador.puedeInstalarPaquetes();
    if (!mounted) return;
    if (!puede) {
      setState(() {
        _esperandoRetornoPermiso = true;
        _estado = ProgresoActualizacion(
          fase: FaseActualizacion.requierePermiso,
          porcentaje: 1.0,
          descargados: evento.descargados,
          total: evento.total,
          rutaApk: evento.rutaApk,
        );
      });
      if (appState.accessibilityAutoRead) _leerPasoActual();
      return;
    }

    setState(() {
      _esperandoRetornoPermiso = false;
      _estado = evento;
    });
    if (appState.accessibilityAutoRead) _leerPasoActual();
    await _lanzarInstalador();
  }

  Future<void> _verificarPermisoYContinuar() async {
    if (_verificandoPermiso || _rutaApkDescargado == null) return;
    _verificandoPermiso = true;
    try {
      final puede = await _instalador.puedeInstalarPaquetes();
      if (!mounted || !puede || _rutaApkDescargado == null) return;
      setState(() {
        _esperandoRetornoPermiso = false;
        _estado = ProgresoActualizacion(
          fase: FaseActualizacion.listoParaInstalar,
          porcentaje: 1.0,
          rutaApk: _rutaApkDescargado,
        );
      });
      if (appState.accessibilityAutoRead) _leerPasoActual();
      await _lanzarInstalador();
    } finally {
      _verificandoPermiso = false;
    }
  }

  Future<void> _lanzarInstalador() async {
    final ruta = _rutaApkDescargado;
    if (ruta == null || _instaladorEnCurso) return;
    final ahora = DateTime.now();
    if (_ultimoLanzamientoInstalador != null &&
        ahora.difference(_ultimoLanzamientoInstalador!) <
            const Duration(seconds: 2)) {
      return;
    }
    _instaladorEnCurso = true;
    _ultimoLanzamientoInstalador = ahora;
    HapticFeedback.mediumImpact();
    try {
      final ok = await _instalador.instalarApk(ruta);
      if (!ok && mounted) {
        _ultimoLanzamientoInstalador = null;
        showNotice(
          'No se pudo abrir el instalador automático. Puedes intentar desde el navegador.',
          color: kRed,
        );
      }
    } finally {
      _instaladorEnCurso = false;
    }
  }

  Future<void> _abrirAjustePermiso() async {
    HapticFeedback.selectionClick();
    _esperandoRetornoPermiso = true;
    await _instalador.abrirPermisoInstalar();
  }

  Future<void> _cancelarDescarga() async {
    HapticFeedback.selectionClick();
    await _instalador.cancelarDescarga();
    if (!mounted) return;
    setState(() {
      _estado = const ProgresoActualizacion(
        fase: FaseActualizacion.disponible,
      );
    });
  }

  void _posponerYCerrar() {
    HapticFeedback.selectionClick();
    ActualizacionService.instancia.posponerEnEstaSesion(
      version: widget.info.version,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final altoContraste = appState.accessibilityHighContrast;
    final enDescarga = _estado.fase == FaseActualizacion.descargando;

    return PopScope(
      canPop: !enDescarga,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && enDescarga) {
          showNotice(
            'Espera a que termine la descarga o toca Cancelar.',
            color: kBlue,
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !enDescarga,
          title: const Text('Actualizar aplicación'),
          backgroundColor: kBlue,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              key: const Key('actualizacion_boton_escuchar'),
              tooltip: 'Escuchar explicación',
              icon: const Icon(Icons.volume_up_rounded, size: 28),
              onPressed: _leerPasoActual,
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _IndicadorPasosActualizacion(
                  pasoActual: _pasoActual,
                  altoContraste: altoContraste,
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _leerPasoActual,
                  icon: const Icon(Icons.record_voice_over_rounded, size: 24),
                  label: const NoSplitText(
                    'Escuchar explicación en voz alta',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 18),
                switch (_estado.fase) {
                  FaseActualizacion.disponible ||
                  FaseActualizacion.cancelado => _VistaDisponible(
                    info: widget.info,
                    isDark: isDark,
                    altoContraste: altoContraste,
                    onActualizar: _iniciarActualizacion,
                    onMasTarde: _posponerYCerrar,
                  ),
                  FaseActualizacion.descargando => _VistaDescargando(
                    progreso: _estado,
                    isDark: isDark,
                    altoContraste: altoContraste,
                    onCancelar: _cancelarDescarga,
                  ),
                  FaseActualizacion.requierePermiso => _VistaPermisoGuiado(
                    isDark: isDark,
                    altoContraste: altoContraste,
                    onAbrirPermiso: _abrirAjustePermiso,
                    onYaLoActive: _verificarPermisoYContinuar,
                    onCancelar: _posponerYCerrar,
                  ),
                  FaseActualizacion.listoParaInstalar => _VistaListoInstalar(
                    isDark: isDark,
                    altoContraste: altoContraste,
                    onInstalar: _lanzarInstalador,
                    onCerrar: () => Navigator.of(context).pop(),
                  ),
                  FaseActualizacion.error => _VistaErrorActualizacion(
                    isDark: isDark,
                    altoContraste: altoContraste,
                    onReintentar: _iniciarActualizacion,
                    onNavegador: () => ActualizacionService.instancia
                        .abrirDescargaNavegador(widget.info),
                    onCerrar: _posponerYCerrar,
                  ),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de 3 pasos claros para orientar cognitivamente en todo momento.
class _IndicadorPasosActualizacion extends StatelessWidget {
  const _IndicadorPasosActualizacion({
    required this.pasoActual,
    required this.altoContraste,
  });

  final int pasoActual;
  final bool altoContraste;

  @override
  Widget build(BuildContext context) {
    const pasos = [
      (1, 'Descargar'),
      (2, 'Permiso'),
      (3, 'Instalar'),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Paso $pasoActual de 3',
      child: Row(
        children: [
          for (final (numPaso, titulo) in pasos) ...[
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                decoration: BoxDecoration(
                  color: numPaso == pasoActual
                      ? kBlue
                      : numPaso < pasoActual
                      ? kGreen.withValues(alpha: isDark ? 0.30 : 0.16)
                      : (isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: numPaso == pasoActual
                        ? (altoContraste ? Colors.white : kBlue)
                        : numPaso < pasoActual
                        ? kGreen
                        : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
                    width: numPaso == pasoActual || altoContraste ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      numPaso < pasoActual
                          ? Icons.check_circle_rounded
                          : numPaso == 1
                          ? Icons.download_rounded
                          : numPaso == 2
                          ? Icons.verified_user_rounded
                          : Icons.system_update_rounded,
                      size: 24,
                      color: numPaso == pasoActual
                          ? Colors.white
                          : numPaso < pasoActual
                          ? kGreen
                          : contentColor(context),
                    ),
                    const SizedBox(height: 4),
                    NoSplitText(
                      '$numPaso. $titulo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: numPaso == pasoActual
                            ? Colors.white
                            : contentColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (numPaso < 3) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _VistaDisponible extends StatelessWidget {
  const _VistaDisponible({
    required this.info,
    required this.isDark,
    required this.altoContraste,
    required this.onActualizar,
    required this.onMasTarde,
  });

  final InfoActualizacion info;
  final bool isDark;
  final bool altoContraste;
  final VoidCallback onActualizar;
  final VoidCallback onMasTarde;

  @override
  Widget build(BuildContext context) {
    final tamano = info.tamanoLegible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: kBlue.withValues(alpha: isDark ? 0.25 : 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: kBlue, width: 3),
            ),
            child: const Icon(
              Icons.system_update_rounded,
              size: 50,
              color: kBlue,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const NoSplitText(
          'Hay una mejora lista',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        NoSplitText(
          tamano != null
              ? 'Nueva versión ${info.version} · Tamaño $tamano'
              : 'Nueva versión ${info.version}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: isDark ? const Color(0xFF93C5FD) : kBlue,
          ),
        ),
        const SizedBox(height: 18),
        _CajaGuia(
          isDark: isDark,
          altoContraste: altoContraste,
          children: [
            _FilaBeneficio(
              icono: Icons.auto_awesome_rounded,
              color: kBlue,
              texto: info.versionesIncluidas > 1
                  ? 'Salto directo: junta las mejoras de las últimas ${info.versionesIncluidas} versiones en una sola descarga.'
                  : 'Tu aplicación funcionará mejor y más rápida.',
            ),
            const SizedBox(height: 12),
            const _FilaBeneficio(
              icono: Icons.shield_rounded,
              color: kGreen,
              texto: 'No se borran tus tareas, contactos ni datos.',
            ),
            const SizedBox(height: 12),
            const _FilaBeneficio(
              icono: Icons.bolt_rounded,
              color: Color(0xFFD97706),
              texto: 'Se descarga aquí mismo, sin abrir páginas web.',
            ),
          ],
        ),
        const SizedBox(height: 22),
        DebouncedButton(
          key: const Key('actualizacion_guiada_iniciar'),
          texto: 'Actualizar ahora',
          icono: Icons.download_rounded,
          color: kBlue,
          alTocar: onActualizar,
        ),
        const SizedBox(height: 12),
        DebouncedButton(
          key: const Key('actualizacion_guiada_mas_tarde'),
          texto: 'Más tarde',
          icono: Icons.schedule_rounded,
          contorno: true,
          alTocar: onMasTarde,
        ),
      ],
    );
  }
}

class _VistaDescargando extends StatelessWidget {
  const _VistaDescargando({
    required this.progreso,
    required this.isDark,
    required this.altoContraste,
    required this.onCancelar,
  });

  final ProgresoActualizacion progreso;
  final bool isDark;
  final bool altoContraste;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    final determinado = progreso.porcentaje >= 0;
    final valorBarra = determinado ? progreso.porcentaje.clamp(0.0, 1.0) : null;
    final pct = progreso.porcentajeEntero;

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CajaGuia(
            isDark: isDark,
            altoContraste: altoContraste,
            children: [
              const Icon(Icons.downloading_rounded, size: 54, color: kBlue),
              const SizedBox(height: 10),
              const NoSplitText(
                'Descargando mejora...',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              Text(
                key: const Key('actualizacion_porcentaje'),
                determinado ? '$pct%' : '...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: isDark ? const Color(0xFF93C5FD) : kBlue,
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                label: 'Progreso de descarga: $pct por ciento',
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: altoContraste
                          ? contentColor(context)
                          : kBlue.withValues(alpha: 0.6),
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: LinearProgressIndicator(
                      key: const Key('actualizacion_barra_progreso'),
                      value: valorBarra,
                      minHeight: 24,
                      backgroundColor: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFE2E8F0),
                      color: kBlue,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NoSplitText(
                progreso.resumenMb,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const NoSplitText(
                'Espera un momento sin cerrar la aplicación.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 20),
          DebouncedButton(
            key: const Key('actualizacion_guiada_cancelar'),
            texto: 'Cancelar descarga',
            icono: Icons.close_rounded,
            contorno: true,
            alTocar: onCancelar,
          ),
        ],
      ),
    );
  }
}

class _VistaPermisoGuiado extends StatelessWidget {
  const _VistaPermisoGuiado({
    required this.isDark,
    required this.altoContraste,
    required this.onAbrirPermiso,
    required this.onYaLoActive,
    required this.onCancelar,
  });

  final bool isDark;
  final bool altoContraste;
  final VoidCallback onAbrirPermiso;
  final VoidCallback onYaLoActive;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.verified_user_rounded, size: 60, color: kBlue),
        const SizedBox(height: 12),
        const NoSplitText(
          'Falta un permiso del teléfono',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const NoSplitText(
          'Solo se pide una vez. Sigue estos 3 pasos:',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        _CajaGuia(
          isDark: isDark,
          altoContraste: altoContraste,
          children: const [
            _PasoNumerado(
              numero: '1',
              texto: 'Toca el botón azul «Activar permiso» de abajo.',
            ),
            SizedBox(height: 12),
            _PasoNumerado(
              numero: '2',
              texto: 'Enciende el interruptor «Permitir desde esta fuente».',
            ),
            SizedBox(height: 12),
            _PasoNumerado(
              numero: '3',
              texto: 'Toca la flecha Atrás para volver aquí y terminar.',
            ),
          ],
        ),
        const SizedBox(height: 20),
        DebouncedButton(
          key: const Key('actualizacion_guiada_permiso'),
          texto: 'Activar permiso',
          icono: Icons.settings_rounded,
          color: kBlue,
          alTocar: onAbrirPermiso,
        ),
        const SizedBox(height: 12),
        DebouncedButton(
          key: const Key('actualizacion_guiada_ya_active'),
          texto: 'Ya activé el permiso',
          icono: Icons.check_circle_rounded,
          color: kGreen,
          alTocar: onYaLoActive,
        ),
        const SizedBox(height: 12),
        DebouncedButton(
          texto: 'Más tarde',
          icono: Icons.close_rounded,
          contorno: true,
          alTocar: onCancelar,
        ),
      ],
    );
  }
}

class _VistaListoInstalar extends StatelessWidget {
  const _VistaListoInstalar({
    required this.isDark,
    required this.altoContraste,
    required this.onInstalar,
    required this.onCerrar,
  });

  final bool isDark;
  final bool altoContraste;
  final VoidCallback onInstalar;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.check_circle_rounded, size: 68, color: kGreen),
        const SizedBox(height: 12),
        const NoSplitText(
          '¡Descarga lista!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 14),
        _CajaGuia(
          isDark: isDark,
          altoContraste: altoContraste,
          children: const [
            _FilaBeneficio(
              icono: Icons.touch_app_rounded,
              color: kGreen,
              texto:
                  'Toca «Actualizar» o «Instalar» en la ventana del teléfono.',
            ),
            SizedBox(height: 12),
            _FilaBeneficio(
              icono: Icons.shield_rounded,
              color: kBlue,
              texto: 'Todos tus datos y configuraciones se mantienen intactos.',
            ),
          ],
        ),
        const SizedBox(height: 22),
        DebouncedButton(
          key: const Key('actualizacion_guiada_instalar'),
          texto: 'Instalar ahora',
          icono: Icons.system_update_rounded,
          color: kGreen,
          alTocar: onInstalar,
        ),
        const SizedBox(height: 12),
        DebouncedButton(
          texto: 'Cerrar',
          icono: Icons.close_rounded,
          contorno: true,
          alTocar: onCerrar,
        ),
      ],
    );
  }
}

class _VistaErrorActualizacion extends StatelessWidget {
  const _VistaErrorActualizacion({
    required this.isDark,
    required this.altoContraste,
    required this.onReintentar,
    required this.onNavegador,
    required this.onCerrar,
  });

  final bool isDark;
  final bool altoContraste;
  final VoidCallback onReintentar;
  final VoidCallback onNavegador;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.wifi_off_rounded, size: 60, color: kRed),
        const SizedBox(height: 12),
        const NoSplitText(
          'No se pudo descargar la mejora',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        _CajaGuia(
          isDark: isDark,
          altoContraste: altoContraste,
          children: const [
            NoSplitText(
              'Revisa tu conexión a internet e intenta otra vez. Tu aplicación actual sigue funcionando normal.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17),
            ),
          ],
        ),
        const SizedBox(height: 20),
        DebouncedButton(
          key: const Key('actualizacion_guiada_reintentar'),
          texto: 'Intentar de nuevo',
          icono: Icons.refresh_rounded,
          color: kBlue,
          alTocar: onReintentar,
        ),
        const SizedBox(height: 12),
        DebouncedButton(
          texto: 'Descargar desde navegador',
          icono: Icons.open_in_browser_rounded,
          contorno: true,
          alTocar: onNavegador,
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: onCerrar,
          child: const Text(
            'Cerrar',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _CajaGuia extends StatelessWidget {
  const _CajaGuia({
    required this.isDark,
    required this.altoContraste,
    required this.children,
  });

  final bool isDark;
  final bool altoContraste;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppTokens.tarjetaOscura : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: altoContraste
              ? contentColor(context)
              : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
          width: altoContraste ? 2 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _FilaBeneficio extends StatelessWidget {
  const _FilaBeneficio({
    required this.icono,
    required this.color,
    required this.texto,
  });

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 28, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: NoSplitText(
            texto,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PasoNumerado extends StatelessWidget {
  const _PasoNumerado({required this.numero, required this.texto});

  final String numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: kBlue,
            shape: BoxShape.circle,
          ),
          child: Text(
            numero,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: NoSplitText(
            texto,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
