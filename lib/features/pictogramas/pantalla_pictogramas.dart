import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/storage_service.dart';
import '../logros/servicio_logros.dart';
import '../mi_dia/adaptivo.dart';
import '../../shared/base/no_split_text.dart';
import '../../shared/widgets/boton_fisico_spring.dart';
import 'catalogo_pictogramas.dart';
import 'datos_opciones.dart';
import 'estaciones_frecuentes.dart';
import 'metro_lineas.dart';
import 'opciones_pictograma.dart';
import 'pantalla_guia_viaje.dart';
import 'widgets/pictograma_card.dart';
import 'widgets/selector_estaciones.dart';
import '../../services/voz/stt_service.dart';
import '../../services/voz/tts_service.dart';

/// Comunicador con pictogramas: al tocar una ficha el teléfono vibra, lee la
/// frase en voz alta y la muestra grande abajo, para poder enseñársela a
/// otra persona si la persona se pierde o necesita ayuda en la calle.
class PantallaPictogramas extends StatefulWidget {
  const PantallaPictogramas({
    super.key,
    this.categoriaInicial,
    this.pictogramaInicialId,
    this.hablador,
    this.obtenerAlmacen,
  });

  /// Filtro con el que abre (por ejemplo Transporte desde "Mi tiempo libre").
  final CategoriaPictograma? categoriaInicial;

  /// Pictograma con el que abre. Si tiene opciones (por ejemplo una línea
  /// del Metro), abre su panel SIN hablar; si no, lo lee como antes.
  final String? pictogramaInicialId;

  /// Voz inyectable para pruebas. Por defecto, FlutterTts (es-CL, 0,42).
  final Hablador? hablador;

  /// Almacenamiento inyectable para pruebas.
  final Future<StorageService> Function()? obtenerAlmacen;

  @override
  State<PantallaPictogramas> createState() => _EstadoPantallaPictogramas();
}

class _EstadoPantallaPictogramas extends State<PantallaPictogramas> {

  /// `null` = se muestran todas las categorías.
  late CategoriaPictograma? _categoria = widget.categoriaInicial;
  Pictograma? _actual;

  /// Panel de opciones abierto (segundo nivel) y opción elegida.
  GrupoOpciones? _grupo;
  OpcionPictograma? _opcion;
  LineaMetro? _combinacion;
  bool _editando = false;
  String _busqueda = '';
  final TextEditingController _buscador = TextEditingController();

  AlmacenOpcionesPersonalizadas _almacen = AlmacenOpcionesPersonalizadas(null);
  AlmacenEstacionesFrecuentes _frecuentes = AlmacenEstacionesFrecuentes(null);
  SttService? _stt;
  bool _escuchandoVoz = false;
  OpcionPictograma? _quitada;
  Timer? _timerDeshacer;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  Future<void> _iniciar() async {
    try {
      final almacen =
          await (widget.obtenerAlmacen ?? StorageService.create)();
      if (!mounted) return;
      setState(() {
        _almacen = AlmacenOpcionesPersonalizadas(almacen);
        _frecuentes = AlmacenEstacionesFrecuentes(almacen);
      });
    } catch (_) {
      // Sin almacenamiento, las opciones de fábrica siguen funcionando.
    }
    final id = widget.pictogramaInicialId;
    if (id == null || !mounted) return;
    for (final p in catalogoPictogramas) {
      if (p.id == id) {
        await _tocar(p);
        return;
      }
    }
  }

  Future<void> _decir(String frase) async {
    try {
      final externo = widget.hablador;
      if (externo != null) {
        await externo(frase);
        return;
      }
      await TtsService.instancia.hablar(frase);
    } catch (_) {
      // Igual queda la frase escrita en pantalla.
    }
  }

