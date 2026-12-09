import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/voz/tts_service.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/base/base.dart';
import '../../screens/alarma_emergente_screen.dart' show PantallaPasosRutina;
import '../../screens/calendar.dart';
import '../../screens/crearrutina.dart';
import '../../screens/tasks.dart' show abrirHojaAgregarTarea;
import '../../services/phone_notification_service.dart';
import '../tasks/tasks_controller.dart';
import '../logros/pantalla_logros.dart';
import 'adaptivo.dart';
import 'constantes_remedios.dart';
import 'mi_dia_logica.dart';
import 'reloj_mi_dia.dart';

part 'mi_dia_componentes.dart';

/// Pantalla "Mi día": se abre desde la tarjeta "Mis tareas" del Inicio.
/// [ahora] y [hablar] son inyectables para pruebas.
class PantallaMiDia extends StatefulWidget {
  const PantallaMiDia({super.key, this.ahora, this.hablar});

  final DateTime Function()? ahora;
  final Future<void> Function(String texto)? hablar;

  @override
  State<PantallaMiDia> createState() => _EstadoPantallaMiDia();
}

class _EstadoPantallaMiDia extends State<PantallaMiDia> {
  static const int _minDesplazamientoSemanas = -4;
  static const int _maxDesplazamientoSemanas = 12;

  late final RelojMiDia _reloj = RelojMiDia(ahora: widget.ahora);
  late DateTime _seleccionado = _reloj.dia.value;
  late DateTime _hoyAnterior = _reloj.dia.value;
  int _desplazamientoSemanas = 0;

  /// Posponer solo en pantalla (no crea notificaciones nuevas).
  final Map<String, DateTime> _pospuestos = {};
  final Map<String, int> _vecesPospuesto = {};

  /// Bloques abiertos o cerrados por la persona (si no, se usa el defecto).
  final Map<MomentoDia, bool> _abiertos = {};

  /// Ítem recién marcado desde la tarjeta urgente, con "Deshacer" 30 s.
  ItemDelDia? _listo;
  Timer? _timerDeshacer;


  @override
  void initState() {
    super.initState();
    _reloj.dia.addListener(_alCambiarDia);
  }

  void _alCambiarDia() {
    final nuevoHoy = _reloj.dia.value;
    if (!mounted) return;
    setState(() {
      // Si se miraba "hoy", la selección sigue al nuevo día.
      if (_seleccionado == _hoyAnterior) {
        _seleccionado = nuevoHoy;
        _desplazamientoSemanas = 0;
      }
      _hoyAnterior = nuevoHoy;
      _pospuestos.clear();
      _vecesPospuesto.clear();
    });
  }

  void _cambiarSemana(DateTime hoy, int delta) {
    final nuevo = (_desplazamientoSemanas + delta).clamp(
      _minDesplazamientoSemanas,
      _maxDesplazamientoSemanas,
    );
    if (nuevo == _desplazamientoSemanas) return;
    HapticFeedback.selectionClick();
    final semanaActual = diasDeLaSemana(
      DateTime(hoy.year, hoy.month, hoy.day + _desplazamientoSemanas * 7),
    );
    final indice = semanaActual.indexOf(_seleccionado);
    final nuevaSemana = diasDeLaSemana(
      DateTime(hoy.year, hoy.month, hoy.day + nuevo * 7),
    );
    setState(() {
      _desplazamientoSemanas = nuevo;
      _seleccionado = indice >= 0 ? nuevaSemana[indice] : nuevaSemana.first;
    });
  }

  void _volverAHoy(DateTime hoy) {
    HapticFeedback.selectionClick();
    setState(() {
      _desplazamientoSemanas = 0;
      _seleccionado = hoy;
    });
  }

  @override
  void dispose() {
    _timerDeshacer?.cancel();
    _reloj.dia.removeListener(_alCambiarDia);
    _reloj.dispose();
    unawaited(_detenerVoz());
    super.dispose();
  }

