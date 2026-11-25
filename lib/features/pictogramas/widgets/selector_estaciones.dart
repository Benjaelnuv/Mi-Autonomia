import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/state.dart';
import '../../../core/theme.dart';
import '../../../shared/base/no_split_text.dart';
import '../../mi_dia/adaptivo.dart';
import '../metro_lineas.dart';
import '../opciones_pictograma.dart';

/// Minúsculas y sin tildes, para buscar "heroes" y encontrar "Héroes".
String normalizarBusqueda(String s) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñ';
  const sin = 'aaaaeeeeiiiioooouuuun';
  var r = s.toLowerCase();
  for (var i = 0; i < con.length; i++) {
    r = r.replaceAll(con[i], sin[i]);
  }
  return r.trim();
}

List<OpcionPictograma> filtrarOpciones(
  List<OpcionPictograma> todas,
  String busqueda,
) {
  final filtro = normalizarBusqueda(busqueda);
  if (filtro.isEmpty) return todas;
  return [
    for (final o in todas)
      if (normalizarBusqueda(o.titulo).contains(filtro)) o,
  ];
}

Widget _tituloSeccion(String texto) => Semantics(
  header: true,
  child: NoSplitText(
    texto,
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
  ),
);

// ===================================================================
// Buscador accesible con botón de micrófono
// ===================================================================

/// Campo de búsqueda con botón de limpiar (✕) y un micrófono grande.
/// [onVoz] es el gancho para la búsqueda por voz: la pantalla lo conecta
/// con `SttService`.
class BuscadorOpciones extends StatelessWidget {
  const BuscadorOpciones({
    super.key,
    required this.controller,
    required this.onCambio,
    required this.onVoz,
    required this.escuchando,
    this.etiqueta = 'Buscar estación',
  });

  final TextEditingController controller;
  final ValueChanged<String> onCambio;
  final VoidCallback onVoz;
  final bool escuchando;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onCambio,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              labelText: etiqueta,
              prefixIcon: const Icon(Icons.search_rounded, size: 28),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar búsqueda',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        controller.clear();
                        onCambio('');
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        IconButton.filled(
          tooltip: escuchando ? 'Dejar de escuchar' : 'Buscar con la voz',
          onPressed: onVoz,
          style: IconButton.styleFrom(
            minimumSize: const Size(56, 56),
            backgroundColor: escuchando
                ? const Color(0xFFB91C1C)
                : const Color(0xFF1E40AF),
            foregroundColor: Colors.white,
          ),
          icon: Icon(
            escuchando ? Icons.stop_rounded : Icons.mic_rounded,
            size: 30,
          ),
        ),
      ],
    );
  }
}

// ===================================================================
// Tarjeta de opción (frecuentes y grilla)
// ===================================================================

/// Tarjeta blanca con borde del color de la línea. Seleccionada: fondo
/// tintado, borde grueso y check (no depende solo del color).
class TarjetaOpcionLinea extends StatelessWidget {
  const TarjetaOpcionLinea({
    super.key,
    required this.nombre,
    required this.color,
    required this.elegida,
    required this.onTap,
    this.quitable = false,
  });