  /// Un padre abre su panel sin hablar; el resto habla como siempre.
  Future<void> _tocar(Pictograma p) async {
    final grupo = grupoDePictograma(p.id);
    if (grupo == null) return _hablar(p);
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() {
      _grupo = grupo;
      _opcion = null;
      _combinacion = null;
      _actual = null;
      _editando = false;
      _busqueda = '';
      _escuchandoVoz = false;
      _buscador.clear();
    });
  }

  Future<void> _hablar(Pictograma p) async {
    // Alerta de seguridad digital: vibración fuerte (Parte 2.6).
    if (p.id == 'seguridad_digital') {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    if (!mounted) return;
    setState(() => _actual = p);
    ServicioLogros.instancia?.registrarEvento('pictograma');
    if (p.id == 'llamar_familia') {
      ServicioLogros.instancia?.registrarEvento('llamar_familia');
    }
    await _decir(p.frase);
  }

  String _fraseDe(GrupoOpciones grupo, OpcionPictograma opcion) {
    final base = grupo.fraseCon(opcion);
    final comb = _combinacion;
    if (comb == null) return base;
    final sinPunto = base.endsWith('.') ? base.substring(0, base.length - 1) : base;
    return '$sinPunto, para combinar con ${comb.nombre}.';
  }

  Future<void> _elegirOpcion(OpcionPictograma opcion) async {
    final grupo = _grupo;
    if (grupo == null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _opcion = opcion;
      _combinacion = null;
    });
    final logros = ServicioLogros.instancia;
    logros?.registrarEvento('pictograma');
    if (grupo.id.startsWith('metro_') || grupo.id == 'a_donde_voy') {
      logros?.registrarEvento('frase_transporte');
    }
    await _decir(_fraseDe(grupo, opcion));
  }

  Future<void> _elegirCombinacion(LineaMetro? lineaDestino) async {
    final grupo = _grupo;
    final opcion = _opcion;
    if (grupo == null || opcion == null) return;
    HapticFeedback.selectionClick();
    setState(() => _combinacion = lineaDestino);
    await _decir(_fraseDe(grupo, opcion));
  }

  void _repetir() {
    final grupo = _grupo;
    final opcion = _opcion;
    if (grupo != null && opcion != null) _decir(_fraseDe(grupo, opcion));
  }

  /// Quita el último paso: primero la combinación, luego la opción, después el panel.
  void _borrar() {
    HapticFeedback.selectionClick();
    setState(() {
      if (_combinacion != null) {
        _combinacion = null;
      } else if (_opcion != null) {
        _opcion = null;
      } else {
        _grupo = null;
        _editando = false;
      }
    });
  }

  List<OpcionPictograma> _opcionesDe(GrupoOpciones g) => [
    ...g.opciones,
    ..._almacen.de(g.id),
  ];

  Future<void> _agregarOpcion() async {
    final grupo = _grupo;
    if (grupo == null) return;
    final texto = await showSheet<String>(
      context,
      _HojaAgregarOpcion(existentes: _opcionesDe(grupo)),
    );
    if (texto == null || !mounted) return;
    await _almacen.agregar(grupo.id, texto);
    if (mounted) setState(() {});
  }

  Future<void> _quitarOpcion(OpcionPictograma opcion) async {
    final grupo = _grupo;
    if (grupo == null || !opcion.esPersonalizada) return;
    await _almacen.quitar(grupo.id, opcion.titulo);
    if (!mounted) return;
    _timerDeshacer?.cancel();
    setState(() {
      _quitada = opcion;
      if (_opcion?.id == opcion.id) _opcion = null;
    });
    _timerDeshacer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _quitada = null);
    });
  }

  Future<void> _deshacerQuitar() async {
    final grupo = _grupo;
    final opcion = _quitada;
    _timerDeshacer?.cancel();
    if (grupo != null && opcion != null) {
      await _almacen.agregar(grupo.id, opcion.titulo);
    }
    if (mounted) setState(() => _quitada = null);
  }

  Future<void> _pararVoz() async {
    try {
      await TtsService.instancia.detener();
    } catch (_) {
      // Sin voz no hay nada que detener.
    }
  }

  @override
  void dispose() {
    _timerDeshacer?.cancel();
    _buscador.dispose();
    _stt?.detener();
    _pararVoz();
    super.dispose();
  }

  void _volverAGrilla() {
    HapticFeedback.selectionClick();
    _stt?.detener();
    setState(() {
      _grupo = null;
      _opcion = null;
      _combinacion = null;
      _editando = false;
      _quitada = null;
      _busqueda = '';
      _escuchandoVoz = false;
      _buscador.clear();
    });
  }

  void _abrirGuiaMetro() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PantallaGuiaViajeMetro()),
    );
  }

  AppBar _appBar(GrupoOpciones? grupo) {
    if (grupo == null) {
      return AppBar(
        title: const Text('Mis pictogramas'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('pictogramas_guia_metro_btn'),
            tooltip: 'Cómo llegar en Metro',
            onPressed: _abrirGuiaMetro,
            icon: const Icon(Icons.alt_route_rounded, size: 28),
          ),
        ],
      );
    }
    final linea = lineaMetroDeGrupo(grupo.id);
    final fondo = linea?.color ?? colorDeGrupo(grupo);
    final texto = contrasteSobre(fondo);
    return AppBar(
      backgroundColor: fondo,
      foregroundColor: texto,
      title: NoSplitText(grupo.titulo),
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: texto,
      ),
      leading: IconButton(
        tooltip: 'Volver a mis pictogramas',
        onPressed: _volverAGrilla,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: [
        if (linea != null)
          IconButton(
            tooltip: 'Cómo llegar en Metro',
            onPressed: _abrirGuiaMetro,
            icon: const Icon(Icons.alt_route_rounded),
          ),
        // Modo edición separado del modo uso: evita toques accidentales.
        IconButton(
          tooltip: 'Editar mis opciones',
          onPressed: _abrirEdicion,
          icon: const Icon(Icons.settings_rounded),
        ),
      ],
    );
  }

  Future<void> _abrirEdicion() async {
    final grupo = _grupo;
    if (grupo == null) return;
    HapticFeedback.selectionClick();
    final accion = await showSheet<_AccionEdicion>(
      context,
      _HojaModoEdicion(
        hayPropias: _opcionesDe(grupo).any((o) => o.esPersonalizada),
      ),
    );
    if (!mounted || accion == null) return;
    switch (accion) {
      case _AccionEdicion.agregar:
        await _agregarOpcion();
      case _AccionEdicion.quitar:
        setState(() => _editando = true);
    }
  }

  /// Gancho de búsqueda por voz: usa el reconocimiento de voz de la app.
  Future<void> _buscarPorVoz() async {
    HapticFeedback.selectionClick();
    if (_escuchandoVoz) {
      await _stt?.detener();
      if (mounted) setState(() => _escuchandoVoz = false);
      return;
    }
    final stt = _stt ??= SttService();
    setState(() => _escuchandoVoz = true);
    await stt.escuchar(
      alTexto: (t) {
        if (mounted) _ponerBusqueda(t);
      },
      alTerminar: (t) {
        if (!mounted) return;
        setState(() => _escuchandoVoz = false);
        if (t.trim().isEmpty) {
          showNotice(
            'No te escuché. Prueba otra vez o escribe el nombre.',
            color: kBlue,
          );
        }
      },
    );
  }

  void _ponerBusqueda(String texto) {
    final limpio = texto.trim().replaceAll(RegExp(r'[.,;:!?¿¡]+$'), '');
    _buscador.value = TextEditingValue(
      text: limpio,
      selection: TextSelection.collapsed(offset: limpio.length),
    );
    setState(() => _busqueda = limpio);
  }

  Future<void> _alternarFrecuente(OpcionPictograma opcion) async {
    final grupo = _grupo;
    if (grupo == null) return;
    final ok = await _frecuentes.alternar(grupo.id, opcion.titulo);
    if (!mounted) return;
    HapticFeedback.selectionClick();
    if (!ok) {
      showNotice(
        'Ya tienes $kMaxFrecuentes frecuentes. Quita una con la estrella '
        'para guardar otra.',
        color: kBlue,
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final grupo = _grupo;
    final actual = _actual;

    return PopScope(
      canPop: grupo == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _volverAGrilla();
      },
      child: Scaffold(
        appBar: _appBar(grupo),
        body: grupo != null
            ? _panelOpciones(context, grupo)
            : Column(
                children: [
                  _FiltroCategorias(
                    seleccionada: _categoria,
                    onCambio: (c) {
                      HapticFeedback.selectionClick();
                      setState(() => _categoria = c);
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      children: [
                        Icon(Icons.touch_app, size: 28),
                        SizedBox(width: 8),
                        Expanded(
                          child: NoSplitText(
                            'Toca un dibujo para escucharlo.',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: _rejilla(context, actual)),
                  if (actual != null)
                    _PanelFrase(
                      pictograma: actual,
                      onRepetir: () => _hablar(actual),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _rejilla(BuildContext context, Pictograma? actual) {
    final lista = pictogramasDe(_categoria);
    return LayoutBuilder(
      builder: (context, restricciones) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: textoGrande(context)
              ? 1
              : columnasRejilla(
                  context,
                  anchoMinimoCelda: 150,
                  anchoDisponible: restricciones.maxWidth,
                ).clamp(2, 4),
          mainAxisExtent: 180 * MediaQuery.textScalerOf(context).scale(1)
              .clamp(1.0, 1.9),
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
        ),
        itemCount: lista.length,
        itemBuilder: (context, i) {
          final p = lista[i];
          return BotonFisicoSpring(
            // La vibración la da _hablar(); el resorte solo rebota.
            haptico: false,
            child: PictogramaCard(
              pictograma: p,
              seleccionado: p.id == actual?.id,
              onTap: () => _tocar(p),
            ),
          );
        },
      ),
    );
  }

  /// Cabecera fija de comunicación: frase en Lectura Fácil y acciones
  /// asimétricas (Hablar grande, Borrar más chico y separado).
  Widget _cabecera(BuildContext context, GrupoOpciones grupo, bool esMetro) {
    final opcion = _opcion;
    final combos = (esMetro && opcion != null)
        ? combinacionesDe(grupo.id, opcion.titulo)
        : const <LineaMetro>[];
    final frase = opcion == null
        ? (esMetro
              ? 'Toca una estación para elegirla.'
              : 'Toca una opción para elegirla.')
        : _fraseDe(grupo, opcion);

    final hablar = FilledButton.icon(
      onPressed: opcion == null ? null : _repetir,
      icon: const Icon(Icons.volume_up_rounded, size: 28),
      label: const NoSplitText(
        'Hablar',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF1E40AF),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 56),
      ),
    );
    final borrar = OutlinedButton.icon(
      onPressed: _borrar,
      icon: const Icon(Icons.backspace_outlined, size: 24),
      label: const NoSplitText(
        'Borrar',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        foregroundColor: contentColor(context),
        side: BorderSide(color: contentColor(context), width: 2),
      ),
    );

    return Material(
      color: surfaceColor(context),
      elevation: 2,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.5,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                container: true,
                child: NoSplitText(
                  frase,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                    color: contentColor(context),
                  ),
                ),
              ),
              if (combos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text(
                        'Bajar aquí',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      selected: _combinacion == null,
                      onSelected: (_) => _elegirCombinacion(null),
                    ),
                    for (final c in combos)
                      ChoiceChip(
                        avatar: CircleAvatar(
                          backgroundColor: c.color,
                          radius: 11,
                          child: Text(
                            c.insignia,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: c.colorTexto,
                            ),
                          ),
                        ),
                        label: Text(
                          'Combinar con ${c.nombre}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        selected: _combinacion?.id == c.id,
                        onSelected: (_) => _elegirCombinacion(c),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  if (textoGrande(context) || c.maxWidth < 330) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [hablar, const SizedBox(height: 14), borrar],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 7, child: hablar),
                      const SizedBox(width: 14),
                      Expanded(flex: 3, child: borrar),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panelOpciones(BuildContext context, GrupoOpciones grupo) {
    final todas = _opcionesDe(grupo);
    final linea = lineaMetroDeGrupo(grupo.id);
    final avisos = <Widget>[
      if (_editando)
        _AvisoEdicion(onListo: () => setState(() => _editando = false)),
      if (_quitada != null)
        _AvisoDeshacer(
          texto: 'Quitaste "${_quitada!.titulo}".',
          onDeshacer: _deshacerQuitar,
        ),
    ];

    return Column(
      children: [
        _cabecera(context, grupo, linea != null),
        Expanded(
          child: linea != null
              ? SelectorEstacionesMetro(
                  key: ValueKey<String>(grupo.id),
                  linea: linea,
                  opciones: todas,
                  elegida: _opcion,
                  frecuentes: _frecuentes.de(grupo.id),
                  editando: _editando,
                  buscador: _buscador,
                  busqueda: _busqueda,
                  escuchandoVoz: _escuchandoVoz,
                  onBusqueda: (t) => setState(() => _busqueda = t),
                  onVoz: _buscarPorVoz,
                  onElegir: _elegirOpcion,
                  onQuitar: _quitarOpcion,
                  onAlternarFrecuente: _alternarFrecuente,
                  avisos: avisos,
                )
              : SelectorOpcionesGrilla(
                  key: ValueKey<String>(grupo.id),
                  color: colorDeGrupo(grupo),
                  opciones: todas,
                  elegida: _opcion,
                  editando: _editando,
                  mostrarBuscador: todas.length > 12,
                  buscador: _buscador,
                  busqueda: _busqueda,
                  escuchandoVoz: _escuchandoVoz,
                  onBusqueda: (t) => setState(() => _busqueda = t),
                  onVoz: _buscarPorVoz,
                  onElegir: _elegirOpcion,
                  onQuitar: _quitarOpcion,
                  avisos: avisos,
                ),
        ),
      ],
    );
  }
}

enum _AccionEdicion { agregar, quitar }

/// Hoja del modo edición (⚙️): pide confirmar antes de cambiar opciones,
/// para evitar toques accidentales cuando la persona va en la calle.
class _HojaModoEdicion extends StatelessWidget {
  const _HojaModoEdicion({required this.hayPropias});

  final bool hayPropias;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Cambiar mis opciones'),
        const SizedBox(height: 8),
        const NoSplitText(
          'Esto es solo para agregar o quitar opciones. '
          'No hace falta para hablar.',
          style: TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(_AccionEdicion.agregar),
          icon: const Icon(Icons.add_rounded, size: 28),
          label: const NoSplitText(
            'Agregar opción',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          style: FilledButton.styleFrom(
            minimumSize: Size(0, altoMinimoTactil(context, principal: true)),
          ),
        ),
        if (hayPropias) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(_AccionEdicion.quitar),
            icon: const Icon(Icons.remove_circle_outline_rounded, size: 28),
            label: const NoSplitText(
              'Quitar opciones',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: Size(0, altoMinimoTactil(context, principal: true)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const NoSplitText('Cancelar'),
        ),
      ],
    );
  }
}

/// Aviso fijo mientras el modo edición está activo.
class _AvisoEdicion extends StatelessWidget {
  const _AvisoEdicion({required this.onListo});

  final VoidCallback onListo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: contentColor(context), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilaAdaptable(
            children: [
              const NoSplitText(
                'Modo edición: toca una opción tuya para quitarla.',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              FilledButton.icon(
                onPressed: onListo,
                icon: const Icon(Icons.check_rounded),
                label: const NoSplitText('Listo'),
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, altoMinimoTactil(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvisoDeshacer extends StatelessWidget {
  const _AvisoDeshacer({required this.texto, required this.onDeshacer});

  final String texto;
  final VoidCallback onDeshacer;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: contentColor(context), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilaAdaptable(
            children: [
              NoSplitText(texto,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              OutlinedButton.icon(
                onPressed: onDeshacer,
                icon: const Icon(Icons.undo_rounded),
                label: const NoSplitText('Deshacer',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, altoMinimoTactil(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para agregar una opción propia (solo en este teléfono).
class _HojaAgregarOpcion extends StatefulWidget {
  const _HojaAgregarOpcion({required this.existentes});

  final List<OpcionPictograma> existentes;

  @override
  State<_HojaAgregarOpcion> createState() => _EstadoHojaAgregarOpcion();
}

class _EstadoHojaAgregarOpcion extends State<_HojaAgregarOpcion> {
  final TextEditingController _texto = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _guardar() {
    final error = validarOpcionNueva(_texto.text, widget.existentes);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_texto.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Agregar opción'),
        const SizedBox(height: 12),
        TextField(
          controller: _texto,
          autofocus: true,
          maxLength: kMaxLargoOpcion,
          style: const TextStyle(fontSize: 20),
          onSubmitted: (_) => _guardar(),
          decoration: InputDecoration(
            labelText: 'Escribe la opción',
            errorText: _error,
            errorStyle: const TextStyle(fontSize: 16),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _guardar,
          icon: const Icon(Icons.check_rounded, size: 28),
          label: const Text('Guardar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          style: FilledButton.styleFrom(
            minimumSize: Size(0, altoMinimoTactil(context, principal: true)),
          ),
        ),
      ],
    );
  }
}

/// Fila de botones grandes para filtrar: "Todos" y una por categoría.
class _FiltroCategorias extends StatelessWidget {
  const _FiltroCategorias({required this.seleccionada, required this.onCambio});

  final CategoriaPictograma? seleccionada;
  final ValueChanged<CategoriaPictograma?> onCambio;

  @override
  Widget build(BuildContext context) {
    // Alto según la escala de texto: la fila no se corta con letra grande.
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return SizedBox(
      height: 60 + 24 * escala,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        children: [
          _BotonFiltro(
            titulo: 'Todos',
            icono: Icons.apps,
            color: kInk,
            activo: seleccionada == null,
            onTap: () => onCambio(null),
          ),
          for (final c in CategoriaPictograma.values)
            _BotonFiltro(
              titulo: c.titulo,
              icono: c.icono,
              color: c.color,
              activo: seleccionada == c,
              onTap: () => onCambio(c),
            ),
        ],
      ),
    );
  }
}

class _BotonFiltro extends StatelessWidget {
  const _BotonFiltro({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.activo,
    required this.onTap,
  });

  final String titulo;
  final IconData icono;
  final Color color;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texto = activo
        ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
              ? Colors.white
              : kInk)
        : contentColor(context);

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Semantics(
        button: true,
        selected: activo,
        child: Material(
          color: activo ? color : surfaceColor(context),
          shape: StadiumBorder(side: BorderSide(color: color, width: 3)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Icon(icono, size: 28, color: activo ? texto : color),
                  const SizedBox(width: 8),
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: texto,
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

/// Panel inferior con la frase en letra grande, para mostrarla a otra
/// persona, y un botón para volver a escucharla.
class _PanelFrase extends StatelessWidget {
  const _PanelFrase({required this.pictograma, required this.onRepetir});

  final Pictograma pictograma;
  final VoidCallback onRepetir;

  @override
  Widget build(BuildContext context) {
    final p = pictograma;
    return Material(
      color: p.colorContraste,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              SimboloPictograma(pictograma: p, size: 56),
              const SizedBox(width: 14),
              Expanded(
                // Franja gigante (Parte 4.3): para enseñarla al chofer o al
                // guardia cuando hay mucho ruido y no se escucha la voz.
                child: NoSplitText(
                  p.frase,
                  style: TextStyle(
                    fontSize: 27,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                    color: p.colorTexto,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: onRepetir,
                tooltip: 'Escuchar otra vez',
                iconSize: 34,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: kInk,
                  minimumSize: const Size(60, 60),
                ),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
