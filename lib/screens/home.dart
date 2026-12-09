import 'dart:async';

import 'package:animations/animations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/comunas_santiago.dart';
import '../models/clima_model.dart';
import '../services/actualizacion_service.dart';
import '../services/firestore_service.dart';
import '../services/location_weather_service.dart';
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/boton_fisico_spring.dart';
import '../shared/widgets/clima_icono.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'actualizacion_screen.dart';
import 'calendar.dart';
import 'asistente_screen.dart';
import '../features/calendario/celebracion_cumpleanos.dart';
import '../features/mi_dia/tarjeta_ahora_inicio.dart';
import '../features/logros/servicio_logros.dart';
import 'entretenimiento.dart';
import 'health.dart';
import 'profile.dart';
import 'settings.dart';
import 'tasks.dart';
import 'wishlist.dart';
import '../features/pictogramas/pantalla_pictogramas.dart';
import '../core/widgets.dart';
import '../shared/base/base.dart';

part 'home_clima.dart';

part 'home_componentes.dart';

class PantallaInicio extends StatelessWidget {
  const PantallaInicio({super.key, required this.onLock});
  final VoidCallback onLock;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _mostrarDialogoCrearPin(BuildContext context) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _HojaCrearPinInicio(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Logros: se inicia una sola vez; las siguientes llamadas no hacen nada.
    ServicioLogros.asegurarIniciado(
      estado: appState,
      alSubirTier: avisarSubidaTier,
    ).ignore();
    final abajo = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const OfflineStatusBanner(),
            Expanded(
              child: ListenableBuilder(
                listenable: appState,
                builder: (context, _) {
                  return ListView(
                    key: const Key('inicio_lista'),
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + abajo),
                    children: [
                      _CabeceraInicio(
                        onLock: onLock,
                        onOpenProfile: () =>
                            _open(context, const PantallaPerfil()),
                        onOpenSettings: () =>
                            _open(context, const PantallaConfiguracion()),
                        onOpenPinSetup: () => _mostrarDialogoCrearPin(context),
                      ),
                      const _BannerActualizacionDisponible(),
                      const BannerCumpleanosInicio(),
                      if (appState.inicioSueno != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          key: const Key('inicio_banner_modo_sueno'),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF818CF8),
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.nights_stay_rounded,
                                color: Color(0xFFFDE68A),
                                size: 30,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    NoSplitText(
                                      'Modo sueño activo 🌙',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                    NoSplitText(
                                      'Estás descansando. Toca cuando despiertes.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFFC7D2FE),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () {
                                  final mins = appState.finalizarSueno();
                                  final h = mins ~/ 60;
                                  final m = mins % 60;
                                  showNotice(
                                    '¡Buenos días! Dormiste ${m == 0 ? "$h horas" : "$h h $m min"}.',
                                    color: kGreen,
                                    icon: Icons.wb_sunny_rounded,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFF59E0B),
                                  foregroundColor: const Color(0xFF0F172A),
                                ),
                                child: const Text(
                                  'Desperté',
                                  style: TextStyle(fontWeight: FontWeight.w900),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (kMostrarAhoraEnInicio) ...[
                        const SizedBox(height: 14),
                        const TarjetaAhoraInicio(),
                      ],
                      const SizedBox(height: 14),
                      _ParBloques(
                        primero: _TarjetaExpandible(
                          key: const Key('bloque_tareas'),
                          title: 'Mis tareas',
                          subtitle:
                              '${appState.tasksDone} de ${appState.tasksTodayCount} listas',
                          icon: Icons.checklist_rounded,
                          colores: AppTokens.bloqueTareas,
                          pantalla: () => const PantallaTareas(),
                        ),
                        segundo: _TarjetaExpandible(
                          key: const Key('bloque_dinero'),
                          title: 'Mi dinero',
                          subtitle:
                              'Este mes: ${money(appState.savedThisMonth)}',
                          icon: Icons.savings_rounded,
                          colores: AppTokens.bloqueDinero,
                          pantalla: () => const PantallaDeseos(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _ParBloques(
                        primero: _TarjetaExpandible(
                          key: const Key('bloque_salud'),
                          title: 'Mi salud',
                          subtitle:
                              '${appState.slotsDone} de ${mealSlots.length} comidas',
                          icon: Icons.favorite_rounded,
                          colores: AppTokens.bloqueSalud,
                          pantalla: () => const PantallaSalud(),
                          // PIN opcional para datos íntimos.
                          guardia: PantallaSalud.verificarAcceso,
                        ),
                        segundo: _TarjetaExpandible(
                          key: const Key('bloque_calendario'),
                          title: 'Mi calendario',
                          subtitle: 'Mis días y eventos',
                          icon: Icons.calendar_month_rounded,
                          colores: AppTokens.bloqueCalendario,
                          pantalla: () => const PantallaCalendario(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _BloqueAncho(
                        key: const Key('bloque_pictogramas'),
                        titulo: 'Mis pictogramas',
                        subtitulo: 'Toca un dibujo y el teléfono habla por ti',
                        icono: Icons.record_voice_over_rounded,
                        colores: AppTokens.bloquePictogramas,
                        onTap: () =>
                            _open(context, const PantallaPictogramas()),
                      ),
                      const SizedBox(height: 14),
                      _BloqueAncho(
                        key: const Key('bloque_tiempo_libre'),
                        titulo: 'Mi tiempo libre',
                        subtitulo: 'Salidas, juegos y pedir ayuda',
                        icono: Icons.sports_esports_rounded,
                        colores: AppTokens.bloqueTiempoLibre,
                        onTap: () =>
                            _open(context, const PantallaEntretenimiento()),
                      ),
                      const SizedBox(height: 18),
                      _TarjetaAsistente(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          mostrarAsistentePopUp(context);
                        },
                      ),
                      const SizedBox(height: 8),
                      const MarcaInstitucional(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso accesible en Inicio cuando hay una versión más nueva en GitHub Releases.
/// Además, al abrir la app y detectar una mejora nueva, lanza una vez la
/// pantalla guiada nativa (sin salir a Chrome) respetando emergencias/rutas.
class _BannerActualizacionDisponible extends StatefulWidget {
  const _BannerActualizacionDisponible();

  @override
  State<_BannerActualizacionDisponible> createState() =>
      _EstadoBannerActualizacionDisponible();
}

class _EstadoBannerActualizacionDisponible
    extends State<_BannerActualizacionDisponible> {
  bool _evaluandoAutoAbrir = false;

  @override
  void initState() {
    super.initState();
    ActualizacionService.instancia.disponible.addListener(_revisarAutoAbrir);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revisarAutoAbrir());
  }

  @override
  void dispose() {
    ActualizacionService.instancia.disponible.removeListener(_revisarAutoAbrir);
    super.dispose();
  }

  void _revisarAutoAbrir() {
    if (!mounted || _evaluandoAutoAbrir) return;
    final servicio = ActualizacionService.instancia;
    final info = servicio.disponible.value;
    if (info == null || servicio.pantallaMostradaEnEstaSesion) return;
    // No interrumpe si ya hay un diálogo, SOS o pantalla encima del Inicio.
    final rutaActual = ModalRoute.of(context);
    if (rutaActual != null && !rutaActual.isCurrent) return;
    _evaluandoAutoAbrir = true;
    unawaited(_intentarAutoAbrir(info));
  }

  Future<void> _intentarAutoAbrir(InfoActualizacion info) async {
    try {
      final servicio = ActualizacionService.instancia;
      final debeAbrir = await servicio.debeAutoAbrirPantalla(info.version);
      if (!mounted || !debeAbrir) return;
      final sigueActual = ModalRoute.of(context)?.isCurrent ?? true;
      if (!sigueActual) return;
      servicio.pantallaMostradaEnEstaSesion = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final aunActual = ModalRoute.of(context)?.isCurrent ?? true;
        if (!aunActual) return;
        mostrarActualizacionGuiada(context, info);
      });
    } finally {
      _evaluandoAutoAbrir = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<InfoActualizacion?>(
      valueListenable: ActualizacionService.instancia.disponible,
      builder: (context, info, _) {
        if (info == null) return const SizedBox.shrink();
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            key: const Key('inicio_banner_actualizacion'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E3A5F) : const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kBlue, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.system_update_rounded,
                      color: kBlue,
                      size: 30,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: NoSplitText(
                        'Nueva versión disponible (v${info.version})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const NoSplitText(
                  'Se actualiza aquí mismo paso a paso. Tus datos se mantienen guardados.',
                  style: TextStyle(fontSize: 15),
                ),
                const SizedBox(height: 12),
                DebouncedButton(
                  key: const Key('inicio_descargar_actualizacion'),
                  texto: 'Actualizar ahora',
                  icono: Icons.download_rounded,
                  color: kBlue,
                  alTocar: () => mostrarActualizacionGuiada(
                    context,
                    info,
                    iniciarDescargaAlAbrir: true,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Dos bloques lado a lado; en pantallas angostas o con letra grande van
/// uno debajo del otro, a lo ancho, para que nunca se corte una palabra.
class _ParBloques extends StatelessWidget {
  const _ParBloques({required this.primero, required this.segundo});

  final Widget primero;
  final Widget segundo;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (ResponsiveButtonPair.debeApilar(context, c.maxWidth)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [primero, const SizedBox(height: 14), segundo],
          );
        }
        // Sin IntrinsicHeight: NoSplitText mide con LayoutBuilder, que no
        // entrega alturas intrínsecas. Cada bloque tiene alto mínimo 150.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: primero),
            const SizedBox(width: 14),
            Expanded(child: segundo),
          ],
        );
      },
    );
  }
}