  final String nombre;
  final Color color;
  final bool elegida;
  final bool quitable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final superficie = surfaceColor(context);
    final tinte = Color.alphaBlend(color.withValues(alpha: 0.16), superficie);
    return Semantics(
      button: true,
      selected: elegida,
      label: quitable
          ? 'Quitar $nombre'
          : '$nombre${elegida ? ', seleccionada' : ''}',
      excludeSemantics: true,
      child: Material(
        color: elegida ? tinte : superficie,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color, width: elegida ? 3 : 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  if (elegida && !quitable) ...[
                    _CirculoCheck(color: color),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: NoSplitText(
                      nombre,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (quitable)
                    const Icon(
                      Icons.remove_circle_rounded,
                      size: 28,
                      color: Color(0xFFB91C1C),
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

class _CirculoCheck extends StatelessWidget {
  const _CirculoCheck({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Icon(Icons.check_rounded, size: 20, color: contrasteSobre(color)),
  );
}

/// Insignia compacta de combinación ("L5") con el color oficial de su línea.
class _InsigniaLinea extends StatelessWidget {
  const _InsigniaLinea({required this.linea});

  final LineaMetro linea;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: linea.color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      linea.insignia,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w900,
        color: linea.colorTexto,
      ),
    ),
  );
}

// ===================================================================
// Termómetro Vertical de estaciones del Metro
// ===================================================================

/// Selector de estaciones de una línea del Metro:
/// buscador, "Mis frecuentes", salto por zona y termómetro vertical.
/// Solo se usa el toque simple (sin deslizadores).
class SelectorEstacionesMetro extends StatefulWidget {
  const SelectorEstacionesMetro({
    super.key,
    required this.linea,
    required this.opciones,
    required this.elegida,
    required this.frecuentes,
    required this.editando,
    required this.buscador,
    required this.busqueda,
    required this.escuchandoVoz,
    required this.onBusqueda,
    required this.onVoz,
    required this.onElegir,
    required this.onQuitar,
    required this.onAlternarFrecuente,
    this.avisos = const [],
  });

  final LineaMetro linea;

  /// Todas las estaciones de la línea (de fábrica + propias).
  final List<OpcionPictograma> opciones;

  /// Única fuente de verdad de la selección: la maneja la pantalla.
  final OpcionPictograma? elegida;
  final List<String> frecuentes;
  final bool editando;
  final TextEditingController buscador;
  final String busqueda;
  final bool escuchandoVoz;
  final ValueChanged<String> onBusqueda;
  final VoidCallback onVoz;
  final ValueChanged<OpcionPictograma> onElegir;
  final ValueChanged<OpcionPictograma> onQuitar;
  final ValueChanged<OpcionPictograma> onAlternarFrecuente;
  final List<Widget> avisos;

  @override
  State<SelectorEstacionesMetro> createState() =>
      _EstadoSelectorEstacionesMetro();
}

class _EstadoSelectorEstacionesMetro extends State<SelectorEstacionesMetro> {
  final ScrollController _scroll = ScrollController();
  final List<GlobalKey> _clavesZona = List.generate(3, (_) => GlobalKey());

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _irAZona(int zona) {
    final contexto = _clavesZona[zona].currentContext;
    if (contexto == null) return;
    HapticFeedback.selectionClick();
    Scrollable.ensureVisible(
      contexto,
      alignment: 0.04,
      duration: appState.accessibilityReduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 380),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final linea = widget.linea;
    final todas = widget.opciones;
    final visibles = filtrarOpciones(todas, widget.busqueda);
    final buscando = normalizarBusqueda(widget.busqueda).isNotEmpty;
    final inicios = iniciosDeZona(todas.length);
    final frecuentes = <OpcionPictograma>[
      for (final t in widget.frecuentes)
        for (final o in todas)
          if (o.titulo == t) o,
    ];

    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final aviso in widget.avisos) ...[
            aviso,
            const SizedBox(height: 12),
          ],
          BuscadorOpciones(
            controller: widget.buscador,
            onCambio: widget.onBusqueda,
            onVoz: widget.onVoz,
            escuchando: widget.escuchandoVoz,
          ),
          const SizedBox(height: 16),
          if (!buscando) ...[
            _tituloSeccion('Mis frecuentes'),
            const SizedBox(height: 8),
            _SeccionFrecuentes(
              linea: linea,
              frecuentes: frecuentes,
              elegida: widget.elegida,
              onElegir: widget.onElegir,
            ),
            const SizedBox(height: 18),
            if (todas.length >= 6) ...[
              _tituloSeccion('Ir rápido a una zona'),
              const SizedBox(height: 8),
              _BotonesZona(linea: linea, onZona: _irAZona),
              const SizedBox(height: 18),
            ],
          ],
          _tituloSeccion(buscando ? 'Resultados' : 'Todas las estaciones'),
          const SizedBox(height: 10),
          if (visibles.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: NoSplitText(
                'No encontré estaciones con ese nombre.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            )
          else
            for (var i = 0; i < visibles.length; i++)
              KeyedSubtree(
                key: !buscando && inicios.contains(i)
                    ? _clavesZona[inicios.indexOf(i)]
                    : ValueKey<String>(visibles[i].id),
                child: _FilaEstacion(
                  linea: linea,
                  opcion: visibles[i],
                  combinaciones: combinacionesDe(linea.id, visibles[i].titulo),
                  elegida: visibles[i].id == widget.elegida?.id,
                  esFrecuente: widget.frecuentes.contains(visibles[i].titulo),
                  editando: widget.editando,
                  primera: i == 0,
                  ultima: i == visibles.length - 1,
                  onTap: () => widget.onElegir(visibles[i]),
                  onQuitar: () => widget.onQuitar(visibles[i]),
                  onFrecuente: () => widget.onAlternarFrecuente(visibles[i]),
                ),
              ),
        ],
      ),
    );
  }
}

class _SeccionFrecuentes extends StatelessWidget {
  const _SeccionFrecuentes({
    required this.linea,
    required this.frecuentes,
    required this.elegida,
    required this.onElegir,
  });

  final LineaMetro linea;
  final List<OpcionPictograma> frecuentes;
  final OpcionPictograma? elegida;
  final ValueChanged<OpcionPictograma> onElegir;

  @override
  Widget build(BuildContext context) {
    if (frecuentes.isEmpty) {
      return const NoSplitText(
        'Toca la estrella de una estación para guardarla aquí.',
        style: TextStyle(fontSize: 16),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = (textoGrande(context) || c.maxWidth < 260) ? 1 : 2;
        const espacio = 12.0;
        final ancho = (c.maxWidth - espacio * (columnas - 1)) / columnas;
        return Wrap(
          spacing: espacio,
          runSpacing: espacio,
          children: [
            for (final o in frecuentes)
              SizedBox(
                width: ancho,
                child: TarjetaOpcionLinea(
                  nombre: o.titulo,
                  color: linea.color,
                  elegida: o.id == elegida?.id,
                  onTap: () => onElegir(o),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BotonesZona extends StatelessWidget {
  const _BotonesZona({required this.linea, required this.onZona});

  final LineaMetro linea;
  final ValueChanged<int> onZona;

  Widget _boton(BuildContext context, int i) => Semantics(
    button: true,
    label: 'Ir a la zona ${kEtiquetasZona[i]} de ${linea.nombre}',
    excludeSemantics: true,
    child: Material(
      color: linea.color,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onZona(i),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: NoSplitText(
                kEtiquetasZona[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: linea.colorTexto,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final enFila = !textoGrande(context) && c.maxWidth >= 300;
        if (enFila) {
          return Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _boton(context, i)),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _boton(context, i),
            ],
          ],
        );
      },
    );
  }
}

/// Una estación del termómetro: nodo en la línea vertical + tarjeta.
class _FilaEstacion extends StatelessWidget {
  const _FilaEstacion({
    required this.linea,
    required this.opcion,
    required this.combinaciones,
    required this.elegida,
    required this.esFrecuente,
    required this.editando,
    required this.primera,
    required this.ultima,
    required this.onTap,
    required this.onQuitar,
    required this.onFrecuente,
  });

  final LineaMetro linea;
  final OpcionPictograma opcion;
  final List<LineaMetro> combinaciones;
  final bool elegida;
  final bool esFrecuente;
  final bool editando;
  final bool primera;
  final bool ultima;
  final VoidCallback onTap;
  final VoidCallback onQuitar;
  final VoidCallback onFrecuente;

  @override
  Widget build(BuildContext context) {
    final quitable = editando && opcion.esPersonalizada;
    final superficie = surfaceColor(context);
    final tinte = Color.alphaBlend(
      linea.color.withValues(alpha: 0.16),
      superficie,
    );
    final combos = combinaciones.isEmpty
        ? ''
        : ', combinación con ${combinaciones.map((l) => l.nombre).join(' y ')}';
    final etiqueta = quitable
        ? 'Quitar estación ${opcion.titulo}'
        : 'Estación ${opcion.titulo}$combos${elegida ? ', seleccionada' : ''}';

    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 44, bottom: 12),
          child: Material(
            color: elegida ? tinte : superficie,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: linea.color, width: elegida ? 3 : 2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: elegida,
                    label: etiqueta,
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: quitable ? onQuitar : onTap,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                          child: Row(
                            children: [
                              if (elegida) ...[
                                _CirculoCheck(color: linea.color),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    NoSplitText(
                                      opcion.titulo,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (combinaciones.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          for (final l in combinaciones)
                                            _InsigniaLinea(linea: l),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (quitable)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: Icon(
                      Icons.remove_circle_rounded,
                      size: 28,
                      color: Color(0xFFB91C1C),
                    ),
                  )
                else
                  IconButton(
                    tooltip: esFrecuente
                        ? 'Quitar ${opcion.titulo} de mis frecuentes'
                        : 'Guardar ${opcion.titulo} en mis frecuentes',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: onFrecuente,
                    icon: Icon(
                      esFrecuente
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 28,
                      color: esFrecuente
                          ? const Color(0xFFB45309)
                          : contentColor(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 36,
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _PintorTramo(
                color: linea.color,
                fondoNodo: superficie,
                colorCheck: linea.colorTexto,
                primera: primera,
                ultima: ultima,
                elegida: elegida,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dibuja el tramo de la línea vertical y el nodo circular de la estación.
class _PintorTramo extends CustomPainter {
  const _PintorTramo({
    required this.color,
    required this.fondoNodo,
    required this.colorCheck,
    required this.primera,
    required this.ultima,
    required this.elegida,
  });

  final Color color;
  final Color fondoNodo;
  final Color colorCheck;
  final bool primera;
  final bool ultima;
  final bool elegida;

  @override
  void paint(Canvas canvas, Size size) {
    const cx = 18.0;
    final cy = (size.height - 12) / 2;
    canvas.drawLine(
      Offset(cx, primera ? cy : 0),
      Offset(cx, ultima ? cy : size.height),
      Paint()
        ..color = color
        ..strokeWidth = 6,
    );
    if (elegida) {
      canvas.drawCircle(Offset(cx, cy), 13, Paint()..color = color);
      final check = Path()
        ..moveTo(cx - 5.5, cy)
        ..lineTo(cx - 1.5, cy + 4.5)
        ..lineTo(cx + 6, cy - 4.5);
      canvas.drawPath(
        check,
        Paint()
          ..color = colorCheck
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    } else {
      canvas.drawCircle(Offset(cx, cy), 10, Paint()..color = fondoNodo);
      canvas.drawCircle(
        Offset(cx, cy),
        10,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorTramo viejo) =>
      viejo.color != color ||
      viejo.fondoNodo != fondoNodo ||
      viejo.colorCheck != colorCheck ||
      viejo.primera != primera ||
      viejo.ultima != ultima ||
      viejo.elegida != elegida;
}

// ===================================================================
// Grilla paginada 2×3 para las categorías que no son Metro
// ===================================================================

/// Grilla de 2 columnas × 3 filas por página, solo con toques simples.
class SelectorOpcionesGrilla extends StatefulWidget {
  const SelectorOpcionesGrilla({
    super.key,
    required this.color,
    required this.opciones,
    required this.elegida,
    required this.editando,
    required this.mostrarBuscador,
    required this.buscador,
    required this.busqueda,
    required this.escuchandoVoz,
    required this.onBusqueda,
    required this.onVoz,
    required this.onElegir,
    required this.onQuitar,
    this.avisos = const [],
  });

  final Color color;
  final List<OpcionPictograma> opciones;
  final OpcionPictograma? elegida;
  final bool editando;
  final bool mostrarBuscador;
  final TextEditingController buscador;
  final String busqueda;
  final bool escuchandoVoz;
  final ValueChanged<String> onBusqueda;
  final VoidCallback onVoz;
  final ValueChanged<OpcionPictograma> onElegir;
  final ValueChanged<OpcionPictograma> onQuitar;
  final List<Widget> avisos;

  @override
  State<SelectorOpcionesGrilla> createState() => _EstadoSelectorOpcionesGrilla();
}

class _EstadoSelectorOpcionesGrilla extends State<SelectorOpcionesGrilla> {
  static const int _porPagina = 6;
  int _pagina = 0;

  @override
  Widget build(BuildContext context) {
    final visibles = filtrarOpciones(widget.opciones, widget.busqueda);
    final paginas = (visibles.length / _porPagina).ceil().clamp(1, 1000);
    final pagina = _pagina.clamp(0, paginas - 1);
    final desde = pagina * _porPagina;
    final trozo = visibles.skip(desde).take(_porPagina).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final aviso in widget.avisos) ...[
            aviso,
            const SizedBox(height: 12),
          ],
          if (widget.mostrarBuscador) ...[
            BuscadorOpciones(
              controller: widget.buscador,
              onCambio: (t) {
                setState(() => _pagina = 0);
                widget.onBusqueda(t);
              },
              onVoz: widget.onVoz,
              escuchando: widget.escuchandoVoz,
              etiqueta: 'Buscar',
            ),
            const SizedBox(height: 14),
          ],
          if (trozo.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: NoSplitText(
                'No encontré opciones con ese nombre.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                final columnas =
                    (textoGrande(context) || c.maxWidth < 260) ? 1 : 2;
                const espacio = 12.0;
                final ancho =
                    (c.maxWidth - espacio * (columnas - 1)) / columnas;
                return Wrap(
                  spacing: espacio,
                  runSpacing: espacio,
                  children: [
                    for (final o in trozo)
                      SizedBox(
                        width: ancho,
                        child: TarjetaOpcionLinea(
                          nombre: o.titulo,
                          color: widget.color,
                          elegida: o.id == widget.elegida?.id,
                          quitable: widget.editando && o.esPersonalizada,
                          onTap: () => widget.editando && o.esPersonalizada
                              ? widget.onQuitar(o)
                              : widget.onElegir(o),
                        ),
                      ),
                  ],
                );
              },
            ),
          if (paginas > 1) ...[
            const SizedBox(height: 16),
            FilaAdaptable(
              children: [
                OutlinedButton.icon(
                  onPressed: pagina > 0
                      ? () => setState(() => _pagina = pagina - 1)
                      : null,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const NoSplitText('Anteriores'),
                ),
                OutlinedButton.icon(
                  onPressed: pagina < paginas - 1
                      ? () => setState(() => _pagina = pagina + 1)
                      : null,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const NoSplitText('Más opciones'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
