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
import '../shared/widgets/boton_fisico_spring.dart';
import '../shared/widgets/clima_icono.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'actualizacion_screen.dart';
import 'calendar.dart';
import 'asistente_screen.dart';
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
                              '${appState.tasksDone} de ${appState.tasks.length} listas',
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

class _CabeceraInicio extends StatelessWidget {
  const _CabeceraInicio({
    required this.onLock,
    required this.onOpenProfile,
    required this.onOpenSettings,
    required this.onOpenPinSetup,
  });

  final VoidCallback onLock;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenPinSetup;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final h = now.hour;
    final name = appState.username?.trim() ?? '';
    final (saludo, iconoHora, submensaje) = h < 12
        ? (
            '¡Buenos días!',
            Icons.wb_sunny_rounded,
            name.isNotEmpty ? 'Hola, $name.' : 'Hola.',
          )
        : h < 20
        ? (
            '¡Buenas tardes!',
            Icons.wb_twilight_rounded,
            name.isNotEmpty ? 'Hola, $name.' : 'Hola.',
          )
        : (
            '¡Buenas noches!',
            Icons.bedtime_rounded,
            name.isNotEmpty ? 'Hola, $name. Es hora de descansar.' : 'Es hora de descansar.',
          );

    final date =
        '${weekdayNames[now.weekday - 1]} ${now.day} de ${monthNames[now.month - 1]}';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tinta = isDark ? Colors.white : AppTokens.tinta;
    final altoContraste = appState.accessibilityHighContrast;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppTokens.tarjetaOscura : Colors.white,
        borderRadius: BorderRadius.circular(AppTokens.radioGrande),
        border: Border.all(
          color: altoContraste
              ? tinta
              : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
          width: altoContraste ? 2 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(iconoHora, color: tinta, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoSplitText(
                      saludo,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: tinta,
                      ),
                    ),
                    NoSplitText(
                      date,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white70 : AppTokens.tintaSuave,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          NoSplitText(
            submensaje,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: tinta,
            ),
          ),
          const SizedBox(height: 12),
          // Ícono + palabra en cada botón (nunca solo ícono).
          Wrap(
            spacing: AppTokens.separacionToques,
            runSpacing: AppTokens.e8,
            children: [
              _BotonCabecera(
                key: const Key('inicio_boton_pin'),
                icono: appState.pinEnabled
                    ? Icons.lock_rounded
                    : Icons.lock_open_rounded,
                texto: appState.pinEnabled ? 'Bloquear' : 'Crear PIN',
                onTap: appState.pinEnabled ? onLock : onOpenPinSetup,
              ),
              _BotonCabecera(
                key: const Key('inicio_boton_perfil'),
                icono: Icons.person_rounded,
                texto: 'Mi perfil',
                onTap: onOpenProfile,
              ),
              _BotonCabecera(
                key: const Key('inicio_boton_ajustes'),
                icono: Icons.settings_rounded,
                texto: 'Ajustes',
                onTap: onOpenSettings,
              ),
            ],
          ),
          // Sin Firebase (falló al iniciar o en pruebas) no hay clima remoto:
          // la tarjeta se omite y el Inicio sigue funcionando.
          if (Firebase.apps.isNotEmpty) ...[
            const SizedBox(height: 12),
            const _TarjetaClimaInicio(),
          ],
        ],
      ),
    );
  }
}

class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    super.key,
    required this.icono,
    required this.texto,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      icon: Icon(icono, size: 26),
      label: Text(texto, softWrap: false),
      style: OutlinedButton.styleFrom(
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    );
  }
}

/// Bloque a lo ancho del Inicio (pictogramas y tiempo libre).
class _BloqueAncho extends StatelessWidget {
  const _BloqueAncho({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.colores,
    required this.onTap,
  });

