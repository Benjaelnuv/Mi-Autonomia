part of 'wishlist.dart';

enum _AccionDeseo { deposito, sacar, aumentarMeta, eliminar }

class _PestanaDeseos extends StatelessWidget {
  const _PestanaDeseos();

  Future<void> _showWishActions(BuildContext context, Deseo wish) async {
    Widget opcion(
      IconData icon,
      Color color,
      String label,
      _AccionDeseo value, {
      Color fg = Colors.white,
    }) => ListTile(
      leading: CircleAvatar(
        backgroundColor: color,
        child: Icon(icon, color: fg),
      ),
      title: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.pop(context, value);
      },
    );

    final action = await showModalBottomSheet<_AccionDeseo>(
      context: context,
      backgroundColor: surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            opcion(Icons.savings_rounded, _verde, 'Ahorrar más dinero', _AccionDeseo.deposito),
            opcion(
              Icons.remove_circle_outline_rounded,
              _rojo,
              'Sacar dinero (vuelve a mi billetera)',
              _AccionDeseo.sacar,
            ),
            opcion(
              Icons.edit_rounded,
              _amarillo,
              'Cambiar precio / meta',
              _AccionDeseo.aumentarMeta,
              fg: kInk,
            ),
            opcion(
              Icons.delete_outline_rounded,
              _rojo,
              'Eliminar deseo',
              _AccionDeseo.eliminar,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (!context.mounted || action == null) return;
    switch (action) {
      case _AccionDeseo.deposito:
        await showSheet<void>(context, _HojaDeposito(initial: wish));
      case _AccionDeseo.sacar:
        await showSheet<void>(context, _HojaSacarDeDeseo(wish: wish));
      case _AccionDeseo.aumentarMeta:
        await showSheet<void>(context, _HojaAumentarMeta(wish: wish));
      case _AccionDeseo.eliminar:
        await _removeWish(context, wish);
    }
  }

  Future<void> _removeWish(BuildContext context, Deseo wish) async {
    final cumplido = wish.progress >= 1;
    final pregunta = cumplido
        ? '¿Eliminar "${wish.name}"? Ya lo cumpliste y compraste tu meta.'
        : wish.saved > 0
        ? '¿Eliminar "${wish.name}"?\nSus ${money(wish.saved)} volverán a tu billetera.'
        : '¿Eliminar "${wish.name}"?';

    final accepted = await confirm(context, pregunta);
    if (!accepted || !context.mounted) return;

    final devuelto = wish.saved;
    appState.removeWish(wish);
    HapticFeedback.heavyImpact();

    showNotice(
      devuelto > 0 && !cumplido
          ? 'Se eliminó "${wish.name}". Volvieron ${money(devuelto)} a tu billetera.'
          : 'Se eliminó el deseo "${wish.name}".',
      icon: Icons.delete_rounded,
      color: _rojoOscuro,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // Tarjeta de total ahorrado en deseos
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: surfaceColor(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _amarillo, width: 3.5),
                boxShadow: [
                  BoxShadow(
                    color: _amarillo.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SpriteDecorativo('alcancia', size: 54),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const NoSplitText(
                              'Total guardado en deseos',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: ContadorAnimado(
                                valor: appState.totalSaved,
                                formato: money,
                                estilo: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  color: _tono(context, _verdeOscuro, _verde),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ResponsiveButtonPair(
                    principal: _BotonAccionSemaforo(
                      icon: Icons.savings_rounded,
                      label: 'Ahorrar',
                      color: _verde,
                      textColor: Colors.white,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaDeposito());
                      },
                    ),
                    secundario: _BotonAccionSemaforo(
                      icon: Icons.star_rounded,
                      label: 'Nuevo deseo',
                      color: _amarillo,
                      textColor: kInk,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaNuevoDeseo());
                      },
                    ),
                  ),
                ],
              ),
            ),

