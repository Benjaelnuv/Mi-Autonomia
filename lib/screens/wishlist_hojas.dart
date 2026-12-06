part of 'wishlist.dart';

// ============================================================================
// HOJAS MODALES (Ingreso, Retiro, Depósito, Sacar de Deseo, Nuevo Deseo, Meta)
// ============================================================================

class _HojaIngreso extends StatefulWidget {
  const _HojaIngreso();

  @override
  State<_HojaIngreso> createState() => _EstadoHojaIngreso();
}

class _EstadoHojaIngreso extends State<_HojaIngreso>
    with MixinLimpieza<_HojaIngreso> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late final _ctrlMotivo = registrarLimpieza(
    TextEditingController(text: 'Mi sueldo o trabajo'),
    (controller) => controller.dispose(),
  );
  String? _error;
  String _motivoSeleccionado = 'Mi sueldo o trabajo';

  static const _motivosRapidos = [
    'Mi sueldo o trabajo',
    'Regalo o mesada',
    'Vuelto de compras',
    'Venta o trabajo extra',
  ];

  void _seleccionarMotivo(String motivo) {
    HapticFeedback.selectionClick();
    setState(() {
      _motivoSeleccionado = motivo;
      _ctrlMotivo.text = motivo;
    });
  }

  void _agregarMonto(int extra) {
    HapticFeedback.selectionClick();
    final actual = int.tryParse(_ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final formateado = formatearMontoMiles((actual + extra).toString());
    _ctrl.value = TextEditingValue(
      text: formateado,
      selection: TextSelection.collapsed(offset: formateado.length),
    );
    setState(() => _error = null);
  }

  void _guardar() {
    final monto = (montoDesdeTexto(_ctrl.text) ?? 0).toDouble();
    if (monto <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe un monto mayor a cero.');
      return;
    }

    final motivo = _ctrlMotivo.text.trim();
    final motivoFinal = motivo.isNotEmpty ? motivo : 'Ingreso a mi billetera';

    appState.agregarSueldo(monto, motivoFinal);
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    Navigator.of(context).pop();
    showNotice(
      '¡Agregaste ${money(monto)} a tu billetera por $motivoFinal!',
      color: _verdeOscuro,
      icon: Icons.account_balance_wallet_rounded,
    );
  }

  bool get _hayCambios =>
      _ctrl.text.trim().isNotEmpty || _ctrlMotivo.text.trim().isNotEmpty;

  Future<bool> _confirmarSalida() async {
    if (!_hayCambios) return true;
    return confirm(
      context,
      '¿Quieres salir sin guardar este ingreso de dinero?',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalida();
        if (salir && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: TituloHoja('Ingresar dinero a mi billetera'),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 28),
                  tooltip: 'Cerrar sin guardar',
                  onPressed: () async {
                    final salir = await _confirmarSalida();
                    if (salir && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ),
          const Text(
            '¿Cuánto dinero vas a agregar?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final monto in [1000, 5000, 10000, 20000])
                ActionChip(
                  backgroundColor: _verde.withValues(alpha: 0.12),
                  label: Text(
                    '+${money(monto)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _tono(context, _verdeOscuro, _verde),
                    ),
                  ),
                  onPressed: () => _agregarMonto(monto),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: const [FormateadorMilesMonto()],
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            decoration: InputDecoration(
              prefixText: '\$ ',
              hintText: '0',
              errorText: _error,
              suffixIcon: BotonDictadoInput(
                controller: _ctrl,
                esMonto: true,
                onDictado: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              filled: true,
              fillColor: surfaceColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '¿Por qué entra este dinero?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in _motivosRapidos)
                ChoiceChip(
                  label: Text(m),
                  selected: _motivoSeleccionado == m,
                  onSelected: (_) => _seleccionarMotivo(m),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrlMotivo,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              labelText: 'Motivo del ingreso',
              hintText: 'Ejemplo: Mi sueldo o mesada',
              prefixIcon: const Icon(Icons.source_rounded, color: _verde),
              suffixIcon: BotonDictadoInput(controller: _ctrlMotivo),
              filled: true,
              fillColor: surfaceColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 18),
          BotonGrande(
            label: 'Guardar en mi billetera',
            icon: Icons.check_circle_rounded,
            color: _verde,
            onPressed: _guardar,
          ),
        ],
      ),
    ),
  );
  }
}

class _HojaRetiro extends StatefulWidget {
  const _HojaRetiro();

  @override
  State<_HojaRetiro> createState() => _EstadoHojaRetiro();
}

class _EstadoHojaRetiro extends State<_HojaRetiro>
    with MixinLimpieza<_HojaRetiro> {
  late final _ctrlMonto = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  late final _ctrlMotivo = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  String? _error;
  bool _esGastoEsencial = true;

  void _guardar() {
    final monto = (montoDesdeTexto(_ctrlMonto.text) ?? 0).toDouble();
    if (monto <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe un monto mayor a cero.');
      return;
    }
    if (monto > appState.saldoBilletera) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'No tienes suficiente dinero en tu billetera.');
      return;
    }

    final motivo = _ctrlMotivo.text.trim();
    final ok = appState.retirarDinero(
      monto,
      motivo.isNotEmpty ? motivo : (_esGastoEsencial ? 'Gasto necesario' : 'Antojo o microgasto'),
      esGastoEsencial: _esGastoEsencial,
    );
    if (!ok) return;

    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    Navigator.of(context).pop();
    if (!_esGastoEsencial) {
      showNotice(
        'Retiraste ${money(monto)} para un antojo. 🥤\nRecuerda: cuidar tus gastos te ayuda a ahorrar más.',
        color: const Color(0xFFD97706),
        icon: Icons.tips_and_updates_rounded,
      );
    } else {
      showNotice(
        'Retiraste ${money(monto)} para un gasto necesario. 👍',
        color: _rojoOscuro,
        icon: Icons.remove_circle_outline_rounded,
      );
    }
  }

  bool get _hayCambios =>
      _ctrlMonto.text.trim().isNotEmpty || _ctrlMotivo.text.trim().isNotEmpty;

  Future<bool> _confirmarSalida() async {
    if (!_hayCambios) return true;
    return confirm(
      context,
      '¿Quieres salir sin retirar dinero de tu billetera?',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalida();
        if (salir && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: TituloHoja('Retirar dinero de mi billetera'),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 28),
                  tooltip: 'Cerrar sin guardar',
                  onPressed: () async {
                    final salir = await _confirmarSalida();
                    if (salir && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ),
          Text(
            'Tienes ${money(appState.saldoBilletera)} disponibles.',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrlMonto,
            keyboardType: TextInputType.number,
            inputFormatters: const [FormateadorMilesMonto()],
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            decoration: InputDecoration(
              prefixText: '\$ ',
              hintText: '0',
              errorText: _error,
              suffixIcon: BotonDictadoInput(
                controller: _ctrlMonto,
                esMonto: true,
                onDictado: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              filled: true,
              fillColor: surfaceColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Selector: gasto esencial vs microgasto/antojo
          const Text(
            '¿En qué lo usas?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _esGastoEsencial = true);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: _esGastoEsencial
                          ? kGreen.withValues(alpha: 0.15)
                          : surfaceColor(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _esGastoEsencial ? kGreen : Colors.grey.shade400,
                        width: _esGastoEsencial ? 2.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: _esGastoEsencial ? kGreen : const Color(0xFF475569),
                          size: 30,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Gasto\nnecesario',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: _esGastoEsencial ? kGreen : null,
                          ),
                        ),
                        Text(
                          'Transporte,\ncomida, salud',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _esGastoEsencial = false);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: !_esGastoEsencial
                          ? kYellow.withValues(alpha: 0.15)
                          : surfaceColor(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: !_esGastoEsencial ? kYellow : Colors.grey.shade400,
                        width: !_esGastoEsencial ? 2.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.local_drink_rounded,
                          color: !_esGastoEsencial ? const Color(0xFF9A6200) : const Color(0xFF475569),
                          size: 30,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Antojo o\nmicrogasto',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: !_esGastoEsencial ? const Color(0xFF9A6200) : null,
                          ),
                        ),
                        Text(
                          'Bebidas, dulces,\nsnacks',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!_esGastoEsencial) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
              ),
              child: const Row(
                children: [
                  Icon(Icons.tips_and_updates_rounded, color: Color(0xFFB45309), size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Consejo: Evitar bebidas azucaradas cuida tu salud y te ayuda a ahorrar más.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _ctrlMotivo,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              hintText: '¿En qué la vas a usar? (opcional)',
              suffixIcon: BotonDictadoInput(controller: _ctrlMotivo),
              filled: true,
              fillColor: surfaceColor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          const SizedBox(height: 18),
          BotonGrande(
            label: 'Confirmar retiro',
            icon: Icons.check_circle_rounded,
            color: _rojo,
            onPressed: _guardar,
          ),
        ],
      ),
    ),
  );
  }
}

class _HojaDeposito extends StatefulWidget {
  const _HojaDeposito({this.initial});
  final Deseo? initial;

  @override
  State<_HojaDeposito> createState() => _EstadoHojaDeposito();
}

class _EstadoHojaDeposito extends State<_HojaDeposito>
    with MixinLimpieza<_HojaDeposito> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  Deseo? _wish;
  String? _error;

  bool get _hayCambios => _ctrl.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _wish = widget.initial ?? (appState.wishes.isNotEmpty ? appState.wishes.first : null);
    // Redibuja para que PopScope sepa si hay un monto escrito.
    _ctrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _guardar() {
    if (_wish == null) {
      setState(() => _error = 'Primero crea un deseo para ahorrar.');
      return;
    }
    final monto = (montoDesdeTexto(_ctrl.text) ?? 0).toDouble();
    if (monto <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe un monto mayor a cero.');
      return;
    }
    if (monto > appState.saldoBilletera) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'No tienes suficiente dinero en tu billetera libre.');
      return;
    }

    final cumplido = appState.deposit(_wish!, monto);
    if (cumplido) {
      // Se lanza antes de cerrar la hoja: vive en el Overlay raíz.
      CelebracionLogro.mostrar(
        context,
        mensaje: '¡Lograste tu deseo "${_wish!.name}"!',
      );
    }
    Navigator.of(context).pop();

    if (cumplido) {
      HapticFeedback.mediumImpact();
      showNotice(
        '¡Felicitaciones! 🎉 Cumpliste tu meta "${_wish!.name}".',
        color: _verdeOscuro,
        coin: true,
      );
    } else {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
      showNotice(
        'Guardaste ${money(monto)} para "${_wish!.name}".',
        color: _verdeOscuro,
        icon: Icons.savings_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (appState.wishes.isEmpty) {
      return Column(
        children: [
          const TituloHoja('Guardar dinero en un deseo'),
          const _AvisoVacio(
            mensaje: 'Aún no has creado ningún deseo.\nToca "Nuevo deseo" para crear tu primera meta.',
            icon: Icons.star_border_rounded,
          ),
          BotonGrande(
            label: 'Crear un deseo',
            icon: Icons.add_rounded,
            color: _amarillo,
            foreground: kInk,
            onPressed: () {
              Navigator.pop(context);
              showSheet<void>(context, const _HojaNuevoDeseo());
            },
          ),
        ],
      );
    }

    return PopScope(
      // RF-15: si ya escribió un monto, pide confirmación antes de salir.
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        HapticFeedback.heavyImpact();
        final salir = await confirm(
          context,
          '¿Quieres salir sin guardar este ahorro?',
        );
        if (salir && context.mounted) Navigator.of(context).pop();
      },
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloHoja('Guardar dinero en un deseo'),
        Text(
          'Tienes ${money(appState.saldoBilletera)} libres en tu billetera.',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<Deseo>(
          initialValue: _wish,
          items: [
            for (final w in appState.wishes)
              DropdownMenuItem(
                value: w,
                child: Text('${w.name} (${money(w.saved)} / ${money(w.goal)})'),
              ),
          ],
          onChanged: (v) => setState(() => _wish = v),
          decoration: InputDecoration(
            labelText: 'Elige tu deseo',
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: const [FormateadorMilesMonto()],
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          decoration: InputDecoration(
            prefixText: '\$ ',
            hintText: '0',
            errorText: _error,
            suffixIcon: BotonDictadoInput(
              controller: _ctrl,
              esMonto: true,
              onDictado: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 18),
        BotonGrande(
          label: 'Ahorrar en este deseo',
          icon: Icons.savings_rounded,
          color: _verde,
          onPressed: _guardar,
        ),
      ],
      ),
    );
  }
}

class _HojaSacarDeDeseo extends StatefulWidget {
  const _HojaSacarDeDeseo({required this.wish});
  final Deseo wish;

  @override
  State<_HojaSacarDeDeseo> createState() => _EstadoHojaSacarDeDeseo();
}

class _EstadoHojaSacarDeDeseo extends State<_HojaSacarDeDeseo>
    with MixinLimpieza<_HojaSacarDeDeseo> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  String? _error;

  void _guardar() {
    final monto = (montoDesdeTexto(_ctrl.text) ?? 0).toDouble();
    if (monto <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe un monto mayor a cero.');
      return;
    }
    if (monto > widget.wish.saved) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'El monto supera lo guardado en este deseo.');
      return;
    }

    final ok = appState.withdraw(widget.wish, monto);
    if (!ok) return;

    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    Navigator.of(context).pop();
    showNotice(
      'Sacaste ${money(monto)} de "${widget.wish.name}". Volvieron a tu billetera.',
      color: _rojoOscuro,
      icon: Icons.account_balance_wallet_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloHoja('Sacar dinero de "${widget.wish.name}"'),
        Text(
          'Tienes guardados ${money(widget.wish.saved)} en este deseo.',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: const [FormateadorMilesMonto()],
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          decoration: InputDecoration(
            prefixText: '\$ ',
            hintText: '0',
            errorText: _error,
            suffixIcon: BotonDictadoInput(
              controller: _ctrl,
              esMonto: true,
              onDictado: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 18),
        BotonGrande(
          label: 'Devolver a mi billetera',
          icon: Icons.check_circle_rounded,
          color: _rojo,
          onPressed: _guardar,
        ),
      ],
    );
  }
}

