part of 'home.dart';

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