  final String titulo;
  final String subtitulo;
  final IconData icono;
  final ColorBloque colores;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ac = appState.accessibilityHighContrast;
    final fg = colores.textoPara(altoContraste: ac);
    return BotonFisicoSpring(
      escalaPresionado: 0.97,
      child: Semantics(
        button: true,
        label: '$titulo. $subtitulo',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: colores.fondoPara(altoContraste: ac),
          shape: _formaTarjeta(context, AppTokens.radioGrande),
          child: InkWell(
            customBorder: _formaTarjeta(context, AppTokens.radioGrande),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 88),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(icono, size: 40, color: fg),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          NoSplitText(
                            titulo,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          NoSplitText(
                            subtitulo,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: fg, size: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TarjetaAsistente extends StatefulWidget {
  const _TarjetaAsistente({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_TarjetaAsistente> createState() => _TarjetaAsistenteState();
}

class _TarjetaAsistenteState extends State<_TarjetaAsistente> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = appState.accessibilityReduceMotion;
    return RepaintBoundary(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Bocadillo estilo pop-up interactivo en escena
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            constraints: const BoxConstraints(maxWidth: 290),
            decoration: BoxDecoration(
              color: AppTokens.azul,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF009DFF).withValues(alpha: 0.28),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: NoSplitText(
                    '¡Tócame para hablar!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 16),
              ],
            ),
          ),

          // Avatar 100% circular sin pulso infinito en reposo (evita gastar
          // GPU/batería a 120 FPS continuos cuando nadie toca la pantalla).
          AnimatedScale(
            scale: reduceMotion || !_pressed ? 1.0 : 0.92,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: Semantics(
              button: true,
              label: 'Mi asistente. Tócame para hablar.',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onTap,
                onTapDown: (_) {
                  HapticFeedback.selectionClick();
                  if (!reduceMotion) setState(() => _pressed = true);
                },
                onTapUp: reduceMotion
                    ? null
                    : (_) => setState(() => _pressed = false),
                onTapCancel: reduceMotion
                    ? null
                    : () => setState(() => _pressed = false),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFE0F2FE),
                    border: Border.all(
                      color: const Color(0xFF009DFF),
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF009DFF).withValues(alpha: 0.28),
                        blurRadius: 10,
                        spreadRadius: 1,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        'assets/Asistente/asistente.png',
                        width: 88,
                        height: 88,
                        cacheWidth: 264,
                        cacheHeight: 264,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.support_agent_rounded,
                          size: 54,
                          color: Color(0xFF009DFF),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          NoSplitText(
            'Mi asistente',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: contentColor(context),
            ),
          ),
          NoSplitText(
            'Pregúntame lo que necesites',
            style: TextStyle(
              fontSize: 16,
              color: contentColor(context).withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta maestra del inicio que se EXPANDE hasta ser su pantalla
/// (transición OpenContainer) y se contrae al volver: la persona entiende
/// que "abrió" la tarjeta que tocó.
///
/// - [guardia]: verificación previa (por ejemplo el PIN de "Mi salud"). Si
///   devuelve `false` la tarjeta no se abre.
/// - Con "Reducir movimiento" se abre sin transición (Duration.zero).
class _TarjetaExpandible extends StatelessWidget {
  const _TarjetaExpandible({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colores,
    required this.pantalla,
    this.guardia,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final ColorBloque colores;
  final Widget Function() pantalla;
  final Future<bool> Function(BuildContext context)? guardia;

  static const duracion = Duration(milliseconds: 340);

  Future<bool> _puedeAbrir(BuildContext context) async {
    HapticFeedback.selectionClick();
    final verificar = guardia;
    if (verificar == null) return true;
    return verificar(context);
  }

  @override
  Widget build(BuildContext context) {
    final color = colores.fondoPara(
      altoContraste: appState.accessibilityHighContrast,
    );
    if (appState.accessibilityReduceMotion) {
      return TarjetaInicio(
        title: title,
        subtitle: subtitle,
        icon: icon,
        colores: colores,
        onTap: () async {
          if (!await _puedeAbrir(context) || !context.mounted) return;
          Navigator.of(context).push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => pantalla(),
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
            ),
          );
        },
      );
    }

    return OpenContainer<void>(
      transitionType: ContainerTransitionType.fadeThrough,
      transitionDuration: duracion,
      tappable: false,
      closedElevation: 3,
      openElevation: 0,
      closedColor: color,
      middleColor: color,
      openColor: Theme.of(context).scaffoldBackgroundColor,
      closedShape: _formaTarjeta(context, AppTokens.radioGrande),
      clipBehavior: Clip.antiAlias,
      openBuilder: (_, _) => pantalla(),
      closedBuilder: (context, abrir) => TarjetaInicio(
        title: title,
        subtitle: subtitle,
        icon: icon,
        colores: colores,
        onTap: () async {
          if (!await _puedeAbrir(context)) return;
          abrir();
        },
      ),
    );
  }
}

class TarjetaInicio extends StatelessWidget {
  const TarjetaInicio({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colores,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final ColorBloque colores;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ac = appState.accessibilityHighContrast;
    final fg = colores.textoPara(altoContraste: ac);
    final forma = _formaTarjeta(context, AppTokens.radioGrande);
    // Resorte físico: se comprime con vibración y rebota al soltar.
    return BotonFisicoSpring(
      child: Semantics(
        button: true,
        label: '$title. $subtitle',
        excludeSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 150),
          child: Material(
            color: colores.fondoPara(altoContraste: ac),
            shape: forma,
            child: InkWell(
              customBorder: forma,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, size: 40, color: fg),
                    const SizedBox(height: 10),
                    NoSplitText(
                      title,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    NoSplitText(
                      subtitle,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HojaCrearPinInicio extends StatefulWidget {
  const _HojaCrearPinInicio();

  @override
  State<_HojaCrearPinInicio> createState() => _EstadoHojaCrearPinInicio();
}

class _EstadoHojaCrearPinInicio extends State<_HojaCrearPinInicio> {
  final _pin1 = TextEditingController();
  final _pin2 = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin1.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final p1 = _pin1.text.trim();
    final p2 = _pin2.text.trim();
    if (p1.length != 4 || !RegExp(r'^\d{4}$').hasMatch(p1)) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'El PIN debe tener exactamente 4 números.');
      return;
    }
    if (p1 != p2) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Los números no coinciden. Escríbelos iguales.');
      return;
    }
    appState.crearPin(p1);
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    if (!mounted) return;
    Navigator.of(context).pop();
    showNotice(
      '¡Clave PIN creada exitosamente! Ahora tu app está protegida.',
      color: kGreen,
      icon: Icons.check_circle_outline,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.lock_open_rounded, size: 56, color: kBlue),
          const SizedBox(height: 10),
          const Text(
            'Crear clave PIN',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Crea una clave de 4 números. Solo tú la sabes.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _pin1,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontSize: 28,
              letterSpacing: 8,
              fontWeight: FontWeight.bold,
            ),
            decoration: const InputDecoration(
              hintText: '••••',
              labelText: 'Nuevo PIN (4 números)',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pin2,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontSize: 28,
              letterSpacing: 8,
              fontWeight: FontWeight.bold,
            ),
            decoration: const InputDecoration(
              hintText: '••••',
              labelText: 'Repite el PIN',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: kRed,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
          const SizedBox(height: 18),
          BotonGrande(
            label: 'Guardar mi clave PIN',
            icon: Icons.check_circle,
            color: kGreen,
            onPressed: _guardar,
          ),
        ],
        ),
      ),
    );
  }
}