  Future<void> _detenerVoz() async {
    try {
      await TtsService.instancia.detener();
    } catch (_) {
      // Sin voz no pasa nada: el texto sigue en pantalla.
    }
  }

  Future<void> _hablar(String texto) async {
    final externo = widget.hablar;
    if (externo != null) {
      await externo(texto);
      return;
    }
    // Si la voz falla, el resumen igual se ve en pantalla.
    await TtsService.instancia.hablar(texto);
  }

  ElementoTarea? _tarea(ItemDelDia item) =>
      item.fuente is ElementoTarea ? item.fuente as ElementoTarea : null;

  void _marcarDesdeUrgente(ItemDelDia item) {
    final tarea = _tarea(item);
    if (tarea == null || tarea.done) return;
    HapticFeedback.mediumImpact();
    _alternar(tarea);
    _timerDeshacer?.cancel();
    setState(() {
      _listo = item;
      _pospuestos.remove(item.id);
    });
    _timerDeshacer = Timer(const Duration(seconds: 30), () {
      if (mounted) setState(() => _listo = null);
    });
  }

  void _deshacer() {
    final item = _listo;
    final tarea = item == null ? null : _tarea(item);
    _timerDeshacer?.cancel();
    if (tarea != null && tarea.done) appState.toggleTask(tarea);
    HapticFeedback.selectionClick();
    setState(() => _listo = null);
  }

  void _alternar(ElementoTarea tarea) {
    switch (ControladorTareas(appState).toggle(tarea)) {
      case ResultadoAlternarTarea.todasCompletadas:
        showNotice(
          '¡Terminaste todas tus tareas! Eres genial 🌟',
          sprite: 'estrella',
        );
      case ResultadoAlternarTarea.completada:
        showNotice(
          '¡Bien hecho! Completaste "${tarea.title}".',
          color: kGreen,
          icon: Icons.check_circle_rounded,
        );
      case ResultadoAlternarTarea.incompleta:
        break;
    }
  }

  void _alternarDesdeLista(ItemDelDia item) {
    final tarea = _tarea(item);
    if (tarea == null) return;
    HapticFeedback.selectionClick();
    _alternar(tarea);
    if (_listo?.id == item.id) {
      _timerDeshacer?.cancel();
      setState(() => _listo = null);
    }
  }

  void _posponer(ItemDelDia item, DateTime ahora) {
    HapticFeedback.selectionClick();
    setState(() {
      _pospuestos[item.id] = ahora.add(
        const Duration(minutes: kMinutosPosponer),
      );
      _vecesPospuesto[item.id] = (_vecesPospuesto[item.id] ?? 0) + 1;
    });
  }

  Future<void> _borrar(ItemDelDia item) async {
    final tarea = _tarea(item);
    if (tarea == null) return;
    if (!await confirm(context, '¿Borrar esta tarea?')) return;
    try {
      await PhoneNotificationService.instance.cancel(tarea.notificationId);
    } catch (_) {
      // El recordatorio pudo no existir; la tarea se borra igual.
    }
    if (!mounted) return;
    ControladorTareas(appState).remove(tarea);
  }

