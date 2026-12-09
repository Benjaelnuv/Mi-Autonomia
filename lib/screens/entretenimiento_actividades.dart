part of 'entretenimiento.dart';

/// Apartado conectado a Firestore (`entretenimiento_publico`) con respaldo
/// en la API pública del Worker (`/entretenimiento`, Wikipedia en español).
class _SeccionEntretenimientoPublico extends StatefulWidget {
  const _SeccionEntretenimientoPublico();

  @override
  State<_SeccionEntretenimientoPublico> createState() =>
      _EstadoSeccionEntretenimientoPublico();
}

class _EstadoSeccionEntretenimientoPublico
    extends State<_SeccionEntretenimientoPublico> {
  late final Stream<List<EntretenimientoPublicoModel>>? _streamFirestore;
  late final Future<List<EntretenimientoPublicoModel>> _respaldoApi;

  @override
  void initState() {
    super.initState();
    _streamFirestore = EntretenimientoPublicoService.streamFirestore();
    _respaldoApi = EntretenimientoPublicoService.obtenerDesdeApiPublica();
  }

  Widget _construirLista(List<EntretenimientoPublicoModel> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NoSplitText(
          'Panoramas públicos de Santiago',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const NoSplitText(
          'Lugares culturales gratuitos actualizados desde información pública.',
          style: TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < items.length; i++) ...[
          _TarjetaLugar(
            nombre: items[i].titulo,
            comuna: items[i].comuna,
            metro: items[i].metro.isNotEmpty
                ? items[i].metro
                : 'Transporte público Santiago',
            icono: items[i].categoria == 'aire_libre'
                ? Icons.park_rounded
                : Icons.museum_rounded,
            colorIcono: items[i].categoria == 'aire_libre' ? kGreen : kBlue,
            descripcion: items[i].descripcion,
            accesibilidad:
                'Entrada ${items[i].costo} · ~${items[i].duracionMin} min · ${items[i].fuente}',
            enlaces: const [_EnlacePictograma.metroL1, _EnlacePictograma.bip],
          ),
          if (i < items.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _streamFirestore;
    if (stream == null) {
      return FutureBuilder<List<EntretenimientoPublicoModel>>(
        future: _respaldoApi,
        builder: (context, snapshot) =>
            _construirLista(snapshot.data ?? const []),
      );
    }
    return StreamBuilder<List<EntretenimientoPublicoModel>>(
      stream: stream,
      builder: (context, fsSnap) {
        final deFirestore = fsSnap.data;
        if (deFirestore != null && deFirestore.isNotEmpty) {
          return _construirLista(deFirestore);
        }
        return FutureBuilder<List<EntretenimientoPublicoModel>>(
          future: _respaldoApi,
          builder: (context, apiSnap) =>
              _construirLista(apiSnap.data ?? const []),
        );
      },
    );
  }
}

// ============================================================================
// PESTAÑA 2: JUEGOS Y TIEMPO LIBRE EN CASA
// ============================================================================
class _PestanaJuegos extends StatelessWidget {
  const _PestanaJuegos();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: const [
        NoSplitText(
          'Juegos y entretenimiento actual',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        SizedBox(height: 6),
        NoSplitText(
          'Recomendaciones actualizadas desde Firestore y juegos accesibles a tu ritmo.',
          style: TextStyle(fontSize: 16),
        ),
        SizedBox(height: 14),
        _TarjetaMonedaPremio(),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Minecraft (Modo Creativo)',
          icono: Icons.grid_view_rounded,
          color: Color(0xFF10B981),
          tipo: 'Construcción libre · Consola, PC y celular',
          consejo: 'En modo Creativo no hay monstruos ni apuro. Construye tu casa o ciudad bloque a bloque a tu propio ritmo.',
        ),
        SizedBox(height: 12),
        // Catálogo mensual en caché + Firestore (`actividades`: películas,
        // videojuegos accesibles y actividades).
        _SeccionActividadesFirestore(),
        SizedBox(height: 12),
        _TarjetaJuegosInteractivos(),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Stardew Valley / Animal Crossing',
          icono: Icons.park_rounded,
          color: Color(0xFF059669),
          tipo: 'Granja y vida tranquila · Sin presión',
          consejo: 'Planta cultivos, decora tu casa y conversa con vecinos en un mundo relajado y sin perder vidas.',
        ),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Just Dance 2025 / Coreografías',
          icono: Icons.music_note_rounded,
          color: Color(0xFFEC4899),
          tipo: 'Baile y movimiento · Música actual',
          consejo: 'Baila siguiendo la pantalla con canciones actuales. Ideal para mover el cuerpo y pasarlo bien.',
        ),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Mario Kart (Conducción asistida)',
          icono: Icons.sports_motorsports_rounded,
          color: kRed,
          tipo: 'Carreras accesibles en equipo',
          consejo: 'Activa el volante inteligente y aceleración automática para disfrutar carreras con amigos o familia.',
        ),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Puzzles, Sudoku y Memoria',
          icono: Icons.extension_rounded,
          color: kYellow,
          tipo: 'Juegos de ingenio en celular',
          consejo: 'Arma rompecabezas digitales o busca parejas de cartas. Ayuda a la concentración y la relajación.',
        ),
        SizedBox(height: 12),
        _TarjetaActividadOcio(
          titulo: 'Dibujo digital y Pixel Art',
          icono: Icons.palette_rounded,
          color: Color(0xFF8B5CF6),
          tipo: 'Arte y descanso mental',
          consejo: 'Colorear por números o crear dibujos en pixel art ayuda a descansar la mente al final del día.',
        ),
      ],
    );
  }
}

