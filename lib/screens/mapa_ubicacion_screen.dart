import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../services/voz/tts_service.dart';
import '../shared/base/base.dart';

/// Punto de interés amigable con coordenadas reales en la Región Metropolitana.
class _PuntoMapa {
  const _PuntoMapa({
    required this.nombre,
    required this.detalle,
    required this.metro,
    required this.posicion,
    required this.color,
    required this.icono,
  });

  final String nombre;
  final String detalle;
  final String metro;
  final LatLng posicion;
  final Color color;
  final IconData icono;
}

const List<_PuntoMapa> _puntosSugeridos = [
  _PuntoMapa(
    nombre: 'Parque de las Esculturas',
    detalle: 'Senderos planos junto al Mapocho y baños públicos.',
    metro: 'Metro Pedro de Valdivia (L1)',
    posicion: LatLng(-33.4212, -70.6143),
    color: kGreen,
    icono: Icons.park_rounded,
  ),
  _PuntoMapa(
    nombre: 'Parque Inés de Suárez',
    detalle: 'Parque cerrado con guardias y bancas con sombra.',
    metro: 'Metro Inés de Suárez (L6)',
    posicion: LatLng(-33.4437, -70.6105),
    color: Color(0xFF10B981),
    icono: Icons.nature_people_rounded,
  ),
  _PuntoMapa(
    nombre: 'Biblioteca de Providencia',
    detalle: 'Espacio tranquilo para leer y descansar.',
    metro: 'Metro Manuel Montt (L1)',
    posicion: LatLng(-33.4316, -70.6177),
    color: kBlue,
    icono: Icons.local_library_rounded,
  ),
  _PuntoMapa(
    nombre: 'Centro Cultural GAM',
    detalle: 'Patios amplios y exposiciones gratuitas.',
    metro: 'Metro Universidad Católica (L1)',
    posicion: LatLng(-33.4381, -70.6398),
    color: Color(0xFF6D28D9),
    icono: Icons.museum_rounded,
  ),
  _PuntoMapa(
    nombre: 'Parque Metropolitano',
    detalle: 'Áreas verdes y miradores en el cerro San Cristóbal.',
    metro: 'Metro Baquedano (L1 / L5)',
    posicion: LatLng(-33.4254, -70.6333),
    color: Color(0xFF15803D),
    icono: Icons.terrain_rounded,
  ),
];

/// Mapa interactivo real (OpenStreetMap) que consulta el GPS del teléfono.
class PantallaMapaUbicacion extends StatefulWidget {
  const PantallaMapaUbicacion({super.key});

  @override
  State<PantallaMapaUbicacion> createState() => _EstadoPantallaMapaUbicacion();
}

class _EstadoPantallaMapaUbicacion extends State<PantallaMapaUbicacion> {
  static const LatLng _centroInicial = LatLng(-33.4372, -70.6506);

  final MapController _mapController = MapController();
  LatLng? _miUbicacion;
  double _zoom = 13.5;
  bool _cargando = true;
  String _estado = 'Buscando tu ubicación actual...';
  _PuntoMapa? _seleccionado;

  @override
  void initState() {
    super.initState();
    _obtenerUbicacion();
  }

