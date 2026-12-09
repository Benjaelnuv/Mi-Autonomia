import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/voz/tts_service.dart';

import '../features/juegos/pantalla_camino_numeros.dart';
import '../features/juegos/pantalla_rompecabezas.dart';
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
import '../shared/base/base.dart';
import '../shared/widgets/boton_fisico_spring.dart';
import '../shared/widgets/coin_flip_widget.dart';
import '../features/mi_dia/adaptivo.dart';

part 'entretenimiento_actividades.dart';
part 'entretenimiento_tarjetas.dart';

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
  Widget build(BuildContext context) => BotonArmonioso(
    texto: 'Escuchar',
    icono: Icons.volume_up_rounded,
    color: AppTokens.azul,
    variante: VarianteBoton.tonal,
    expandir: false,
    compacto: true,
    alTocar: () => hablarTiempoLibre(texto),
  );
}

enum _SeccionTiempoLibre { enCasa, salir }

/// "Mi tiempo libre" (Fase F1): tres opciones grandes en vez de pestañas.
class PantallaEntretenimiento extends StatefulWidget {
  const PantallaEntretenimiento({super.key});

  @override
  State<PantallaEntretenimiento> createState() =>
      _EstadoPantallaEntretenimiento();
}

class _EstadoPantallaEntretenimiento extends State<PantallaEntretenimiento> {
  _SeccionTiempoLibre _seccion = _SeccionTiempoLibre.enCasa;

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
          BotonArmonioso(
            texto: 'Abrir mapa',
            icono: Icons.my_location_rounded,
            color: const Color(0xFF047857),
            variante: VarianteBoton.primario,
            alTocar: () {
              HapticFeedback.mediumImpact();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaMapaUbicacion(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          BotonArmonioso(
            key: const Key('entretenimiento_guia_metro_btn'),
            texto: 'Cómo llegar en Metro',
            icono: Icons.alt_route_rounded,
            color: const Color(0xFF047857),
            variante: VarianteBoton.tonal,
            compacto: true,
            alTocar: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaGuiaViajeMetro(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