/// Tarjeta compacta de acceso a los minijuegos jugables dentro de la app
/// (sin botón "Escuchar" propio para mantener el orden de pruebas en Ocio).
class _TarjetaJuegosInteractivos extends StatelessWidget {
  const _TarjetaJuegosInteractivos();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const acento = Color(0xFF4F46E5);
    return Card(
      color: isDark ? const Color(0xFF1E1B4B) : const Color(0xFFEEF2FF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: acento, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.extension_rounded, color: acento, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: NoSplitText(
                    'Minijuegos para jugar aquí',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilaAdaptable(
              children: [
                BotonArmonioso(
                  key: const Key('juego_camino_numeros_btn'),
                  texto: 'Camino de números',
                  icono: Icons.route_rounded,
                  color: const Color(0xFF1D4ED8),
                  variante: VarianteBoton.primario,
                  compacto: true,
                  alTocar: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PantallaCaminoNumeros(),
                    ),
                  ),
                ),
                BotonArmonioso(
                  key: const Key('juego_rompecabezas_btn'),
                  texto: 'Rompecabezas',
                  icono: Icons.grid_view_rounded,
                  color: const Color(0xFF047857),
                  variante: VarianteBoton.primario,
                  compacto: true,
                  alTocar: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PantallaRompecabezas(),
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

// ============================================================================
// CATÁLOGO MENSUAL DE FIRESTORE (`actividades`) CON CACHÉ LOCAL OFFLINE
// ============================================================================
class _SeccionActividadesFirestore extends StatefulWidget {
  const _SeccionActividadesFirestore();

  @override
  State<_SeccionActividadesFirestore> createState() =>
      _EstadoSeccionActividadesFirestore();
}

class _EstadoSeccionActividadesFirestore
    extends State<_SeccionActividadesFirestore> {
  late final Stream<List<ActividadModel>> _stream;
  String _filtro = 'todas';

  @override
  void initState() {
    super.initState();
    _stream = ActividadesCacheService.streamConCache();
  }

  static String _grupoDe(ActividadModel a) {
    final c = a.categoria.toLowerCase().trim();
    if (c == 'peliculas' || c == 'pelicula' || c == 'cine') return 'peliculas';
    if (c == 'videojuegos' || c == 'videojuego' || c == 'juegos') {
      return 'videojuegos';
    }
    return 'actividades';
  }

  static IconData _iconoDe(String grupo) => switch (grupo) {
    'peliculas' => Icons.movie_rounded,
    'videojuegos' => Icons.sports_esports_rounded,
    _ => Icons.local_activity_rounded,
  };

  static Color _colorDe(String grupo) => switch (grupo) {
    'peliculas' => const Color(0xFF7C3AED),
    'videojuegos' => const Color(0xFF4F46E5),
    _ => const Color(0xFF059669),
  };

  static String _etiquetaGrupo(String grupo) => switch (grupo) {
    'peliculas' => 'Película',
    'videojuegos' => 'Videojuego',
    _ => 'Actividad',
  };

  Widget _botonFiltro(String id, String etiqueta) {
    final activo = _filtro == id;
    const color = Color(0xFF4F46E5);
    return Material(
      color: activo ? color : surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: activo ? color : Theme.of(context).dividerColor, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _filtro = id);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: NoSplitText(
              etiqueta,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: activo ? Colors.white : contentColor(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ActividadModel>>(
      stream: _stream,
      initialData: ActividadesCacheService.datosIniciales,
      builder: (context, snapshot) {
        final items = snapshot.data ?? ActividadesCacheService.datosIniciales;
        if (items.isEmpty) return const SizedBox.shrink();

        final filtrados = _filtro == 'todas'
            ? items
            : items.where((a) => _grupoDe(a) == _filtro).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const NoSplitText(
              'Más películas, juegos y actividades',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const NoSplitText(
              'Catálogo actualizado cada mes y guardado en caché para ver sin internet.',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _botonFiltro('todas', 'Todas'),
                  const SizedBox(width: 8),
                  _botonFiltro('peliculas', 'Películas'),
                  const SizedBox(width: 8),
                  _botonFiltro('videojuegos', 'Videojuegos'),
                  const SizedBox(width: 8),
                  _botonFiltro('actividades', 'Actividades'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtrados.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: NoSplitText(
                    'Aún no hay recomendaciones en esta categoría.',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            for (var i = 0; i < filtrados.length; i++) ...[
              Builder(
                builder: (_) {
                  final a = filtrados[i];
                  final grupo = _grupoDe(a);
                  final detalles = <String>[
                    _etiquetaGrupo(grupo),
                    if (a.costo.isNotEmpty) a.costo,
                    if (a.duracionMin > 0) '~${a.duracionMin} min',
                    if (a.fuente.isNotEmpty) a.fuente,
                  ].join(' · ');
                  return _TarjetaActividadOcio(
                    titulo: a.titulo,
                    icono: _iconoDe(grupo),
                    color: _colorDe(grupo),
                    tipo: detalles,
                    consejo: a.descripcion,
                  );
                },
              ),
              if (i < filtrados.length - 1) const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}
