import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/voz/tts_service.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../shared/base/no_split_text.dart';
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
  late final RelojMiDia _reloj = RelojMiDia(ahora: widget.ahora);
  late DateTime _seleccionado = _reloj.dia.value;
  late DateTime _hoyAnterior = _reloj.dia.value;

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
      if (_seleccionado == _hoyAnterior) _seleccionado = nuevoHoy;
      _hoyAnterior = nuevoHoy;
      _pospuestos.clear();
      _vecesPospuesto.clear();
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
    final eventos = appState.calendarEvents;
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
                  dias: diasDeLaSemana(hoy),
                  hoy: hoy,
                  seleccionado: _seleccionado,
                  reduceMotion: appState.accessibilityReduceMotion,
                  onElegir: (d) {
                    HapticFeedback.selectionClick();
                    setState(() => _seleccionado = d);
                  },
                ),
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
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          sliver: SliverToBoxAdapter(
            child: OutlinedButton.icon(
              onPressed: _agregar,
              icon: const Icon(Icons.add_rounded, size: 28),
              label: const NoSplitText(
                'Agregar a mi día',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(
                  double.infinity,
                  altoMinimoTactil(context, principal: true),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                foregroundColor: PaletaMiDia.of(context).azulTexto,
                side: BorderSide(color: PaletaMiDia.of(context).azulTexto, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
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

class _TiraSemanal extends StatelessWidget {
  const _TiraSemanal({
    required this.dias,
    required this.hoy,
    required this.seleccionado,
    required this.reduceMotion,
    required this.onElegir,
  });

  final List<DateTime> dias;
  final DateTime hoy;
  final DateTime seleccionado;
  final bool reduceMotion;
  final ValueChanged<DateTime> onElegir;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Row(
      children: [
        for (final d in dias)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _CeldaDia(
                dia: d,
                esHoy: d == hoy,
                elegido: d == seleccionado,
                paleta: p,
                reduceMotion: reduceMotion,
                onTap: () => onElegir(d),
              ),
            ),
          ),
      ],
    );
  }
}

class _CeldaDia extends StatelessWidget {
  const _CeldaDia({
    required this.dia,
    required this.esHoy,
    required this.elegido,
    required this.paleta,
    required this.reduceMotion,
    required this.onTap,
  });

  final DateTime dia;
  final bool esHoy;
  final bool elegido;
  final PaletaMiDia paleta;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorTexto = elegido ? Colors.white : paleta.texto;
    return Semantics(
      button: true,
      selected: elegido,
      label: '${nombreCompletoDia(dia)}${esHoy ? ', hoy' : ''}',
      excludeSemantics: true,
      child: Material(
        color: elegido ? kBlue : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: elegido
              ? BorderSide.none
              : esHoy
              ? BorderSide(color: paleta.azulTexto, width: 2)
              : paleta.borde,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: altoMinimoTactil(context)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      abreviaturaDia(dia),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorTexto,
                      ),
                    ),
                    Text(
                      '${dia.day}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: colorTexto,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ícono o sprite del ítem dentro de un círculo.
class _IconoItem extends StatelessWidget {
  const _IconoItem({required this.item, this.lado = 48, this.relleno});

  final ItemDelDia item;
  final double lado;
  final Color? relleno;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: relleno ?? item.color.withValues(alpha: 0.18),
      ),
      alignment: Alignment.center,
      child: item.sprite != null
          ? SpriteDecorativo(item.sprite!, size: lado * 0.66)
          : Icon(
              item.icono,
              size: lado * 0.55,
              color: relleno != null ? Colors.white : item.color,
            ),
    );
  }
}

class _TarjetaUrgente extends StatelessWidget {
  const _TarjetaUrgente({
    required this.item,
    required this.ahora,
    required this.puedePosponer,
    required this.onHecho,
    required this.onPosponer,
  });

  final ItemDelDia item;
  final DateTime ahora;
  final bool puedePosponer;
  final VoidCallback onHecho;
  final VoidCallback onPosponer;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final atrasado = estadoDe(item, ahora) == EstadoItem.atrasado;
    final colorBorde = atrasado ? const Color(0xFFDC2626) : kYellow;
    final pildora = textoPildora(item, ahora);
    final consultar = superoAtrasoMaximo(item, ahora);
    final primario = altoMinimoTactil(context, principal: true);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colorBorde, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: atrasado ? p.rojoFondo : p.amarilloFondo,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    atrasado
                        ? Icons.warning_amber_rounded
                        : Icons.schedule_rounded,
                    size: 20,
                    color: atrasado ? p.rojoTexto : p.amarilloTexto,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: NoSplitText(
                      pildora,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: atrasado ? p.rojoTexto : p.amarilloTexto,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _IconoItem(
                  item: item,
                  lado: 48,
                  relleno: item.sprite == null
                      ? (atrasado ? const Color(0xFFB91C1C) : item.color)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        item.titulo,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: p.texto,
                        ),
                      ),
                      NoSplitText(
                        subtextoUrgente(item, ahora),
                        style: TextStyle(fontSize: 16, color: p.secundario),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (consultar) ...[
              const SizedBox(height: 6),
              NoSplitText(
                kTextoConsultaMedico,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.texto,
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilaAdaptable(
              children: [
                FilledButton.icon(
                  onPressed: onHecho,
                  icon: const Icon(Icons.check_rounded, size: 28),
                  label: NoSplitText(
                    etiquetaAccion(item),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: kVerdeBoton,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, primario),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                if (puedePosponer)
                  FilledButton.icon(
                    onPressed: onPosponer,
                    icon: const Icon(Icons.schedule_rounded, size: 26),
                    label: const NoSplitText(
                      'En 10 min',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: kAmarilloBoton,
                      foregroundColor: kInk,
                      minimumSize: Size(0, primario),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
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

class _TarjetaListo extends StatelessWidget {
  const _TarjetaListo({required this.item, required this.onDeshacer});

  final ItemDelDia item;
  final VoidCallback onDeshacer;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.verdeFondo,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: kVerdeBoton, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 36, color: p.verdeTexto),
                const SizedBox(width: 10),
                Expanded(
                  child: NoSplitText(
                    'Listo ✓  ${item.titulo}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: p.verdeTexto,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onDeshacer,
              icon: const Icon(Icons.undo_rounded, size: 26),
              label: const NoSplitText(
                'Deshacer',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, altoMinimoTactil(context, principal: true)),
                foregroundColor: p.verdeTexto,
                side: BorderSide(color: p.verdeTexto, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EstadoVacio extends StatelessWidget {
  const _EstadoVacio({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.wb_twilight_rounded, size: 48, color: p.secundario),
          const SizedBox(height: 10),
          NoSplitText(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: p.texto,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconoMomento(MomentoDia m) => switch (m) {
  MomentoDia.manana => Icons.wb_twilight_rounded,
  MomentoDia.tarde => Icons.wb_sunny_rounded,
  MomentoDia.noche => Icons.nightlight_round,
  MomentoDia.sinHora => Icons.schedule_rounded,
};

class _Bloque extends StatelessWidget {
  const _Bloque({
    required this.bloque,
    required this.abierto,
    required this.ahora,
    required this.esHoy,
    required this.reduceMotion,
    required this.onAlternar,
    required this.onCheck,
    required this.onAbrir,
    required this.onBorrar,
  });

  final BloqueDelDia bloque;
  final bool abierto;
  final DateTime ahora;
  final bool esHoy;
  final bool reduceMotion;
  final VoidCallback onAlternar;
  final ValueChanged<ItemDelDia> onCheck;
  final ValueChanged<ItemDelDia> onAbrir;
  final ValueChanged<ItemDelDia> onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final nombre = nombreMomento(bloque.momento);
    final contador = bloque.total == 0
        ? ''
        : '${bloque.completados} de ${bloque.total} tareas completadas';
    final accion = abierto ? 'tocar para contraer' : 'tocar para expandir';

    final encabezado = Semantics(
      button: true,
      expanded: abierto,
      label: [
        'Bloque $nombre',
        if (contador.isNotEmpty) contador,
        accion,
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: p.tarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: p.borde,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onAlternar,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: altoMinimoTactil(context)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    _iconoMomento(bloque.momento),
                    size: 28,
                    color: p.azulTexto,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          nombre,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: p.texto,
                          ),
                        ),
                        if (bloque.total > 0)
                          bloque.completo
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.verdeFondo,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_rounded,
                                        size: 20,
                                        color: p.verdeTexto,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${bloque.completados} de ${bloque.total}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: p.verdeTexto,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Text(
                                  textoContador(
                                    bloque.completados,
                                    bloque.total,
                                  ),
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: p.secundario,
                                  ),
                                ),
                      ],
                    ),
                  ),
                  Icon(
                    abierto
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 30,
                    color: p.texto,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        encabezado,
        AnimatedSize(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: abierto
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in bloque.items) ...[
                      const SizedBox(height: 8),
                      _FilaItem(
                        item: item,
                        ahora: ahora,
                        esHoy: esHoy,
                        onCheck: () => onCheck(item),
                        onAbrir: () => onAbrir(item),
                        onBorrar: () => onBorrar(item),
                      ),
                    ],
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _FilaItem extends StatelessWidget {
  const _FilaItem({
    required this.item,
    required this.ahora,
    required this.esHoy,
    required this.onCheck,
    required this.onAbrir,
    required this.onBorrar,
  });

  final ItemDelDia item;
  final DateTime ahora;
  final bool esHoy;
  final VoidCallback onCheck;
  final VoidCallback onAbrir;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final estado = esHoy ? estadoDe(item, ahora) : EstadoItem.pendiente;
    final atrasado = estado == EstadoItem.atrasado;
    final pronto = estado == EstadoItem.pronto;
    final detalle = textoFila(item, ahora, esHoy: esHoy);
    final colorDetalle = atrasado
        ? p.rojoTexto
        : pronto
        ? p.amarilloTexto
        : p.secundario;
    final abrible =
        item.origen == OrigenItem.evento ||
        (item.origen == OrigenItem.rutina && esHoy);

    final cuerpo = Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(
        children: [
          _IconoItem(item: item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NoSplitText(
                  item.titulo,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: item.hecho ? p.secundario : p.texto,
                    decoration: item.hecho ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (detalle.isNotEmpty)
                  Row(
                    children: [
                      if (atrasado) ...[
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: colorDetalle,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: NoSplitText(
                          detalle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: atrasado || pronto
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: colorDetalle,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final Widget derecha;
    if (item.tieneCheck) {
      derecha = Semantics(
        container: true,
        button: true,
        checked: item.hecho,
        label: item.hecho
            ? '${item.titulo}, completada. Tocar para desmarcar'
            : 'Marcar ${item.titulo} como hecha',
        excludeSemantics: true,
        child: InkWell(
          onTap: onCheck,
          borderRadius: BorderRadius.circular(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.hecho ? kVerdeBoton : p.tarjeta,
                  border: Border.all(
                    color: item.hecho
                        ? kVerdeBoton
                        : pronto
                        ? const Color(0xFFB45309)
                        : p.secundario,
                    width: 3,
                  ),
                ),
                child: item.hecho
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : null,
              ),
            ),
          ),
        ),
      );
    } else if (abrible) {
      derecha = Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Icon(Icons.chevron_right_rounded, size: 30, color: p.texto),
      );
    } else {
      derecha = const SizedBox(width: 12);
    }

    return Material(
      color: p.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: p.borde,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: abrible ? onAbrir : null,
        onLongPress: item.tieneCheck ? onBorrar : null,
        child: Row(
          children: [
            Expanded(child: cuerpo),
            derecha,
          ],
        ),
      ),
    );
  }
}

class _HojaAgregar extends StatelessWidget {
  const _HojaAgregar();

  @override
  Widget build(BuildContext context) {
    Widget boton(String texto, IconData icono, String valor, Color color) =>
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(valor),
          icon: Icon(icono, size: 30),
          label: Text(
            texto,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: Size(
              double.infinity,
              altoMinimoTactil(context, principal: true),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('¿Qué quieres agregar?'),
        const SizedBox(height: 16),
        boton('Una tarea', Icons.check_circle_outline_rounded, 'tarea',
            const Color(0xFF1D4ED8)),
        const SizedBox(height: 12),
        boton('Una rutina', Icons.event_repeat_rounded, 'rutina',
            const Color(0xFF6D28D9)),
      ],
    );
  }
}
