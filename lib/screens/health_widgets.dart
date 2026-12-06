part of 'health.dart';

// ------------------------------------------------- Pasos y Sueño

class _TarjetaPasos extends StatefulWidget {
  const _TarjetaPasos();

  @override
  State<_TarjetaPasos> createState() => _EstadoTarjetaPasos();
}

class _EstadoTarjetaPasos extends State<_TarjetaPasos>
    with WidgetsBindingObserver {
  StreamSubscription<StepCount>? _sub;
  EstadoSensorPasos _estado = EstadoSensorPasos.verificando;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_conectarSensor());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al volver desde los ajustes del teléfono, reintenta conectar automáticamente.
    if (state == AppLifecycleState.resumed &&
        _estado != EstadoSensorPasos.conectado) {
      unawaited(_conectarSensor());
    }
  }

  Future<void> _conectarSensor() async {
    if (mounted) {
      setState(() => _estado = EstadoSensorPasos.verificando);
    }
    await _sub?.cancel();
    _sub = null;

    final permiso = await PasosService.solicitarPermiso();
    if (!mounted) return;
    if (permiso != EstadoSensorPasos.conectado) {
      setState(() => _estado = permiso);
      return;
    }

    _sub = PasosService.escuchar(
      onPasos: (total) {
        if (mounted && _estado != EstadoSensorPasos.conectado) {
          setState(() => _estado = EstadoSensorPasos.conectado);
        }
        appState.actualizarPasosDesdeSensor(total);
      },
      onError: () {
        if (mounted) {
          setState(() => _estado = EstadoSensorPasos.requierePermiso);
        }
      },
    );

    if (mounted) {
      setState(
        () => _estado = _sub != null
            ? EstadoSensorPasos.conectado
            : EstadoSensorPasos.noDisponible,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final pasos = appState.pasosHoy;
        final meta = appState.metaPasos;
        final progreso = meta > 0 ? (pasos / meta).clamp(0.0, 1.0) : 0.0;
        final km = (pasos * 0.0007).toStringAsFixed(1);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final conectado = _estado == EstadoSensorPasos.conectado;
        final permanente = _estado == EstadoSensorPasos.bloqueadoPermanente;

        return Material(
          color: surfaceColor(context),
          borderRadius: BorderRadius.circular(22),
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Semantics(
                      label:
                          'Progreso de pasos: ${(progreso * 100).round()} por ciento. '
                          '$pasos de $meta pasos.',
                      excludeSemantics: true,
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 68,
                              height: 68,
                              child: CircularProgressIndicator(
                                value: progreso,
                                strokeWidth: 6,
                                backgroundColor: isDark
                                    ? Colors.white12
                                    : const Color(0xFFE2E8F0),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  kGreen,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.directions_walk_rounded,
                              color: kGreen,
                              size: 32,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const NoSplitText(
                            'Pasos de hoy',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          NoSplitText(
                            '$pasos de $meta pasos · $km km',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          NoSplitText(
                            conectado
                                ? 'Conectado al sensor del teléfono'
                                : _estado == EstadoSensorPasos.verificando
                                ? 'Conectando con tu teléfono...'
                                : 'Falta activar el sensor de pasos',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: conectado ? kGreen : kRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!conectado && _estado != EstadoSensorPasos.verificando) ...[
                  const SizedBox(height: 12),
                  NoSplitText(
                    permanente
                        ? 'Para contar tus pasos solos, activa el permiso de Actividad física en los ajustes del teléfono.'
                        : 'Necesitamos tu permiso para conectarnos al contador de pasos integrado de tu teléfono.',
                    style: const TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  DebouncedButton(
                    key: const Key('salud_conectar_pasos'),
                    texto: permanente
                        ? 'Abrir permisos del teléfono'
                        : 'Conectar contador de pasos',
                    icono: permanente
                        ? Icons.settings_rounded
                        : Icons.sensors_rounded,
                    color: kGreen,
                    colorTexto: Colors.white,
                    alTocar: () async {
                      if (permanente) {
                        await PasosService.abrirAjustes();
                      } else {
                        await _conectarSensor();
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TarjetaSueno extends StatelessWidget {
  const _TarjetaSueno();

  String _formatoDuracion(int minutos) {
    final h = minutos ~/ 60;
    final m = minutos % 60;
    return m == 0 ? '$h horas' : '$h h $m min';
  }

  String _horaCorta(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final durmiendo = appState.inicioSueno;
        final mins = appState.minutosSuenoHoy;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        const morado = Color(0xFF6D28D9);

        if (durmiendo != null) {
          final transcurridos = DateTime.now()
              .difference(durmiendo)
              .inMinutes
              .clamp(0, 1440);
          return Container(
            key: const Key('salud_modo_sueno_activo'),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF818CF8),
                width: 2,
              ),
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF312E81),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Icon(
                        Icons.nights_stay_rounded,
                        color: Color(0xFFFDE68A),
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const NoSplitText(
                            'Modo sueño activo 🌙',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          NoSplitText(
                            'Descansando desde las ${_horaCorta(durmiendo)}'
                            '${transcurridos > 0 ? " · ${_formatoDuracion(transcurridos)}" : ""}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFC7D2FE),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const NoSplitText(
                  'La app está en modo descanso. Que tengas una buena noche; toca el botón cuando despiertes.',
                  style: TextStyle(
                    fontSize: 15,
                    color: Color(0xFFE0E7FF),
                  ),
                ),
                const SizedBox(height: 14),
                DebouncedButton(
                  key: const Key('salud_terminar_sueno'),
                  texto: 'Ya desperté',
                  icono: Icons.wb_sunny_rounded,
                  color: const Color(0xFFF59E0B),
                  colorTexto: const Color(0xFF0F172A),
                  alTocar: () {
                    final dormido = appState.finalizarSueno();
                    showNotice(
                      '¡Buenos días! Dormiste ${_formatoDuracion(dormido)}.',
                      color: kGreen,
                      icon: Icons.wb_sunny_rounded,
                    );
                  },
                ),
              ],
            ),
          );
        }

        return Material(
          color: surfaceColor(context),
          borderRadius: BorderRadius.circular(22),
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: morado.withValues(
                        alpha: isDark ? 0.3 : 0.14,
                      ),
                      child: const Icon(
                        Icons.bedtime_rounded,
                        color: morado,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const NoSplitText(
                            'Mi sueño',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          NoSplitText(
                            mins > 0
                                ? 'Último descanso: ${_formatoDuracion(mins)}'
                                : 'Registra tus horas de descanso.',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DebouncedButton(
                  key: const Key('salud_iniciar_sueno'),
                  texto: 'Me voy a dormir',
                  icono: Icons.nights_stay_rounded,
                  color: morado,
                  colorTexto: Colors.white,
                  alTocar: () {
                    appState.iniciarSueno();
                    showNotice(
                      'Modo sueño activado 🌙. Toca "Ya desperté" al levantarte.',
                      color: morado,
                      icon: Icons.bedtime_rounded,
                    );
                  },
                ),
                const SizedBox(height: 10),
                const NoSplitText(
                  'O elige cuántas horas dormiste:',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final horas in const [6, 7, 8, 9])
                      ChoiceChip(
                        label: Text('$horas h'),
                        selected: mins == horas * 60,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          appState.registrarSuenoManual(horas * 60);
                          showNotice(
                            'Descanso anotado: $horas horas.',
                            color: morado,
                            icon: Icons.bedtime_rounded,
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------- Comida del día

/// Sprites pixel art con el mismo estilo visual para las 5 comidas del día.
const _spritesHorario = {
  0: 'desayuno',
  1: 'almuerzo',
  2: 'once',
  3: 'cena',
  4: 'colacion',
};

class _FichaHorario extends StatelessWidget {
  const _FichaHorario({
    required this.slot,
    required this.onAdd,
    required this.onRemove,
  });
  final int slot;
  final VoidCallback onAdd;
  final void Function(Comida) onRemove;

  @override
  Widget build(BuildContext context) {
    final (name, icon) = mealSlots[slot];
    final sprite = _spritesHorario[slot];
    final meals = appState.mealsTodayIn(slot);
    final has = meals.isNotEmpty;

    return Material(
      color: surfaceColor(context),
      borderRadius: BorderRadius.circular(22),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onAdd,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: kRed.withValues(alpha: 0.18),
                    child: sprite != null
                        ? SpriteDecorativo(sprite, size: 40)
                        : Icon(icon, size: 34, color: kRed),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NoSplitText(
                          name,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        NoSplitText(
                          has ? '¡Listo!' : 'Toca para agregar',
                          style: TextStyle(
                            fontSize: 17,
                            color: contentColor(context).withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Mismo círculo de "listo" que en Mis tareas.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: has
                          ? kGreen
                          : Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                      border: Border.all(
                        color: has
                            ? kGreen
                            : Theme.of(context).colorScheme.outline,
                        width: 3,
                      ),
                    ),
                    child: has
                        ? const Icon(Icons.check, color: Colors.white, size: 32)
                        : const Icon(Icons.add, size: 30),
                  ),
                ],
              ),
              if (has) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final grupo in _agruparComidas(meals))
                      _ChipComida(
                        meal: grupo.muestra,
                        cantidad: grupo.cantidad,
                        onLongPress: () => onRemove(grupo.muestra),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Agrupa alimentos repetidos (ej: "Vaso de agua ×4") para evitar ruido visual.
List<({Comida muestra, int cantidad})> _agruparComidas(List<Comida> lista) {
  final mapa = <String, ({Comida muestra, int cantidad})>{};
  for (final m in lista) {
    final clave = '${m.name.trim().toLowerCase()}|${m.sweet}';
    final previo = mapa[clave];
    if (previo == null) {
      mapa[clave] = (muestra: m, cantidad: 1);
    } else {
      mapa[clave] = (muestra: m, cantidad: previo.cantidad + 1);
    }
  }
  return mapa.values.toList();
}

class _ChipComida extends StatelessWidget {
  const _ChipComida({
    required this.meal,
    required this.onLongPress,
    this.cantidad = 1,
  });
  final Comida meal;
  final int cantidad;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final esAgua = meal.name.toLowerCase().contains('agua');
    final color = esAgua
        ? kBlue
        : meal.sweet
        ? kYellow
        : kGreen;
    return Material(
      color: color.withValues(alpha: meal.sweet ? 0.3 : 0.18),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                esAgua
                    ? Icons.water_drop_rounded
                    : meal.sweet
                    ? Icons.cookie
                    : Icons.eco,
                size: 20,
                color: meal.sweet ? contentColor(context) : color,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  cantidad > 1 ? '${meal.name} ×$cantidad' : meal.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotaMedico extends StatelessWidget {
  const _NotaMedico();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: surfaceColor(context),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Row(
      children: [
        Icon(Icons.info, color: kBlue),
        SizedBox(width: 12),
        Expanded(
          child: NoSplitText(
            'Esta app te acompaña, pero no reemplaza a tu médico ni a tu nutricionista.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------- Hoja para agregar

class _HojaAgregarComida extends StatefulWidget {
  const _HojaAgregarComida({required this.slot});
  final int slot;

  @override
  State<_HojaAgregarComida> createState() => _EstadoHojaAgregarComida();
}

class _EstadoHojaAgregarComida extends State<_HojaAgregarComida>
    with MixinLimpieza<_HojaAgregarComida> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late int _slot = widget.slot;
  CategoriaAlimento _categoria = CategoriaAlimento.comida;
  final Set<Alimento> _picked = {};
  bool _otherIsSweet = false;
  bool _error = false;

  int get _cantidad => _picked.length + (_ctrl.text.trim().isEmpty ? 0 : 1);

  void _save() {
    final typed = _ctrl.text.trim();
    final nuevas = [
      for (final f in _picked)
        Comida(name: f.name, slot: _slot, sweet: f.sweet),
      if (typed.isNotEmpty)
        Comida(name: typed, slot: _slot, sweet: _otherIsSweet),
    ];
    if (nuevas.isEmpty) {
      setState(() => _error = true);
      return;
    }
    final vasosAntes = appState.waterGlassesToday;
    appState.addMeals(nuevas);
    if (appState.metaVasos > 0 &&
        vasosAntes < appState.metaVasos &&
        appState.waterGlassesToday >= appState.metaVasos) {
      CelebracionLogro.mostrar(context, mensaje: '¡Meta de agua lograda!');
    }
    Navigator.of(context).pop();

    final anySweet = nuevas.any((m) => m.sweet);
    if (!anySweet && appState.slotsDone == mealSlots.length) {
      showNotice(
        '¡Registraste todas tus comidas de hoy! Eres genial 🌟',
        sprite: 'estrella',
      );
    } else if (!anySweet) {
      showNotice('¡Qué rico y saludable! Bien ahí 🥗', icon: Icons.eco);
    } else if (appState.sweetsToday > EstadoAplicacion.sweetLimit) {
      showNotice(
        'Hoy ya comiste varios dulces. ¡Mañana seguimos, tú puedes!',
        color: kBlue,
        icon: Icons.favorite,
      );
    } else {
      showNotice(
        'Un dulcecito de vez en cuando está bien 😊',
        color: kBlue,
        icon: Icons.cookie,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.of(context).size.width - 40 - 20) / 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloHoja('¿Qué comiste?'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < mealSlots.length; i++)
              ChoiceChip(
                label: Text(
                  mealSlots[i].$1,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                avatar: Icon(mealSlots[i].$2, size: 20),
                showCheckmark: false,
                selected: _slot == i,
                selectedColor: kRed.withValues(alpha: 0.2),
                side: BorderSide(
                  color: _slot == i ? kRed : Colors.transparent,
                  width: 2,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _slot = i);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                key: const Key('salud_cat_bebestibles'),
                avatar: const Icon(Icons.local_drink_rounded, size: 20),
                label: const Text(
                  'Bebestibles',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                showCheckmark: false,
                selected: _categoria == CategoriaAlimento.bebestible,
                selectedColor: kBlue.withValues(alpha: 0.2),
                side: BorderSide(
                  color: _categoria == CategoriaAlimento.bebestible
                      ? kBlue
                      : Colors.transparent,
                  width: 2,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _categoria = CategoriaAlimento.bebestible);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                key: const Key('salud_cat_comidas'),
                avatar: const Icon(Icons.restaurant_rounded, size: 20),
                label: const Text(
                  'Comidas',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                showCheckmark: false,
                selected: _categoria == CategoriaAlimento.comida,
                selectedColor: kGreen.withValues(alpha: 0.2),
                side: BorderSide(
                  color: _categoria == CategoriaAlimento.comida
                      ? kGreen
                      : Colors.transparent,
                  width: 2,
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() => _categoria = CategoriaAlimento.comida);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _categoria == CategoriaAlimento.bebestible
              ? 'Elige tus bebestibles:'
              : 'Elige tus comidas (saludables o chatarra):',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final f in foodMenu.where((a) => a.categoria == _categoria))
              SizedBox(
                width: w,
                child: _FichaAlimento(
                  food: f,
                  selected: _picked.contains(f),
                  onTap: () => setState(() {
                    if (!_picked.remove(f)) {
                      _picked.add(f);
                      // Advertencia suave al elegir algo azucarado o chatarra.
                      if (f.sweet) {
                        HapticFeedback.heavyImpact();
                      } else {
                        HapticFeedback.selectionClick();
                      }
                    } else {
                      HapticFeedback.selectionClick();
                    }
                    _error = false;
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('O escríbela tú:', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrl,
          maxLength: 30,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(fontSize: 20),
          onChanged: (_) => setState(() => _error = false),
          decoration: InputDecoration(
            hintText: 'Mi comida...',
            suffixIcon: BotonDictadoInput(
              controller: _ctrl,
              onDictado: (_) => setState(() => _error = false),
            ),
            filled: true,
            fillColor: surfaceColor(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (_ctrl.text.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('¿Qué tipo de comida es?', style: TextStyle(fontSize: 18)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _FichaTipo(
                  label: 'Saludable',
                  icon: Icons.eco,
                  color: kGreen,
                  selected: !_otherIsSweet,
                  onTap: () => setState(() => _otherIsSweet = false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FichaTipo(
                  label: 'Dulce',
                  icon: Icons.cookie,
                  color: kYellow,
                  selected: _otherIsSweet,
                  onTap: () => setState(() => _otherIsSweet = true),
                ),
              ),
            ],
          ),
        ],
        if (_error)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Elige una comida o escríbela 😊',
              style: TextStyle(fontSize: 18, color: kRed),
            ),
          ),
        const SizedBox(height: 16),
        BotonGrande(
          label: _cantidad > 1 ? 'Listo ($_cantidad)' : 'Listo',
          icon: Icons.check_circle,
          color: kGreen,
          onPressed: _save,
        ),
      ],
    );
  }
}

/// Fondo de las fichas sin elegir (igual que en Mis tareas, con modo oscuro).
Color _fondoFicha(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.surfaceContainerHighest
    : kBg;

class _FichaAlimento extends StatelessWidget {
  const _FichaAlimento({
    required this.food,
    required this.selected,
    required this.onTap,
  });
  final Alimento food;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = food.sweet ? kYellow : kGreen;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.25)
              : _fondoFicha(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 3,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    food.icon,
                    size: 40,
                    color: food.sweet ? contentColor(context) : kGreen,
                  ),
                  const SizedBox(height: 4),
                  NoSplitText(
                    food.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  NoSplitText(
                    food.sweet
                        ? (food.categoria == CategoriaAlimento.bebestible
                            ? 'Azucarada'
                            : 'Chatarra / dulce')
                        : 'Saludable',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
            if (selected)
              const Positioned(
                top: 0,
                right: 4,
                child: Icon(Icons.check_circle, color: kGreen, size: 24),
              ),
          ],
        ),
      ),
    );
  }
}

class _FichaTipo extends StatelessWidget {
  const _FichaTipo({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.25)
              : _fondoFicha(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 3,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 28,
              color: color == kYellow ? contentColor(context) : color,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}


