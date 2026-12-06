import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import '../../shared/widgets/boton_dictado_input.dart';
import 'guia_viaje_metro.dart';
import 'metro_lineas.dart';

/// Pantalla "Cómo llegar en Metro": calcula la ruta paso a paso en Lectura
/// Fácil entre dos estaciones de Santiago y la lee en voz alta.
class PantallaGuiaViajeMetro extends StatefulWidget {
  const PantallaGuiaViajeMetro({super.key, this.origenInicial});

  final String? origenInicial;

  @override
  State<PantallaGuiaViajeMetro> createState() => _EstadoPantallaGuiaViajeMetro();
}

class _EstadoPantallaGuiaViajeMetro extends State<PantallaGuiaViajeMetro> {
  late final List<String> _estaciones = todasLasEstacionesMetro();
  late String? _origen = widget.origenInicial;
  String? _destino;

  RutaViajeMetro? get _ruta =>
      (_origen != null && _destino != null)
          ? calcularRutaMetro(_origen!, _destino!)
          : null;

  Future<void> _elegirEstacion({required bool esOrigen}) async {
    HapticFeedback.selectionClick();
    final elegida = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HojaBuscarEstacion(
        titulo: esOrigen ? '¿Desde qué estación sales?' : '¿A qué estación vas?',
        estaciones: _estaciones,
        actual: esOrigen ? _origen : _destino,
      ),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      if (esOrigen) {
        _origen = elegida;
      } else {
        _destino = elegida;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ruta = _ruta;
    return Scaffold(
      appBar: AppBar(
        title: const NoSplitText('Cómo llegar en Metro'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            const NoSplitText(
              'Elige dónde subes y dónde quieres bajar.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            _BotonEstacion(
              key: const Key('guia_metro_origen'),
              etiqueta: 'Salgo desde',
              valor: _origen ?? 'Toca para elegir estación',
              icono: Icons.trip_origin_rounded,
              color: kGreen,
              onTap: () => _elegirEstacion(esOrigen: true),
            ),
            const SizedBox(height: 10),
            _BotonEstacion(
              key: const Key('guia_metro_destino'),
              etiqueta: 'Voy hasta',
              valor: _destino ?? 'Toca para elegir estación',
              icono: Icons.flag_rounded,
              color: kRed,
              onTap: () => _elegirEstacion(esOrigen: false),
            ),
            if (ruta != null) ...[
              const SizedBox(height: 18),
              BotonArmonioso(
                key: const Key('guia_metro_escuchar'),
                texto: 'Escuchar ruta completa',
                icono: Icons.volume_up_rounded,
                color: kBlue,
                variante: VarianteBoton.primario,
                alTocar: () => TtsService.instancia.hablar(ruta.resumenHablado),
              ),
              const SizedBox(height: 16),
              if (ruta.tramos.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: NoSplitText(
                      'Ya estás en ${ruta.destino}. No necesitas tomar el Metro.',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                )
              else ...[
                NoSplitText(
                  'Tu viaje (${ruta.totalEstaciones} estaciones · '
                  '${ruta.totalCombinaciones == 0 ? "sin combinaciones" : ruta.totalCombinaciones == 1 ? "1 combinación" : "${ruta.totalCombinaciones} combinaciones"})',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < ruta.tramos.length; i++)
                  _TarjetaTramo(numero: i + 1, tramo: ruta.tramos[i]),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _BotonEstacion extends StatelessWidget {
  const _BotonEstacion({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.icono,
    required this.color,
    required this.onTap,
  });

  final String etiqueta;
  final String valor;
  final IconData icono;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.16),
                child: Icon(icono, color: color, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoSplitText(
                      etiqueta,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    NoSplitText(
                      valor,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.search_rounded, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaTramo extends StatelessWidget {
  const _TarjetaTramo({required this.numero, required this.tramo});

  final int numero;
  final TramoViajeMetro tramo;

  @override
  Widget build(BuildContext context) {
    final linea = tramo.linea;
    final textoPaso = tramo.textoLecturaFacil;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: linea.color, width: 2.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: linea.color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Paso $numero · ${linea.insignia}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: contrasteSobre(linea.color),
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Escuchar paso $numero',
                  icon: const Icon(Icons.volume_up_rounded),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    TtsService.instancia.hablar('Paso $numero. $textoPaso');
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            NoSplitText(
              textoPaso,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HojaBuscarEstacion extends StatefulWidget {
  const _HojaBuscarEstacion({
    required this.titulo,
    required this.estaciones,
    this.actual,
  });

  final String titulo;
  final List<String> estaciones;
  final String? actual;

  @override
  State<_HojaBuscarEstacion> createState() => _EstadoHojaBuscarEstacion();
}

class _EstadoHojaBuscarEstacion extends State<_HojaBuscarEstacion> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static String _norm(String s) {
    const con = 'áàäâéèëêíìïîóòöôúùüûñ';
    const sin = 'aaaaeeeeiiiioooouuuun';
    var r = s.toLowerCase().trim();
    for (var i = 0; i < con.length; i++) {
      r = r.replaceAll(con[i], sin[i]);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final q = _norm(_ctrl.text);
    final filtradas = q.isEmpty
        ? widget.estaciones
        : widget.estaciones.where((e) => _norm(e).contains(q)).toList();

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: NoSplitText(
                      widget.titulo,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: TextField(
                controller: _ctrl,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Escribe el nombre de la estación',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BotonDictadoInput(
                        controller: _ctrl,
                        reemplazarTexto: true,
                        compacto: true,
                        onDictado: (_) => setState(() {}),
                      ),
                      if (_ctrl.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Borrar búsqueda',
                          icon: const Icon(Icons.close_rounded),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          padding: const EdgeInsets.all(6),
                          onPressed: () {
                            _ctrl.clear();
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: filtradas.length,
                itemBuilder: (_, i) {
                  final nombre = filtradas[i];
                  final seleccionada = nombre == widget.actual;
                  return ListTile(
                    leading: Icon(
                      seleccionada
                          ? Icons.check_circle_rounded
                          : Icons.directions_subway_rounded,
                      color: seleccionada ? kGreen : kBlue,
                    ),
                    title: Text(nombre),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      Navigator.of(context).pop(nombre);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