  void _abrir(ItemDelDia item, {required bool esHoy}) {
    final fuente = item.fuente;
    if (fuente is Rutina) {
      if (!esHoy) return; // Otro día: solo lectura.
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PantallaPasosRutina(
            rutinaId: fuente.id,
            tituloRespaldo: fuente.title,
          ),
        ),
      );
    } else if (fuente is EventoCalendario) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PantallaCalendario()),
      );
    }
  }

  Future<void> _agregar() async {
    final eleccion = await showSheet<String>(context, const _HojaAgregar());
    if (!mounted || eleccion == null) return;
    if (eleccion == 'tarea') {
      await abrirHojaAgregarTarea(context, fecha: _seleccionado);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PantallaCrearRutina()),
      );
    }
  }

  bool _abierto(BloqueDelDia b) => _abiertos[b.momento] ?? !b.completo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: contentColor(context),
        iconTheme: IconThemeData(size: 30, color: contentColor(context)),
        actionsIconTheme: IconThemeData(size: 30, color: contentColor(context)),
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Mis rutinas',
            iconSize: 28,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaCrearRutina(),
              ),
            ),
            icon: const Icon(Icons.event_repeat_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: appState,
          builder: (context, _) => ValueListenableBuilder<DateTime>(
            valueListenable: _reloj.minuto,
            builder: (context, ahora, _) => _contenido(context, ahora),
          ),
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context, DateTime ahora) {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final esHoy = _seleccionado == hoy;
    final pasado = esDiaPasado(_seleccionado, ahora);
    final noCompletadasAnteriores = esHoy
        ? appState.tareasNoCompletadasAnteriores(ahora: ahora)
        : const <ElementoTarea>[];
    final semanaBase = DateTime(
      hoy.year,
      hoy.month,
      hoy.day + _desplazamientoSemanas * 7,
    );
    final diasSemana = diasDeLaSemana(semanaBase);
    final eventos = appState.calendarEvents;
    final diasConActividades = <DateTime>{
      for (final d in diasSemana)
        if (itemsDelDia(
          dia: d,
          ahora: ahora,
          tareas: appState.tasks,
          rutinas: appState.routines,
          eventos: eventos,
        ).isNotEmpty)
          d,
    };
    final itemsHoy = itemsDelDia(
      dia: hoy,
      ahora: ahora,
      tareas: appState.tasks,
      rutinas: appState.routines,
      eventos: eventos,
    );
    final items = esHoy
        ? itemsHoy
        : itemsDelDia(
            dia: _seleccionado,
            ahora: ahora,
            tareas: appState.tasks,
            rutinas: appState.routines,
            eventos: eventos,
          );
    final bloques = agruparEnBloques(items);
    final urgente = esHoy
        ? elegirUrgente(items, ahora, pospuestos: _pospuestos)
        : null;
    final contables = itemsHoy.where((i) => i.cuentaParaProgreso);
    final resumen = resumenParaVoz(
      nombre: appState.username,
      urgente: elegirUrgente(itemsHoy, ahora, pospuestos: _pospuestos),
      ahora: ahora,
      completadas: contables.where((i) => i.hecho).length,
      total: contables.length,
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Encabezado(
                  ahora: ahora,
                  onEscuchar: () => _hablar(resumen),
                ),
                const SizedBox(height: 8),
                _TiraSemanal(
                  dias: diasSemana,
                  hoy: hoy,
                  seleccionado: _seleccionado,
                  reduceMotion: appState.accessibilityReduceMotion,
                  etiqueta: etiquetaSemana(diasSemana, hoy),
                  diasConActividades: diasConActividades,
                  puedeRetroceder:
                      _desplazamientoSemanas > _minDesplazamientoSemanas,
                  puedeAvanzar:
                      _desplazamientoSemanas < _maxDesplazamientoSemanas,
                  onSemanaAnterior: () => _cambiarSemana(hoy, -1),
                  onSemanaSiguiente: () => _cambiarSemana(hoy, 1),
                  onVolverAHoy: (!esHoy || _desplazamientoSemanas != 0)
                      ? () => _volverAHoy(hoy)
                      : null,
                  onElegir: (d) {
                    HapticFeedback.selectionClick();
                    setState(() => _seleccionado = d);
                  },
                ),
                if (!esHoy) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('mi_dia_banner_planificacion'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PaletaMiDia.of(context)
                          .azulTexto
                          .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: PaletaMiDia.of(context)
                            .azulTexto
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          pasado
                              ? Icons.history_rounded
                              : Icons.calendar_month_rounded,
                          size: 20,
                          color: PaletaMiDia.of(context).azulTexto,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pasado
                                ? 'Resumen de ${nombreCompletoDia(_seleccionado)} de '
                                      '${monthNames[_seleccionado.month - 1]}'
                                : 'Planificando ${nombreCompletoDia(_seleccionado)} de '
                                      '${monthNames[_seleccionado.month - 1]}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: PaletaMiDia.of(context).texto,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (esHoy && _listo != null)
                  _TarjetaListo(item: _listo!, onDeshacer: _deshacer)
                else if (urgente != null)
                  _TarjetaUrgente(
                    item: urgente,
                    ahora: ahora,
                    puedePosponer: puedePosponer(
                      urgente,
                      ahora,
                      _vecesPospuesto[urgente.id] ?? 0,
                    ),
                    onHecho: () => _marcarDesdeUrgente(urgente),
                    onPosponer: () => _posponer(urgente, ahora),
                  ),
                if ((esHoy && _listo != null) || urgente != null)
                  const SizedBox(height: 8),
                if (esHoy && noCompletadasAnteriores.isNotEmpty) ...[
                  _TarjetaNoCompletadasAnteriores(
                    tareas: noCompletadasAnteriores,
                    ahora: ahora,
                    onPasarAHoy: (t) {
                      HapticFeedback.selectionClick();
                      appState.moverTareaAHoy(t, ahora: ahora);
                      showNotice(
                        'Tarea movida a hoy. Quedó en tu lista.',
                        color: kBlue,
                        icon: Icons.today_rounded,
                      );
                    },
                    onMarcarHecha: (t) {
                      HapticFeedback.mediumImpact();
                      appState.completarTareaAnterior(t);
                      showNotice(
                        '¡Excelente! Quedó marcada como hecha.',
                        color: kGreen,
                        icon: Icons.check_circle_rounded,
                      );
                    },
                    onOcultar: (t) {
                      HapticFeedback.selectionClick();
                      appState.descartarAvisoTareaNoCompletada(t);
                      showNotice('Listo, ocultada. No volverá a repetirse.');
                    },
                    onOcultarTodas: noCompletadasAnteriores.length > 1
                        ? () {
                            HapticFeedback.selectionClick();
                            appState.descartarTodasNoCompletadasAnteriores(
                              ahora: ahora,
                            );
                            showNotice(
                              'Listo, ocultamos esos avisos para no repetirlos.',
                            );
                          }
                        : null,
                  ),
                  const SizedBox(height: 12),
                ],
                if (items.isEmpty)
                  _EstadoVacio(
                    texto: esHoy
                        ? preguntaDiaVacio(ahora)
                        : 'Este día no tienes rutinas ni eventos.',
                  ),
                for (final bloque in bloques)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _Bloque(
                      bloque: bloque,
                      abierto: _abierto(bloque),
                      ahora: ahora,
                      esHoy: esHoy,
                      esDiaPasado: pasado,
                      reduceMotion: appState.accessibilityReduceMotion,
                      onAlternar: () => setState(
                        () => _abiertos[bloque.momento] = !_abierto(bloque),
                      ),
                      onCheck: _alternarDesdeLista,
                      onAbrir: (item) => _abrir(item, esHoy: esHoy),
                      onBorrar: _borrar,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!pasado)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            sliver: SliverToBoxAdapter(
              child: BotonArmonioso(
                texto: esHoy ? 'Agregar a mi día' : 'Agregar para este día',
                icono: Icons.add_rounded,
                color: PaletaMiDia.of(context).azulTexto,
                variante: VarianteBoton.tonal,
                alTocar: _agregar,
              ),
            ),
          ),
      ],
    );
  }
}

