import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/voz/tts_service.dart';

import '../features/pictogramas/catalogo_pictogramas.dart';
import '../features/pictogramas/pantalla_auxilio_sos.dart';
import '../features/pictogramas/pantalla_guia_viaje.dart';
import '../features/pictogramas/pantalla_pictogramas.dart';
import '../models/actividad_model.dart';
import '../models/entretenimiento_publico_model.dart';
import '../services/actividades_cache_service.dart';
import '../services/entretenimiento_publico_service.dart';
import 'mapa_ubicacion_screen.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../shared/base/no_split_text.dart';
import '../shared/widgets/boton_fisico_spring.dart';
import '../shared/widgets/coin_flip_widget.dart';
import '../features/mi_dia/adaptivo.dart';

/// Abre el comunicador ya filtrado y con la frase gigante a la vista.
void abrirPictograma(
  BuildContext context, {
  required CategoriaPictograma categoria,
  String? pictogramaId,
}) {
  HapticFeedback.selectionClick();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PantallaPictogramas(
        categoriaInicial: categoria,
        pictogramaInicialId: pictogramaId,
      ),
    ),
  );
}

/// Lee un texto en voz alta (es-CL). Si la voz falla, el texto sigue en
/// pantalla. Inyectable en pruebas con [hablarTiempoLibre].
Future<void> Function(String texto) hablarTiempoLibre = (texto) async {
  // Sin voz disponible: no pasa nada, el texto sigue en pantalla.
  await TtsService.instancia.hablar(texto);
};

/// Botón "Escuchar" (ícono + palabra, alto mínimo táctil).
class _BotonEscuchar extends StatelessWidget {
  const _BotonEscuchar({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () {
      HapticFeedback.selectionClick();
      hablarTiempoLibre(texto);
    },
    icon: const Icon(Icons.volume_up_rounded, size: 24),
    label: const NoSplitText(
      'Escuchar',
      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
    style: OutlinedButton.styleFrom(
      minimumSize: Size(0, altoMinimoTactil(context)),
    ),
  );
}

enum _SeccionTiempoLibre { salir, enCasa }

/// "Mi tiempo libre" (Fase F1): tres opciones grandes en vez de pestañas.
class PantallaEntretenimiento extends StatefulWidget {
  const PantallaEntretenimiento({super.key});

  @override
  State<PantallaEntretenimiento> createState() =>
      _EstadoPantallaEntretenimiento();
}

class _EstadoPantallaEntretenimiento extends State<PantallaEntretenimiento> {
  _SeccionTiempoLibre _seccion = _SeccionTiempoLibre.salir;

  void _abrirSos() {
    HapticFeedback.heavyImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const PantallaAuxilioSos(),
      ),
    );
  }