class _HojaAumentarMeta extends StatefulWidget {
  const _HojaAumentarMeta({required this.wish});
  final Deseo wish;

  @override
  State<_HojaAumentarMeta> createState() => _EstadoHojaAumentarMeta();
}

class _EstadoHojaAumentarMeta extends State<_HojaAumentarMeta>
    with MixinLimpieza<_HojaAumentarMeta> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(
      text: formatearMontoMiles(widget.wish.goal.toInt().toString()),
    ),
    (c) => c.dispose(),
  );
  String? _error;

  void _guardar() {
    final nuevaMeta = (montoDesdeTexto(_ctrl.text) ?? 0).toDouble();
    if (nuevaMeta <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe un precio meta válido.');
      return;
    }

    appState.updateWishGoal(widget.wish, nuevaMeta);
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    Navigator.of(context).pop();
    showNotice(
      'La nueva meta de "${widget.wish.name}" es ${money(nuevaMeta)}.',
      color: _amarilloOscuro,
      icon: Icons.edit_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloHoja('Cambiar meta de "${widget.wish.name}"'),
        const Text(
          '¿Cuál es el nuevo precio o meta?',
          style: TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: const [FormateadorMilesMonto()],
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          decoration: InputDecoration(
            prefixText: '\$ ',
            errorText: _error,
            suffixIcon: BotonDictadoInput(
              controller: _ctrl,
              esMonto: true,
              onDictado: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 18),
        BotonGrande(
          label: 'Guardar nueva meta',
          icon: Icons.check_circle_rounded,
          color: _amarillo,
          foreground: kInk,
          onPressed: _guardar,
        ),
      ],
    );
  }
}