/// Colores con contraste verificado (ver test de razonContraste).
class PaletaMiDia {
  const PaletaMiDia({
    required this.tarjeta,
    required this.texto,
    required this.secundario,
    required this.rojoTexto,
    required this.rojoFondo,
    required this.amarilloTexto,
    required this.amarilloFondo,
    required this.verdeTexto,
    required this.verdeFondo,
    required this.azulTexto,
    required this.borde,
  });

  final Color tarjeta;
  final Color texto;
  final Color secundario;
  final Color rojoTexto;
  final Color rojoFondo;
  final Color amarilloTexto;
  final Color amarilloFondo;
  final Color verdeTexto;
  final Color verdeFondo;
  final Color azulTexto;

  /// Borde de tarjetas: 2 px negro/blanco con alto contraste.
  final BorderSide borde;

  static const claro = PaletaMiDia(
    tarjeta: Colors.white,
    texto: kInk,
    secundario: Color(0xFF475569),
    rojoTexto: Color(0xFFB91C1C),
    rojoFondo: Color(0xFFFEE2E2),
    amarilloTexto: Color(0xFF854D0E),
    amarilloFondo: Color(0xFFFEF3C7),
    verdeTexto: Color(0xFF166534),
    verdeFondo: Color(0xFFDCFCE7),
    azulTexto: Color(0xFF1D4ED8),
    borde: BorderSide.none,
  );