  Widget _opcion({
    required IconData icono,
    required String texto,
    required Color color,
    required bool activa,
    required VoidCallback onTap,
    bool compactoEnScroll = false,
  }) {
    final etiqueta = NoSplitText(
      texto,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: activa ? Colors.white : contentColor(context),
      ),
    );
    return Semantics(
      button: true,
      selected: activa,
      label: texto,
      excludeSemantics: true,
      child: Material(
        color: activa ? color : surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: compactoEnScroll
                    ? MainAxisSize.min
                    : MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icono, size: 20, color: activa ? Colors.white : color),
                  const SizedBox(width: 4),
                  if (compactoEnScroll) etiqueta else Flexible(child: etiqueta),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi tiempo libre'),
        backgroundColor: isDark
            ? const Color(0xFF1E1B4B)
            : const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Barra compacta de 1 sola fila (56dp en vez de ocupar media pantalla).
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: textoGrande(context)
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _opcion(
                            icono: Icons.place_rounded,
                            texto: 'Salir',
                            color: const Color(0xFF047857),
                            activa: _seccion == _SeccionTiempoLibre.salir,
                            compactoEnScroll: true,
                            onTap: () => setState(
                              () => _seccion = _SeccionTiempoLibre.salir,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _opcion(
                            icono: Icons.home_rounded,
                            texto: 'En casa',
                            color: const Color(0xFF4F46E5),
                            activa: _seccion == _SeccionTiempoLibre.enCasa,
                            compactoEnScroll: true,
                            onTap: () => setState(
                              () => _seccion = _SeccionTiempoLibre.enCasa,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _opcion(
                            icono: Icons.sos_rounded,
                            texto: 'Necesito ayuda',
                            color: const Color(0xFFB91C1C),
                            activa: false,
                            compactoEnScroll: true,
                            onTap: _abrirSos,
                          ),
                        ],
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: _opcion(
                            icono: Icons.place_rounded,
                            texto: 'Salir',
                            color: const Color(0xFF047857),
                            activa: _seccion == _SeccionTiempoLibre.salir,
                            onTap: () => setState(
                              () => _seccion = _SeccionTiempoLibre.salir,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _opcion(
                            icono: Icons.home_rounded,
                            texto: 'En casa',
                            color: const Color(0xFF4F46E5),
                            activa: _seccion == _SeccionTiempoLibre.enCasa,
                            onTap: () => setState(
                              () => _seccion = _SeccionTiempoLibre.enCasa,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: _opcion(
                            icono: Icons.sos_rounded,
                            texto: 'Necesito ayuda',
                            color: const Color(0xFFB91C1C),
                            activa: false,
                            onTap: _abrirSos,
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: _seccion == _SeccionTiempoLibre.salir
                  ? const _PestanaSalidas()
                  : const _PestanaJuegos(),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PESTAÑA 1: SALIDAS SEGURAS EN SANTIAGO Y PROVIDENCIA
// ============================================================================
class _PestanaSalidas extends StatelessWidget {
  const _PestanaSalidas();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: const [
        _TarjetaSOSPerdido(),
        SizedBox(height: 14),
        _TarjetaMapaReal(),
        SizedBox(height: 18),
        NoSplitText(
          'Panoramas tranquilos y predecibles',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        SizedBox(height: 6),
        NoSplitText(
          'Lugares amigables en Providencia con senderos planos, baños y cerca del Metro.',
          style: TextStyle(fontSize: 16),
        ),
        SizedBox(height: 14),
        _TarjetaLugar(
          nombre: 'Parque de las Esculturas',
          comuna: 'Providencia',
          metro: 'Metro Pedro de Valdivia (Línea 1)',
          icono: Icons.park_rounded,
          colorIcono: kGreen,
          descripcion: 'Paseo al aire libre junto al río Mapocho. Senderos planos sin obstáculos, esculturas grandes y pasto para descansar.',
          accesibilidad: 'Poco ruido · Baños públicos · Accesible en silla',
          enlaces: [_EnlacePictograma.metroL1, _EnlacePictograma.bip],
        ),
        SizedBox(height: 12),
        _TarjetaLugar(
          nombre: 'Parque Inés de Suárez',
          comuna: 'Providencia',
          metro: 'Metro Inés de Suárez (Línea 6)',
          icono: Icons.nature_people_rounded,
          colorIcono: Color(0xFF10B981),
          descripcion: 'Gran parque arbolado con guardias de seguridad, bancas con sombra y zonas para caminar a tu propio ritmo.',
          accesibilidad: 'Cerrado y seguro · Baños limpios · Fácil orientación',
          enlaces: [_EnlacePictograma.metroL6, _EnlacePictograma.bip],
        ),
        SizedBox(height: 12),
        _TarjetaLugar(
          nombre: 'Biblioteca Municipal de Providencia',
          comuna: 'Providencia',
          metro: 'Metro Manuel Montt (Línea 1)',
          icono: Icons.local_library_rounded,
          colorIcono: kBlue,
          descripcion: 'Espacio silencioso para mirar revistas ilustradas, cómics y descansar escuchando música con audífonos.',
          accesibilidad: 'Climatizado · Silencioso · Personal amable',
          enlaces: [_EnlacePictograma.metroL1, _EnlacePictograma.bip],
        ),
        SizedBox(height: 12),
        _TarjetaLugar(
          nombre: 'Paseo Costanera',
          comuna: 'Providencia',
          metro: 'Metro Tobalaba (Línea 1 y 4)',
          icono: Icons.storefront_rounded,
          colorIcono: kYellow,
          descripcion: 'Paseo techado ideal para días de mucho calor o lluvia. Variedad de heladerías y tiendas conocidas.',
          accesibilidad:
              'Techado · Conexión directa a Metro · Seguridad continua',
          enlaces: [_EnlacePictograma.metroL1, _EnlacePictograma.bip],
        ),
        SizedBox(height: 12),
        _TarjetaLugar(
          nombre: 'Talleres APM y Comunidad',
          comuna: 'Providencia',
          metro: 'Cercano a sede habitual',
          icono: Icons.groups_rounded,
          colorIcono: Color(0xFF8B5CF6),
          descripcion: 'Encuentros con amigos y compañeros para compartir rutinas, manualidades y proyectos de autonomía.',
          accesibilidad:
              'Ambiente inclusivo · Espacio accesible · Rutina conocida',
          enlaces: [_EnlacePictograma.micro, _EnlacePictograma.bip],
        ),
        SizedBox(height: 20),
        _SeccionEntretenimientoPublico(),
      ],
    );
  }
}

/// Acceso directo al mapa real con la ubicación GPS actual del teléfono.
class _TarjetaMapaReal extends StatelessWidget {
  const _TarjetaMapaReal();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F2922) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF047857), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.map_rounded, color: Color(0xFF047857), size: 32),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoSplitText(
                      'Mapa con mi ubicación real',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    NoSplitText(
                      'Mira dónde estás ahora y qué lugares hay cerca.',
                      style: TextStyle(fontSize: 15),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaMapaUbicacion(),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF047857),
              foregroundColor: Colors.white,
              minimumSize: Size(double.infinity, altoMinimoTactil(context)),
            ),
            icon: const Icon(Icons.my_location_rounded, size: 26),
            label: const NoSplitText(
              'Abrir mapa',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('entretenimiento_guia_metro_btn'),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaGuiaViajeMetro(),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF047857),
              side: const BorderSide(color: Color(0xFF047857), width: 2),
              minimumSize: Size(double.infinity, altoMinimoTactil(context)),
            ),
            icon: const Icon(Icons.alt_route_rounded, size: 24),
            label: const NoSplitText(
              'Cómo llegar en Metro',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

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
        // Recomendaciones dinámicas del apartado `entretenimiento_publico` de Firestore.
        _SeccionEntretenimientoPublico(),
        SizedBox(height: 12),
        // Catálogo mensual en caché + Firestore (`actividades`: películas,
        // videojuegos accesibles y actividades).
        _SeccionActividadesFirestore(),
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

// ============================================================================
// TARJETA DE SEGURIDAD SOS: ¿TE SIENTES PERDIDO?
// ============================================================================
class _TarjetaSOSPerdido extends StatelessWidget {
  const _TarjetaSOSPerdido();

  String get emergencyPhone {
    final phone = appState.emergencyPhone?.trim();
    if (phone == null || !RegExp(r'^[0-9]{4,15}$').hasMatch(phone)) {
      return '133';
    }
    return phone;
  }

  void _mostrarDialogoPerdido(BuildContext context) {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.shield_rounded, color: Color(0xFFD97706), size: 30),
            SizedBox(width: 8),
            Text('¡Mantén la calma!'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sigue estos pasos con tranquilidad:',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const _PasoSos(
                numero: '1',
                texto: 'Quédate en un lugar iluminado y concurrido.',
              ),
              const SizedBox(height: 8),
              const _PasoSos(
                numero: '2',
                texto: 'Busca a un guardia de Metro o Carabinero.',
              ),
              const SizedBox(height: 8),
              const _PasoSos(
                numero: '3',
                texto: 'Muestra esta pantalla con tu dirección guardada.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mi información de apoyo:',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nombre: ${appState.username ?? "Usuario"}\nCiudad: Santiago, Providencia\nContacto seguro: $emergencyPhone',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Entendido',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF59E0B), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFFD97706),
                child: Icon(Icons.help_rounded, color: Colors.white, size: 26),
              ),
              SizedBox(width: 12),
              Expanded(
                child: NoSplitText(
                  '¿Te sientes perdido o desorientado?',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const NoSplitText(
            'Estás seguro. Toca un botón para pedir ayuda o ver qué hacer.',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF78350F),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.heavyImpact();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => const PantallaAuxilioSos(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.sos_rounded, size: 26),
            label: const NoSplitText(
              'Mostrar "Necesito ayuda"',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () => abrirPictograma(
              context,
              categoria: CategoriaPictograma.emocionSalud,
              pictogramaId: 'necesito_ayuda',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.record_voice_over, size: 24),
            label: const NoSplitText(
              'Abrir pictogramas con voz',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
          ),
          const SizedBox(height: 10),
          // La llamada está en la pantalla SOS (segundo botón): aquí no se
          // llama con un solo toque (Fase F1).
          ElevatedButton.icon(
            onPressed: () => _mostrarDialogoPerdido(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB45309),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.info_outline, size: 22),
            label: const NoSplitText(
              'Qué hacer',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ),
          const SizedBox(height: 10),
          // Seguridad digital: "Esta pantalla me pide dinero o tarjeta".
          OutlinedButton.icon(
            onPressed: () {
              HapticFeedback.heavyImpact();
              abrirPictograma(
                context,
                categoria: CategoriaPictograma.emocionSalud,
                pictogramaId: 'seguridad_digital',
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF92400E),
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              side: const BorderSide(color: Color(0xFFD97706), width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.phonelink_lock_rounded, size: 24),
            label: const NoSplitText(
              'Una pantalla me pide dinero',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasoSos extends StatelessWidget {
  const _PasoSos({required this.numero, required this.texto});
  final String numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: const Color(0xFFD97706),
          child: Text(
            numero,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(fontSize: 16))),
      ],
    );
  }
}

// ============================================================================
// TARJETA DE LUGAR / SALIDA
// ============================================================================
class _TarjetaLugar extends StatelessWidget {
  const _TarjetaLugar({
    required this.nombre,
    required this.comuna,
    required this.metro,
    required this.icono,
    required this.colorIcono,
    required this.descripcion,
    required this.accesibilidad,
    this.enlaces = const [],
  });

  final String nombre;
  final String comuna;
  final String metro;
  final IconData icono;
  final Color colorIcono;
  final String descripcion;
  final String accesibilidad;

  /// Atajos al comunicador de pictogramas (categoría Transporte).
  final List<_EnlacePictograma> enlaces;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: colorIcono.withValues(alpha: 0.15),
                  child: Icon(icono, color: colorIcono, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        nombre,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      NoSplitText(
                        '$comuna · $metro',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NoSplitText(descripcion, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.accessibility_new_rounded, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: NoSplitText(
                      accesibilidad,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _BotonEscuchar(texto: '$nombre. $descripcion Cómo llegar: $metro.'),
            if (enlaces.isNotEmpty) ...[
              const SizedBox(height: 10),
              const NoSplitText(
                'Cómo llegar:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final enlace in enlaces) _ChipPictograma(enlace: enlace),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TARJETA DE ACTIVIDAD DE OCIO / VIDEOJUEGO
// ============================================================================
class _TarjetaActividadOcio extends StatelessWidget {
  const _TarjetaActividadOcio({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.tipo,
    required this.consejo,
  });

  final String titulo;
  final IconData icono;
  final Color color;
  final String tipo;
  final String consejo;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(icono, color: color, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        titulo,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      NoSplitText(
                        tipo,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NoSplitText(consejo, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 10),
            _BotonEscuchar(texto: '$titulo. $consejo'),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PUENTE TIEMPO LIBRE ➔ PICTOGRAMAS DE TRANSPORTE (Parte 3.2)
// ============================================================================
enum _EnlacePictograma {
  metroL1('Ver pictograma Metro Línea 1', '🔴', 'metro_l1', Color(0xFFD32F2F)),
  metroL6('Ver pictograma Metro Línea 6', '🟣', 'metro_l6', Color(0xFF7B1FA2)),
  micro('Ver pictograma micro Red', '🚌', 'micro_red', Color(0xFFC62828)),
  bip('Tarjeta Bip', '💳', 'tarjeta_bip', Color(0xFF1565C0));

  const _EnlacePictograma(this.texto, this.emoji, this.pictogramaId, this.color);

  final String texto;
  final String emoji;
  final String pictogramaId;
  final Color color;
}

class _ChipPictograma extends StatelessWidget {
  const _ChipPictograma({required this.enlace});

  final _EnlacePictograma enlace;

  @override
  Widget build(BuildContext context) {
    return BotonFisicoSpring(
      haptico: false,
      child: OutlinedButton(
        onPressed: () => abrirPictograma(
          context,
          categoria: CategoriaPictograma.transporte,
          pictogramaId: enlace.pictogramaId,
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          side: BorderSide(color: enlace.color, width: 2),
          backgroundColor: enlace.color.withValues(alpha: 0.08),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(enlace.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Flexible(
              child: NoSplitText(
                enlace.texto,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: enlace.color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MONEDA LÚDICA DE RECOMPENSA (Parte 5.3)
// Se desbloquea al completar una rutina o todas las tareas del día: una
// dinámica segura que reemplaza la tentación de apps de apuestas.
// ============================================================================
class _TarjetaMonedaPremio extends StatelessWidget {
  const _TarjetaMonedaPremio();

  bool get _desbloqueada =>
      appState.algunaRutinaCompletadaHoy ||
      (appState.tasks.isNotEmpty && appState.tasksDone == appState.tasks.length);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final desbloqueada = _desbloqueada;
        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFD4AF37), width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: desbloqueada
                ? const Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.emoji_events_rounded,
                              color: Color(0xFFD4AF37), size: 30),
                          SizedBox(width: 10),
                          Expanded(
                            child: NoSplitText(
                              'Moneda de premio',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6),
                      NoSplitText(
                        '¡Cumpliste tu rutina! Lanza la moneda para celebrar. '
                        'Es solo un juego: aquí no se apuesta plata.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                      SizedBox(height: 10),
                      CoinFlipWidget(diametro: 150),
                    ],
                  )
                : const Row(
                    children: [
                      Opacity(
                        opacity: 0.45,
                        child: SpriteMoneda(size: 52, animate: false),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NoSplitText(
                              'Moneda de premio',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 2),
                            NoSplitText(
                              'Completa una rutina o tus tareas de hoy para lanzarla.',
                              style: TextStyle(fontSize: 15),
                            ),
                          ],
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