class _HojaNuevoDeseo extends StatefulWidget {
  const _HojaNuevoDeseo();

  @override
  State<_HojaNuevoDeseo> createState() => _EstadoHojaNuevoDeseo();
}

class _EstadoHojaNuevoDeseo extends State<_HojaNuevoDeseo>
    with MixinLimpieza<_HojaNuevoDeseo> {
  late final _ctrlNombre = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  late final _ctrlMeta = registrarLimpieza(
    TextEditingController(),
    (c) => c.dispose(),
  );
  IconData _icon = Icons.headphones_rounded;
  String? _error;

  static const _iconos = [
    Icons.headphones_rounded,
    Icons.videogame_asset_rounded,
    Icons.checkroom_rounded,
    Icons.smartphone_rounded,
    Icons.watch_rounded,
    Icons.sports_soccer_rounded,
    Icons.directions_bus_rounded,
    Icons.local_pizza_rounded,
    Icons.flight_rounded,
  ];

  void _guardar() {
    final nombre = _ctrlNombre.text.trim();
    if (nombre.isEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe el nombre de lo que quieres comprarte.');
      return;
    }
    final meta = (montoDesdeTexto(_ctrlMeta.text) ?? 0).toDouble();
    if (meta <= 0) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Escribe cuánto cuesta tu deseo.');
      return;
    }

    appState.addWish(
      Deseo(name: nombre, goal: meta, icon: _icon),
    );

    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
    Navigator.of(context).pop();
    showNotice(
      '¡Agregaste tu deseo "$nombre"!',
      color: _amarilloOscuro,
      icon: Icons.star_rounded,
    );
  }

  bool get _hayCambios =>
      _ctrlNombre.text.trim().isNotEmpty || _ctrlMeta.text.trim().isNotEmpty;

  Future<bool> _confirmarSalida() async {
    if (!_hayCambios) return true;
    return confirm(
      context,
      '¿Quieres salir sin guardar este deseo?',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalida();
        if (salir && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: TituloHoja('Nuevo deseo para ahorrar'),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 28),
                tooltip: 'Cerrar sin guardar',
                onPressed: () async {
                  final salir = await _confirmarSalida();
                  if (salir && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
          const Text('¿Qué te gustaría comprarte?', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 8),
          TextField(
          controller: _ctrlNombre,
          style: const TextStyle(fontSize: 18),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Ejemplo: Zapatillas, Audífonos...',
            suffixIcon: BotonDictadoInput(controller: _ctrlNombre),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 14),
        const Text('¿Cuánto cuesta?', style: TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrlMeta,
          keyboardType: TextInputType.number,
          inputFormatters: const [FormateadorMilesMonto()],
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          decoration: InputDecoration(
            prefixText: '\$ ',
            hintText: '20.000',
            errorText: _error,
            suffixIcon: BotonDictadoInput(
              controller: _ctrlMeta,
              esMonto: true,
              onDictado: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Elige un ícono:', style: TextStyle(fontSize: 16)),
        const SizedBox(height: 10),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final icon in _iconos)
                Material(
                  color: _icon == icon
                      ? _amarillo.withValues(alpha: 0.28)
                      : surfaceColor(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: _icon == icon
                          ? _amarilloOscuro
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: _icon == icon ? 2.5 : 1.2,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _icon = icon);
                    },
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: Center(
                        child: Icon(
                          icon,
                          size: 28,
                          color: _icon == icon
                              ? _tono(context, _amarilloOscuro, _amarillo)
                              : contentColor(context),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        BotonGrande(
          label: 'Guardar mi nuevo deseo',
          icon: Icons.star_rounded,
          color: _amarillo,
          foreground: kInk,
          onPressed: _guardar,
        ),
      ],
    ),
  );
  }
}
