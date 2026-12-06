part of 'home.dart';

class _TarjetaClimaInicio extends StatefulWidget {
  const _TarjetaClimaInicio();

  @override
  State<_TarjetaClimaInicio> createState() => _TarjetaClimaInicioState();
}

/// Hoja modal del detalle del clima con buscador de comunas de Santiago.
/// Al ser un StatefulWidget propio, el TextEditingController se libera en
/// `dispose()` solo cuando termina la animación de cierre del modal.
class _HojaDetalleClima extends StatefulWidget {
  const _HojaDetalleClima({
    required this.clima,
    required this.local,
    required this.comunasFuture,
  });

  final ClimaModel? clima;
  final LocalWeather? local;
  final Future<List<ComunaSantiago>> comunasFuture;

  @override
  State<_HojaDetalleClima> createState() => _HojaDetalleClimaState();
}

class _HojaDetalleClimaState extends State<_HojaDetalleClima> {
  final TextEditingController _buscadorCtrl = TextEditingController();

  @override
  void dispose() {
    _buscadorCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clima = widget.clima;
    final local = widget.local;
    final pronostico = clima?.proximosDiasDesde() ?? const <PronosticoClima>[];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nombreComunaActual = clima?.comuna.isNotEmpty == true
        ? clima!.comuna
        : nombreComunaPorId(appState.comuna);

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: EdgeInsets.fromLTRB(
            22,
            16,
            22,
            22 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Row(
              children: [
                if (clima != null)
                  ClimaIcono(
                    mensaje: clima.mensaje,
                    probLluvia: clima.probLluvia,
                    tempMax: clima.tempMax,
                    tempMin: clima.tempMin,
                    size: 40,
                  ),
                if (clima != null) const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        'Clima en $nombreComunaActual',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        clima != null
                            ? '${clima.mensaje} • ${clima.tempMin}° a ${clima.tempMax}°'
                            : local?.summary ?? 'Información local',
                        style: TextStyle(
                          fontSize: 16,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close_rounded, size: 28),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (clima != null && clima.recomendacionVestimenta.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2C1E14)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF9A3412)
                        : const Color(0xFFFDBA74),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.checkroom_rounded,
                      color: Color(0xFFEA580C),
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Qué ropa ponerte hoy',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? const Color(0xFFFDBA74)
                                  : const Color(0xFF9A3412),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            clima.recomendacionVestimenta,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              color: isDark
                                  ? const Color(0xFFFFEDD5)
                                  : const Color(0xFF7C2D12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            const NoSplitText(
              'Cambiar comuna de Santiago',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('buscador_comuna_clima'),
              controller: _buscadorCtrl,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(
                hintText: 'Busca tu comuna (ej. Maipú, Buin...)',
                prefixIcon: const Icon(Icons.search_rounded, size: 26),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BotonDictadoInput(
                      controller: _buscadorCtrl,
                      reemplazarTexto: true,
                      compacto: true,
                      onDictado: (_) => setState(() {}),
                    ),
                    if (_buscadorCtrl.text.isNotEmpty)
                      IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close_rounded),
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        padding: const EdgeInsets.all(6),
                        onPressed: () {
                          _buscadorCtrl.clear();
                          setState(() {});
                        },
                      ),
                  ],
                ),
                filled: true,
                fillColor: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<ComunaSantiago>>(
              future: widget.comunasFuture,
              initialData: kComunasSantiago,
              builder: (context, comunasSnap) {
                final filtradas = filtrarComunas(
                  comunasSnap.data ?? kComunasSantiago,
                  _buscadorCtrl.text,
                );
                if (filtradas.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: NoSplitText(
                      'No encontré esa comuna. Prueba con otro nombre.',
                      style: TextStyle(fontSize: 16),
                    ),
                  );
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final com in filtradas)
                      ChoiceChip(
                        avatar: appState.comuna == com.id
                            ? const Icon(Icons.check_circle_rounded, size: 20)
                            : const Icon(Icons.location_on_outlined, size: 18),
                        label: Text(
                          com.nombre,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        selected: appState.comuna == com.id,
                        onSelected: (selected) {
                          if (!selected) return;
                          HapticFeedback.selectionClick();
                          FocusScope.of(context).unfocus();
                          appState.setComuna(com.id);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                );
              },
            ),
            if (pronostico.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Próximos días',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              for (final dia in pronostico)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      ClimaIcono(
                        mensaje: dia.mensaje,
                        probLluvia: dia.probLluvia,
                        tempMax: dia.tempMax,
                        tempMin: dia.tempMin,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${dia.fechaFormateada}: ${dia.mensaje} (${dia.tempMin}° a ${dia.tempMax}°)',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TarjetaClimaInicioState extends State<_TarjetaClimaInicio> {
  final _firestore = FirestoreService();
  final _locationWeather = LocationWeatherService();
  late final Future<LocalWeather?> _localWeather;
  late final Future<List<ComunaSantiago>> _comunasFuture;
  late String _comunaActual;
  late Stream<ClimaModel?> _climaStream;

  @override
  void initState() {
    super.initState();
    _comunaActual = appState.comuna;
    _climaStream = _firestore.streamClima(_comunaActual);
    _localWeather = _locationWeather.loadWeather();
    _comunasFuture = _firestore.obtenerComunasDisponibles();
    appState.addListener(_alCambiarEstado);
  }

  void _alCambiarEstado() {
    if (!mounted) return;
    if (appState.comuna != _comunaActual) {
      setState(() {
        _comunaActual = appState.comuna;
        _climaStream = _firestore.streamClima(_comunaActual);
      });
    }
  }

  @override
  void dispose() {
    appState.removeListener(_alCambiarEstado);
    super.dispose();
  }

  void _mostrarDetalleClima(
    BuildContext context,
    ClimaModel? clima,
    LocalWeather? local,
  ) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _HojaDetalleClima(
        clima: clima,
        local: local,
        comunasFuture: _comunasFuture,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FutureBuilder<LocalWeather?>(
      future: _localWeather,
      builder: (context, localSnapshot) {
        return StreamBuilder<ClimaModel?>(
          key: ValueKey<String>(_comunaActual),
          stream: _climaStream,
          builder: (context, snapshot) {
            final clima = snapshot.data;
            final local = localSnapshot.data;
            if (clima == null && local == null) {
              return const SizedBox.shrink();
            }

            final nombreComuna = clima != null && clima.comuna.isNotEmpty
                ? clima.comuna
                : nombreComunaPorId(_comunaActual);

            final String titulo = clima != null
                ? 'Hoy en $nombreComuna: ${clima.mensaje} (${clima.tempMin}° a ${clima.tempMax}°)'
                : 'Hoy en $nombreComuna: ${local?.summary ?? 'Clima local'}';

            final String recomendacion = clima?.recomendacionVestimenta ?? '';

            return Material(
              color: isDark ? const Color(0xFF1E2638) : const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _mostrarDetalleClima(context, clima, local),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      if (clima != null)
                        ClimaIcono(
                          mensaje: clima.mensaje,
                          probLluvia: clima.probLluvia,
                          tempMax: clima.tempMax,
                          tempMin: clima.tempMin,
                          size: 32,
                        )
                      else if (local != null)
                        ClimaIcono(
                          mensaje: local.message,
                          tempMax: local.maximum,
                          tempMin: local.minimum,
                          size: 32,
                        ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : const Color(0xFF0369A1),
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (recomendacion.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                recomendacion,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white70
                                      : const Color(0xFF334155),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 24,
                        color: isDark
                            ? Colors.white54
                            : const Color(0xFF0369A1),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Borde de 2 px puro cuando "Alto contraste" está activo (Parte 4.2).
ShapeBorder _formaTarjeta(BuildContext context, double radio) {
  final oscuro = Theme.of(context).brightness == Brightness.dark;
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radio),
    side: appState.accessibilityHighContrast
        ? BorderSide(color: oscuro ? Colors.white : Colors.black, width: 2)
        : BorderSide.none,
  );
}

