part of 'asistente_screen.dart';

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
          BotonArmonioso(
            texto: 'Intentar de nuevo',
            icono: Icons.refresh_rounded,
            color: const Color(0xFF0369A1),
            variante: VarianteBoton.primario,
            compacto: true,
            alTocar: onReintentar,
          ),
        ],
      ),
    );
  }
}