  Future<void> _obtenerUbicacion() async {
    setState(() {
      _cargando = true;
      _estado = 'Buscando tu ubicación actual...';
    });
    try {
      final activo = await Geolocator.isLocationServiceEnabled();
      if (!activo) {
        if (!mounted) return;
        setState(() {
          _cargando = false;
          _estado = 'Activa el GPS del teléfono para ver tu ubicación.';
        });
        return;
      }

      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _cargando = false;
          _estado = 'Sin permiso de ubicación. Mostrando mapa de Santiago.';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final punto = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _miUbicacion = punto;
        _cargando = false;
        _zoom = 15.0;
        _estado =
            'Tu ubicación: ${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
      });
      _mapController.move(punto, _zoom);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _estado = 'No pude leer el GPS ahora. Puedes mover el mapa con el dedo.';
      });
    }
  }

  String _textoDistancia(LatLng destino) {
    final origen = _miUbicacion;
    if (origen == null) return '';
    final metros = Geolocator.distanceBetween(
      origen.latitude,
      origen.longitude,
      destino.latitude,
      destino.longitude,
    );
    if (metros < 1000) return 'A ${metros.round()} metros de ti';
    return 'A ${(metros / 1000).toStringAsFixed(1)} km de ti';
  }

  Future<void> _abrirRuta(_PuntoMapa punto) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination='
      '${punto.posicion.latitude},${punto.posicion.longitude}&travelmode=transit',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      showNotice('No se pudo abrir la app de mapas.', color: kRed);
    }
  }

  void _cambiarZoom(double delta) {
    HapticFeedback.selectionClick();
    final nuevo = (_zoom + delta).clamp(5.0, 18.0);
    setState(() => _zoom = nuevo);
    _mapController.move(_mapController.camera.center, nuevo);
  }

  @override
  Widget build(BuildContext context) {
    final centro = _miUbicacion ?? _centroInicial;
    final seleccionado = _seleccionado;

    return Scaffold(
      appBar: AppBar(
        title: const NoSplitText('Mapa real'),
        backgroundColor: const Color(0xFF047857),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Actualizar mi ubicación',
            onPressed: _obtenerUbicacion,
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: surfaceColor(context),
              child: Row(
                children: [
                  Icon(
                    _miUbicacion != null
                        ? Icons.gps_fixed_rounded
                        : Icons.gps_not_fixed_rounded,
                    color: _miUbicacion != null ? kGreen : kBlue,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NoSplitText(
                      _estado,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_cargando)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: centro,
                      initialZoom: _zoom,
                      onTap: (_, _) => setState(() => _seleccionado = null),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'cl.apm.itsmylife',
                      ),
                      MarkerLayer(
                        markers: [
                          if (_miUbicacion != null)
                            Marker(
                              point: _miUbicacion!,
                              width: 56,
                              height: 56,
                              child: Semantics(
                                label: 'Tu ubicación actual',
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: kBlue.withValues(alpha: 0.22),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: kBlue,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          for (final p in _puntosSugeridos)
                            Marker(
                              point: p.posicion,
                              width: 48,
                              height: 48,
                              child: Semantics(
                                button: true,
                                label: p.nombre,
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _seleccionado = p);
                                    _mapController.move(p.posicion, 15.0);
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: p.color,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2.5,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      p.icono,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  // Controles grandes de zoom y centrado
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Column(
                      children: [
                        FloatingActionButton.small(
                          heroTag: 'mapa_zoom_in',
                          tooltip: 'Acercar mapa',
                          onPressed: () => _cambiarZoom(1.2),
                          child: const Icon(Icons.add_rounded),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: 'mapa_zoom_out',
                          tooltip: 'Alejar mapa',
                          onPressed: () => _cambiarZoom(-1.2),
                          child: const Icon(Icons.remove_rounded),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: 'mapa_centrar',
                          tooltip: 'Centrar en mi ubicación',
                          backgroundColor: const Color(0xFF047857),
                          onPressed: _obtenerUbicacion,
                          child: const Icon(Icons.my_location_rounded),
                        ),
                      ],
                    ),
                  ),
                  if (seleccionado != null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Card(
                        elevation: 6,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              NoSplitText(
                                seleccionado.nombre,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              NoSplitText(
                                '${seleccionado.metro}'
                                '${_textoDistancia(seleccionado.posicion).isNotEmpty ? ' · ${_textoDistancia(seleccionado.posicion)}' : ''}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: kBlue,
                                ),
                              ),
                              const SizedBox(height: 4),
                              NoSplitText(
                                seleccionado.detalle,
                                style: const TextStyle(fontSize: 16),
                              ),
                              const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    BotonArmonioso(
                                      texto: 'Cómo llegar',
                                      icono: Icons.directions_rounded,
                                      color: AppTokens.azul,
                                      variante: VarianteBoton.primario,
                                      expandir: false,
                                      compacto: true,
                                      alTocar: () => _abrirRuta(seleccionado),
                                    ),
                                    BotonArmonioso(
                                      texto: 'Escuchar',
                                      icono: Icons.volume_up_rounded,
                                      color: AppTokens.azul,
                                      variante: VarianteBoton.tonal,
                                      expandir: false,
                                      compacto: true,
                                      alTocar: () => TtsService.instancia.hablar(
                                        '${seleccionado.nombre}. ${seleccionado.metro}. ${_textoDistancia(seleccionado.posicion)}. ${seleccionado.detalle}',
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