  static const oscuro = PaletaMiDia(
    tarjeta: Color(0xFF1E293B),
    texto: Colors.white,
    secundario: Color(0xFFCBD5E1),
    rojoTexto: Color(0xFFFCA5A5),
    rojoFondo: Color(0xFF2A1215),
    amarilloTexto: Color(0xFFFDE68A),
    amarilloFondo: Color(0xFF2A2410),
    verdeTexto: Color(0xFF86EFAC),
    verdeFondo: Color(0xFF12301E),
    azulTexto: Color(0xFF93C5FD),
    borde: BorderSide.none,
  );

  static PaletaMiDia of(BuildContext context) {
    final oscura = Theme.of(context).brightness == Brightness.dark;
    final base = oscura ? oscuro : claro;
    if (!appState.accessibilityHighContrast) return base;
    return PaletaMiDia(
      tarjeta: base.tarjeta,
      texto: base.texto,
      secundario: base.texto,
      rojoTexto: base.rojoTexto,
      rojoFondo: base.rojoFondo,
      amarilloTexto: base.amarilloTexto,
      amarilloFondo: base.amarilloFondo,
      verdeTexto: base.verdeTexto,
      verdeFondo: base.verdeFondo,
      azulTexto: base.azulTexto,
      borde: BorderSide(
        color: oscura ? Colors.white : Colors.black,
        width: 2,
      ),
    );
  }
}

/// Colores de botones principales (texto blanco u oscuro, 4,5:1 o más).
const kVerdeBoton = Color(0xFF15803D);
const kAmarilloBoton = Color(0xFFFFB300);

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.ahora, required this.onEscuchar});

  final DateTime ahora;
  final VoidCallback onEscuchar;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final logros = OutlinedButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PantallaLogros()),
      ),
      icon: const Icon(Icons.emoji_events_rounded, size: 26),
      label: const NoSplitText(
        'Logros',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: Size(48, altoMinimoTactil(context)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        foregroundColor: p.azulTexto,
        side: BorderSide(color: p.azulTexto, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
    final boton = OutlinedButton.icon(
      onPressed: onEscuchar,
      icon: const Icon(Icons.volume_up_rounded, size: 26),
      label: const NoSplitText(
        'Escuchar',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: Size(48, altoMinimoTactil(context)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        foregroundColor: p.azulTexto,
        side: BorderSide(color: p.azulTexto, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
    final titulos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NoSplitText(
          textoFechaEncabezado(ahora),
          style: TextStyle(fontSize: 16, color: p.secundario),
        ),
        Semantics(
          header: true,
          child: NoSplitText(
            'Mi día',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: p.texto,
              height: 1.08,
            ),
          ),
        ),
      ],
    );
    if (textoGrande(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titulos,
          const SizedBox(height: 6),
          boton,
          const SizedBox(height: 6),
          logros,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titulos,
        const SizedBox(height: 6),
        FilaAdaptable(espacio: 8, children: [boton, logros]),
      ],
    );
  }
}