            if (appState.wishes.isEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                decoration: BoxDecoration(
                  color: surfaceColor(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: const _AvisoVacio(
                  mensaje: 'Aún no tienes deseos guardados.\nToca la estrella amarilla "Nuevo deseo" para crear tu primera meta.',
                  icon: Icons.star_border_rounded,
                ),
              ),

            // Lista de deseos
            for (final w in appState.wishes)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _TarjetaDeseoAnimada(
                  wish: w,
                  onTap: () => _showWishActions(context, w),
                ),
              ),

            // Historial de depósitos
            if (appState.deposits.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Text(
                  'Mis aportes a deseos',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                decoration: BoxDecoration(
                  color: surfaceColor(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  children: [
                    for (final d in appState.deposits.take(8))
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: (d.amount >= 0 ? _verde : _rojo)
                              .withValues(alpha: 0.15),
                          child: Icon(
                            d.amount >= 0
                                ? Icons.savings_rounded
                                : Icons.remove_circle_outline_rounded,
                            color: d.amount >= 0 ? _verde : _rojo,
                          ),
                        ),
                        title: Text(
                          d.wishName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${d.date.day}/${d.date.month}/${d.date.year}',
                          style: const TextStyle(fontSize: 16),
                        ),
                        trailing: Text(
                          '${d.amount >= 0 ? '+' : ''}${money(d.amount)}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: d.amount >= 0
                                ? _tono(context, _verdeOscuro, _verde)
                                : _tono(context, _rojoOscuro, _rojo),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ============================================================================
// COMPONENTES VISUALES ACCESIBLES
// ============================================================================

class _BotonAccionSemaforo extends StatefulWidget {
  const _BotonAccionSemaforo({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  @override
  State<_BotonAccionSemaforo> createState() => _BotonAccionSemaforoState();
}

class _BotonAccionSemaforoState extends State<_BotonAccionSemaforo> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = appState.accessibilityReduceMotion;

    return AnimatedScale(
      scale: reduceMotion || !_pressed ? 1.0 : 0.94,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: widget.color,
        borderRadius: BorderRadius.circular(20),
        elevation: _pressed ? 1 : 3,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: 26, color: widget.textColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: NoSplitText(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: widget.textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResumenPill extends StatelessWidget {
  const _ResumenPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: NoSplitText(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaRegistro extends StatelessWidget {
  const _FilaRegistro({required this.movimiento});
  final MovimientoBilletera movimiento;

  @override
  Widget build(BuildContext context) {
    final (icon, color, prefijo, detalle) = switch (movimiento.tipo) {
      TipoMovimiento.ingreso => (
        Icons.arrow_downward_rounded,
        _verde,
        '+',
        movimiento.detalle.isEmpty ? 'Ingreso a billetera' : movimiento.detalle,
      ),
      TipoMovimiento.retiro => (
        Icons.arrow_upward_rounded,
        _rojo,
        '-',
        movimiento.detalle.isEmpty ? 'Retiro o gasto' : movimiento.detalle,
      ),
      TipoMovimiento.aDeseo => (
        Icons.star_rounded,
        _amarilloOscuro,
        '-',
        'Guardado para ${movimiento.detalle}',
      ),
      TipoMovimiento.deDeseo => (
        Icons.savings_rounded,
        _verde,
        '+',
        'Volvió de ${movimiento.detalle}',
      ),
    };

    final fechaStr = '${movimiento.date.day}/${movimiento.date.month}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(
        detalle,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(fechaStr, style: const TextStyle(fontSize: 16)),
      trailing: Text(
        '$prefijo${money(movimiento.amount)}',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: movimiento.tipo == TipoMovimiento.retiro
              ? _tono(context, _rojoOscuro, _rojo)
              : movimiento.tipo == TipoMovimiento.ingreso ||
                    movimiento.tipo == TipoMovimiento.deDeseo
              ? _tono(context, _verdeOscuro, _verde)
              : _tono(context, _amarilloOscuro, _amarillo),
        ),
      ),
    );
  }
}

class _TarjetaDeseoAnimada extends StatefulWidget {
  const _TarjetaDeseoAnimada({required this.wish, required this.onTap});
  final Deseo wish;
  final VoidCallback onTap;

  @override
  State<_TarjetaDeseoAnimada> createState() => _TarjetaDeseoAnimadaState();
}

class _TarjetaDeseoAnimadaState extends State<_TarjetaDeseoAnimada> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final wish = widget.wish;
    final cumplido = wish.progress >= 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = appState.accessibilityReduceMotion;

    final colorBorde = cumplido
        ? _verde
        : (isDark ? Colors.white12 : const Color(0xFFE2E8F0));

    return AnimatedScale(
      scale: reduceMotion || !_pressed ? 1.0 : 0.96,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: surfaceColor(context),
        borderRadius: BorderRadius.circular(24),
        elevation: cumplido ? 3 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colorBorde, width: cumplido ? 3 : 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: wish.progress.clamp(0.0, 1.0),
                      ),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (context, progreso, _) {
                        final pct = (progreso * 100).round();
                        return Semantics(
                          label: '$pct por ciento ahorrado',
                          child: SizedBox(
                            width: 66,
                            height: 66,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 66,
                                  height: 66,
                                  child: CircularProgressIndicator(
                                    value: progreso,
                                    strokeWidth: 6,
                                    backgroundColor: isDark
                                        ? Colors.white12
                                        : const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      cumplido ? _verde : _amarilloOscuro,
                                    ),
                                  ),
                                ),
                                CircleAvatar(
                                  radius: 25,
                                  backgroundColor: cumplido
                                      ? _verde.withValues(alpha: 0.2)
                                      : _amarillo.withValues(alpha: 0.2),
                                  child: Icon(
                                    wish.icon,
                                    color: cumplido ? _verde : _amarilloOscuro,
                                    size: 28,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NoSplitText(
                            wish.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          NoSplitText(
                            '${money(wish.saved)} de ${money(wish.goal)} · ${(wish.progress * 100).clamp(0, 100).round()}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: cumplido
                                  ? _tono(context, _verdeOscuro, _verde)
                                  : contentColor(context).withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (cumplido)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _verde,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '¡Logrado! 🎉',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Icon(Icons.more_vert_rounded, color: Color(0xFF475569)),
                  ],
                ),
                const SizedBox(height: 14),

                // Barra de progreso animada sin saltos bruscos
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: wish.progress),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 14,
                        backgroundColor: isDark
                            ? Colors.white12
                            : const Color(0xFFE2E8F0),
                        color: cumplido ? _verde : _amarillo,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvisoVacio extends StatelessWidget {
  const _AvisoVacio({required this.mensaje, required this.icon});
  final String mensaje;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 48, color: const Color(0xFF64748B)),
          const SizedBox(height: 12),
          NoSplitText(
            mensaje,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.35),
          ),
        ],
      ),
    );
  }
}

