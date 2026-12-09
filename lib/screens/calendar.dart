import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/calendario/celebracion_cumpleanos.dart';
import '../features/calendario/cumpleanos_helper.dart';
import '../features/mi_dia/mi_dia_logica.dart' show rutinaAplicaEn;
import '../features/validaciones.dart';
import '../models/evento_global_model.dart';
import '../core/mixins.dart';
import '../services/phone_notification_service.dart';
import '../services/firestore_service.dart';
import '../services/voz/tts_service.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/selector_horario_turno.dart';

part 'calendar_widgets.dart';

class PantallaCalendario extends StatefulWidget {
  const PantallaCalendario({super.key});

  @override
  State<PantallaCalendario> createState() => _EstadoPantallaCalendario();
}

class _EstadoPantallaCalendario extends State<PantallaCalendario>
    with MixinLimpieza<PantallaCalendario> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _selected = DateTime.now();
  late final _eventController = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  TimeOfDay? _eventTime;
  Duration? _eventDuration;
  late final Stream<List<EventoGlobalModel>>? _eventosGlobales =
      Firebase.apps.isEmpty ? null : FirestoreService().streamEventos();

  @override
  void initState() {
    super.initState();
    // Trae los turnos y eventos del mes desde la base de datos (si existe).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => appState.syncCalendar(_month),
    );
  }

  void _shiftMonth(int amount) {
    setState(() {
      _month = DateTime(_month.year, _month.month + amount);
      _selected = DateTime(_month.year, _month.month, 1);
    });
    appState.syncCalendar(_month);
  }

  String get _selectedLabel =>
      '${_selected.day} de ${monthNames[_selected.month - 1]}';

  /// Aviso después de guardar: dice si quedó en la base de datos o solo en
  /// el teléfono (cuando no hubo conexión).
  void _noticeSaved(String what, DateTime day, bool inDatabase) {
    if (inDatabase || !appState.databaseConnected) {
      showNotice(
        '$what guardado para el ${day.day} de ${monthNames[day.month - 1]}',
      );
    } else {
      showNotice(
        '$what guardado en el teléfono. No se pudo conectar con la base de '
        'datos.',
        color: kYellow,
        icon: Icons.cloud_off,
      );
    }
  }

  /// Evita guardar dos veces si se toca "Guardar" repetidamente.
  bool _saving = false;

  Future<void> _addEvent() async {
    final title = _eventController.text.trim();
    if (title.isEmpty || _saving) return;
    _saving = true;
    final day = DateTime(_selected.year, _selected.month, _selected.day);
    // Se cierra la hoja antes de esperar (base de datos o permiso de
    // notificaciones): así no se puede guardar dos veces.
    _eventController.clear();
    Navigator.of(context).pop();
    try {
      final event = await appState.addCalendarEvent(
        title,
        day,
        time: _eventTime,
        duration: _eventDuration,
      );
      final notified =
          event.time == null ||
          await PhoneNotificationService.instance.scheduleCalendarEvents([
            event,
          ]);
      if (event.notificationId != null) await appState.saveLocalEvent(event);
      if (!notified) {
        showNotice(
          'Evento guardado, pero no se pudo activar la notificación. '
          'Revisa los permisos del teléfono.',
          color: kRed,
          icon: Icons.notifications_off,
        );
      } else {
        _noticeSaved('Evento', day, event.origen == OrigenDato.remoto);
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _deleteEvent(EventoCalendario event) async {
    if (!await confirm(context, '¿Borrar “${event.title}”?')) return;
    await PhoneNotificationService.instance.cancel(event.notificationId);
    if (!await appState.removeCalendarEvent(event)) {
      showNotice(
        'No se pudo borrar: la base de datos no respondió.',
        color: kRed,
        icon: Icons.cloud_off,
      );
    }
  }

  Future<void> _deleteShift(TurnoCalendario shift) async {
    if (shift.origen == OrigenDato.perfil) {
      showNotice(
        'Este turno se repite cada semana. Puedes cambiarlo en “Mi perfil”.',
        color: kBlue,
        icon: Icons.info_outline,
      );
      return;
    }
    if (!await confirm(context, '¿Borrar este turno?')) return;
    if (!await appState.removeCalendarShift(shift)) {
      showNotice(
        'No se pudo borrar: la base de datos no respondió.',
        color: kRed,
        icon: Icons.cloud_off,
      );
    }
  }

  /// Botón "Agregar": primero se elige qué agregar, con dos botones grandes.
  Future<void> _showAddChooser() async {
    final choice = await showSheet<String>(
      context,
      Builder(
        builder: (sheetContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloHoja('¿Qué quieres agregar?'),
            NoSplitText(
              'Día: $_selectedLabel (evento único solo para este día)',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            BotonGrande(
              label: 'Un turno de trabajo (solo este día)',
              icon: Icons.work,
              color: kGreen,
              onPressed: () => Navigator.pop(sheetContext, 'turno'),
            ),
            const SizedBox(height: 12),
            BotonGrande(
              label: 'Un turno cubierto (solo este día)',
              icon: Icons.swap_horiz_rounded,
              color: const Color(0xFF0369A1),
              onPressed: () => Navigator.pop(sheetContext, 'turno_cubierto'),
            ),
            const SizedBox(height: 12),
            BotonGrande(
              label: 'Un evento',
              icon: Icons.event,
              onPressed: () => Navigator.pop(sheetContext, 'evento'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'evento') await _showAddEvent();
    if (choice == 'turno') await _showAddShift();
    if (choice == 'turno_cubierto') {
      await _showAddShift(turnoCubiertoInicial: true);
    }
  }

  Future<void> _showAddShift({bool turnoCubiertoInicial = false}) async {
    final day = DateTime(_selected.year, _selected.month, _selected.day);
    final placeController = TextEditingController();
    TimeOfDay start = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay end = const TimeOfDay(hour: 13, minute: 0);
    bool esTurnoCubierto = turnoCubiertoInicial;

    final save = await showSheet<bool>(
      context,
      StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final colorTurno =
              esTurnoCubierto ? const Color(0xFF0369A1) : kGreen;
          final horarioValido = HorarioTurnoHelper.rangoValido(start, end);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TituloHoja(
                esTurnoCubierto ? 'Turno cubierto en el trabajo' : 'Nuevo turno',
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colorTurno.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colorTurno.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoSplitText(
                      'Evento único · Solo para el $_selectedLabel',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: colorTurno,
                      ),
                    ),
                    NoSplitText(
                      appState.hasFixedShiftOn(day)
                          ? 'No se repite otros días y reemplaza tu horario fijo solo hoy.'
                          : 'No se repite ni llena los demás días del calendario.',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                key: const Key('calendario_turno_cubierto'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  esTurnoCubierto ? Icons.swap_horiz_rounded : Icons.work,
                  color: colorTurno,
                ),
                title: const Text(
                  'Es un turno cubierto (reemplazo)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                subtitle: const Text(
                  'Actívalo si estás cubriendo el turno de un compañero.',
                  style: TextStyle(fontSize: 15),
                ),
                value: esTurnoCubierto,
                onChanged: (v) => setSheetState(() => esTurnoCubierto = v),
              ),
              const SizedBox(height: 10),
              SelectorHorarioTurnoSenadis(
                inicio: start,
                fin: end,
                colorAcento: colorTurno,
                onCambiar: (nuevoInicio, nuevoFin) {
                  setSheetState(() {
                    start = nuevoInicio;
                    end = nuevoFin;
                  });
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: placeController,
                maxLength: 40,
                style: const TextStyle(fontSize: 20),
                decoration: InputDecoration(
                  labelText: esTurnoCubierto
                      ? '¿Dónde o a quién cubres? (opcional)'
                      : '¿Dónde? (opcional)',
                  prefixIcon: const Icon(Icons.place),
                  suffixIcon: BotonDictadoInput(controller: placeController),
                ),
              ),
              const SizedBox(height: 6),
              BotonGrande(
                label: esTurnoCubierto
                    ? 'Guardar turno cubierto'
                    : 'Guardar turno',
                icon: Icons.check,
                color: colorTurno,
                onPressed: horarioValido
                    ? () => Navigator.pop(sheetContext, true)
                    : null,
              ),
            ],
          );
        },
      ),
    );
    final place = placeController.text.trim();
    placeController.dispose();
    if (save != true) return;
    final inDatabase = await appState.addCalendarShift(
      TurnoCalendario(
        title: esTurnoCubierto ? 'Turno cubierto' : 'Mi turno',
        date: day,
        start: start,
        end: end,
        place: place.isEmpty ? null : place,
        esTurnoCubierto: esTurnoCubierto,
      ),
    );
    _noticeSaved(esTurnoCubierto ? 'Turno cubierto' : 'Turno', day, inDatabase);
  }

  Future<void> _pickEventTime() async {
    final selectedTime = await mostrarSelectorHoraDigitalSenadis(
      context,
      titulo: 'Hora del evento',
      horaInicial: _eventTime ?? TimeOfDay.now(),
      colorAcento: kBlue,
    );
    if (selectedTime != null) {
      setState(() => _eventTime = selectedTime);
    }
  }

  Future<void> _pickEventDuration() async {
    final selection =
        await showModalBottomSheet<({Duration? duration, bool custom})>(
          context: context,
          builder: (context) => Material(
            color: Theme.of(context).colorScheme.surface,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(
                    title: Text(
                      'Duración del evento',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final option in _durationOptions)
                    ListTile(
                      leading: const Icon(Icons.timelapse),
                      title: Text(
                        option.$2,
                        style: const TextStyle(fontSize: 18),
                      ),
                      onTap: () => Navigator.pop(context, (
                        duration: option.$1,
                        custom: false,
                      )),
                    ),
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: const Text(
                      'Elegir otra duración',
                      style: TextStyle(fontSize: 18),
                    ),
                    onTap: () =>
                        Navigator.pop(context, (duration: null, custom: true)),
                  ),
                  if (_eventDuration != null)
                    ListTile(
                      leading: const Icon(Icons.remove_circle_outline),
                      title: const Text(
                        'Quitar duración',
                        style: TextStyle(fontSize: 18),
                      ),
                      onTap: () => Navigator.pop(context, (
                        duration: null,
                        custom: false,
                      )),
                    ),
                ],
              ),
            ),
          ),
        );
    if (selection == null) return;

    if (selection.custom) {
      final duration = await _showCustomDurationDialog();
      if (duration != null) setState(() => _eventDuration = duration);
    } else {
      setState(() => _eventDuration = selection.duration);
    }
  }

  /// El diálogo es un widget con estado propio: sus controladores se liberan
  /// en su `dispose()`, cuando ya terminó de cerrarse (BUG-01 del QA: antes
  /// se liberaban con el campo aún en pantalla y la app se caía).
  Future<Duration?> _showCustomDurationDialog() => showDialog<Duration>(
    context: context,
    builder: (_) => _DialogoDuracion(inicial: _eventDuration),
  );

  Future<void> _showAddEvent() async {
    _eventController.clear();
    _eventTime = null;
    _eventDuration = null;
    await showSheet<void>(
      context,
      StatefulBuilder(
        builder: (context, setSheetState) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TituloHoja('Nuevo evento'),
            Text(
              'Día seleccionado: $_selectedLabel',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _eventController,
              autofocus: true,
              maxLength: 40,
              style: const TextStyle(fontSize: 20),
              decoration: InputDecoration(
                labelText: '¿Qué quieres recordar?',
                prefixIcon: const Icon(Icons.edit_calendar),
                suffixIcon: BotonDictadoInput(controller: _eventController),
              ),
              onSubmitted: (_) => _addEvent(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 48),
                Expanded(
                  child: BotonArmonioso(
                    texto: _eventTime == null
                        ? 'Elegir hora (opcional)'
                        : 'Hora: ${_eventTime!.format(context)}',
                    icono: Icons.access_time,
                    color: AppTokens.azul,
                    variante: VarianteBoton.tonal,
                    compacto: true,
                    alTocar: () async {
                      await _pickEventTime();
                      setSheetState(() {});
                    },
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: _eventTime == null
                      ? null
                      : IconButton(
                          tooltip: 'Quitar hora',
                          onPressed: () =>
                              setSheetState(() => _eventTime = null),
                          icon: const Icon(Icons.close),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 48),
                Expanded(
                  child: BotonArmonioso(
                    texto: _eventDuration == null
                        ? 'Elegir duración (opcional)'
                        : 'Duración: ${_formatDuration(_eventDuration!)}',
                    icono: Icons.timelapse,
                    color: AppTokens.azul,
                    variante: VarianteBoton.tonal,
                    compacto: true,
                    alTocar: () async {
                      await _pickEventDuration();
                      setSheetState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 8),
            BotonGrande(
              label: 'Guardar evento',
              icon: Icons.check,
              onPressed: _addEvent,
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours == 0) return '$minutes min';
    if (minutes == 0) return '$hours h';
    return '$hours h $minutes min';
  }

  static const _durationOptions = [
    (Duration(minutes: 15), '15 minutos'),
    (Duration(minutes: 30), '30 minutos'),
    (Duration(hours: 1), '1 hora'),
    (Duration(hours: 2), '2 horas'),
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstDay = DateTime(_month.year, _month.month, 1);
    final lead = firstDay.weekday - 1;
    final days = DateTime(_month.year, _month.month + 1, 0).day;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi calendario'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('calendario_escuchar_resumen'),
            tooltip: 'Escuchar resumen del día',
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () {
              HapticFeedback.selectionClick();
              final turnos = appState.shiftsFor(_selected);
              final eventos = appState.eventsFor(_selected);
              final esCumple = esCumpleanosEnFecha(
                appState.birthday,
                _selected,
              );
              final partes = <String>['Día $_selectedLabel.'];
              if (esCumple) {
                partes.add(
                  mensajeVozCumpleanos(
                    nombre: appState.username,
                    edad: edadEnFecha(appState.birthday, _selected),
                    esHoy: _sameDay(_selected, DateTime.now()),
                  ),
                );
              }
              if (turnos.isNotEmpty) {
                final nombres = turnos
                    .map((t) => t.esTurnoCubierto ? 'turno cubierto' : t.title)
                    .join(', ');
                partes.add('Tienes ${turnos.length == 1 ? "un turno" : "${turnos.length} turnos"}: $nombres.');
              }
              if (eventos.isNotEmpty) {
                final nombres = eventos.map((e) => e.title).join(', ');
                partes.add('Eventos: $nombres.');
              }
              if (turnos.isEmpty && eventos.isEmpty && !esCumple) {
                partes.add('No tienes turnos ni eventos anotados.');
              }
              TtsService.instancia.hablar(partes.join(' '));
            },
          ),
          ListenableBuilder(
            listenable: appState,
            builder: (context, _) =>
                _EstadoConexion(onRefresh: () => appState.syncCalendar(_month)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: BotonArmonioso(
            texto: 'Agregar',
            icono: Icons.add,
            color: kBlue,
            variante: VarianteBoton.primario,
            alTocar: _showAddChooser,
          ),
        ),
      ),
      body: StreamBuilder<List<EventoGlobalModel>>(
        stream: _eventosGlobales,
        builder: (context, globalSnapshot) {
          final globalEvents =
              globalSnapshot.data ?? const <EventoGlobalModel>[];
          return ListenableBuilder(
            listenable: appState,
            builder: (context, _) {
              final shifts = appState.shiftsFor(_selected);
              final events = appState.eventsFor(_selected);
              final esCumpleSeleccionado = esCumpleanosEnFecha(
                appState.birthday,
                _selected,
              );
              final globalEventsForDay = globalEvents
                  .where((event) => _sameDay(event.fecha, _selected))
                  .toList();
              final weekStart = DateTime(
                now.year,
                now.month,
                now.day - now.weekday + 1,
              );
              final week = appState.calendarCount(
                weekStart,
                DateTime(weekStart.year, weekStart.month, weekStart.day + 6),
              );
              return RefreshIndicator(
                onRefresh: () => appState.syncCalendar(_month),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    if (appState.calendarSyncError != null &&
                        appState.databaseConnected)
                      const _AvisoSinConexion(),
                    Card(
                      color: kBlue.withValues(alpha: 0.12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(Icons.summarize, color: kBlue, size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: NoSplitText(
                                'Esta semana: ${_count(week.shifts, 'turno', 'turnos')}'
                                ' y ${_count(week.events, 'evento', 'eventos')}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (appState.workShift != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        key: const Key('calendario_resumen_turno_fijo'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: kGreen.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: kGreen.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.work_history_rounded,
                              color: kGreen,
                              size: 24,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: NoSplitText(
                                _resumenTurnoSemanal(context, appState.workShift!),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: surfaceColor(context),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => _shiftMonth(-1),
                                tooltip: 'Mes anterior',
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Expanded(
                                child: NoSplitText(
                                  '${monthNames[_month.month - 1]} ${_month.year}'
                                      .toUpperCase(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _shiftMonth(1),
                                tooltip: 'Mes siguiente',
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              for (final letter in weekdayLetters)
                                Expanded(
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        letter,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          GridView.count(
                            crossAxisCount: 7,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              for (var i = 0; i < lead; i++) const SizedBox(),
                              for (var day = 1; day <= days; day++)
                                Builder(
                                  builder: (context) {
                                    final fechaCelda = DateTime(
                                      _month.year,
                                      _month.month,
                                      day,
                                    );
                                    final turnosUnicos = appState
                                        .punctualShiftsFor(fechaCelda);
                                    final tieneTurnoUnico = turnosUnicos.any(
                                      (t) => !t.esTurnoCubierto,
                                    );
                                    final tieneTurnoCubierto = turnosUnicos.any(
                                      (t) => t.esTurnoCubierto,
                                    );
                                    final tieneTurnoFijo =
                                        turnosUnicos.isEmpty &&
                                        appState.hasFixedShiftOn(fechaCelda);
                                     final tieneEventoUnico =
                                        appState
                                            .personalEventsFor(fechaCelda)
                                            .isNotEmpty ||
                                        globalEvents.any(
                                          (event) => _sameDay(
                                            event.fecha,
                                            fechaCelda,
                                          ),
                                        );
                                    final esCumpleCelda = esCumpleanosEnFecha(
                                      appState.birthday,
                                      fechaCelda,
                                    );
                                    return _DiaCalendario(
                                      date: fechaCelda,
                                      selected:
                                          _selected.year == _month.year &&
                                          _selected.month == _month.month &&
                                          _selected.day == day,
                                      today:
                                          now.year == _month.year &&
                                          now.month == _month.month &&
                                          now.day == day,
                                      hasFixedShift: tieneTurnoFijo,
                                      hasShift: tieneTurnoUnico,
                                      hasCoveredShift: tieneTurnoCubierto,
                                      hasEvent: tieneEventoUnico,
                                      isBirthday: esCumpleCelda,
                                      onTap: () => setState(
                                        () => _selected = fechaCelda,
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _Punto(color: kGreen),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: NoSplitText(
                                      'Turno único',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _Punto(color: Color(0xFF0369A1)),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: NoSplitText(
                                      'Turno cubierto',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _Punto(color: kRed),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: NoSplitText(
                                      'Evento',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (appState.birthday != null)
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _Punto(color: kColorCumpleanos),
                                    SizedBox(width: 6),
                                    Flexible(
                                      child: NoSplitText(
                                        'Cumpleaños',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    NoSplitText(
                      _capitalizar(
                        '${weekdayNames[_selected.weekday - 1]} $_selectedLabel',
                      ),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (shifts.isEmpty &&
                        events.isEmpty &&
                        globalEventsForDay.isEmpty &&
                        !esCumpleSeleccionado &&
                        !appState.routines.any(
                          (r) => rutinaAplicaEn(r, _selected),
                        ))
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: NoSplitText(
                            'Este día está libre. Toca “Agregar” para anotar un '
                            'turno o un evento.',
                            style: TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                    if (esCumpleSeleccionado)
                      _TarjetaEventoCumpleanos(
                        nombre: appState.username,
                        nacimiento: appState.birthday!,
                        fechaSeleccionada: _selected,
                        esHoy: _sameDay(_selected, now),
                        onCelebrar: () => mostrarCelebracionCumpleanos(
                          context,
                          nombre: appState.username,
                          nacimiento: appState.birthday,
                          fechaReferencia: _selected,
                        ),
                      ),
                    for (final event in globalEventsForDay)
                      _TarjetaEventoGlobal(event: event),
                    ..._construirFlujoDelDia(
                      shifts: shifts,
                      events: events,
                      dia: _selected,
                    ),
                    const SizedBox(height: 8),
                    const NotaPrivacidad(),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Widget? _subtituloEvento(EventoCalendario event) {
    final parts = [
      if (event.time != null) 'Hora: ${event.time!.format(context)}',
      if (event.duration != null)
        'Duración: ${_formatDuration(event.duration!)}',
      if (event.origen == OrigenDato.remoto) 'De la base de datos',
    ];
    if (parts.isEmpty) return null;
    return Text(parts.join(' · '), style: const TextStyle(fontSize: 16));
  }

  /// Construye el flujo cronológico completo del día combinando turnos,
  /// rutinas aplicables y eventos, marcando con un conector vertical (`|`) y
  /// aviso claro si dos actividades se superponen en horario.
  List<Widget> _construirFlujoDelDia({
    required List<TurnoCalendario> shifts,
    required List<EventoCalendario> events,
    required DateTime dia,
  }) {
    final entradas = <_EntradaFlujoCalendario>[];

    for (final s in shifts) {
      final ini = s.start != null ? s.start!.hour * 60 + s.start!.minute : null;
      final fin = s.end != null
          ? s.end!.hour * 60 + s.end!.minute
          : (ini != null ? ini + 60 : null);
      entradas.add(
        _EntradaFlujoCalendario(
          inicioMin: ini,
          finMin: fin,
          widget: _TarjetaTurno(shift: s, onDelete: () => _deleteShift(s)),
        ),
      );
    }

    // Rutinas que aplican en el día elegido (evita depender del tope de 30 días
    // y muestra siempre el flujo completo incluso en días futuros).
    for (final r in appState.routines) {
      if (!rutinaAplicaEn(r, dia)) continue;
      final ini = r.time != null ? r.time!.hour * 60 + r.time!.minute : null;
      final fin = ini != null ? ini + 30 : null;
      entradas.add(
        _EntradaFlujoCalendario(
          inicioMin: ini,
          finMin: fin,
          widget: Card(
            color: r.color.withValues(alpha: 0.12),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: r.color,
                child: const Icon(
                  Icons.event_repeat_rounded,
                  color: Colors.white,
                ),
              ),
              title: Text(
                'Rutina: ${r.title}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              subtitle: Text(
                r.time != null
                    ? 'Hora: ${r.time!.format(context)} · ${r.pasos.length} pasos'
                    : 'Horario flexible · ${r.pasos.length} pasos',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ),
      );
    }

    // Eventos personales (excluye los duplicados de rutinas ya agregados arriba).
    for (final event in events) {
      if (event.origen == OrigenDato.rutina) continue;
      final ini = event.time != null
          ? event.time!.hour * 60 + event.time!.minute
          : null;
      final durMin = event.duration?.inMinutes ?? 30;
      final fin = ini != null ? ini + durMin : null;
      entradas.add(
        _EntradaFlujoCalendario(
          inicioMin: ini,
          finMin: fin,
          widget: Card(
            child: ListTile(
              leading: const Icon(Icons.event, color: kRed, size: 30),
              title: Text(
                event.title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: _subtituloEvento(event),
              trailing: IconButton(
                tooltip: 'Borrar evento',
                icon: const Icon(Icons.delete_outline, color: kRed),
                onPressed: () => _deleteEvent(event),
              ),
            ),
          ),
        ),
      );
    }

    entradas.sort((a, b) {
      final ma = a.inicioMin ?? (1 << 30);
      final mb = b.inicioMin ?? (1 << 30);
      return ma.compareTo(mb);
    });

    final widgets = <Widget>[];
    int? maxFinAnterior;
    for (var i = 0; i < entradas.length; i++) {
      final actual = entradas[i];
      final seSuperpone =
          actual.inicioMin != null &&
          maxFinAnterior != null &&
          actual.inicioMin! < maxFinAnterior;

      if (i > 0) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                const SizedBox(width: 28),
                Container(
                  width: 4,
                  height: seSuperpone ? 28 : 14,
                  decoration: BoxDecoration(
                    color: seSuperpone ? kYellow : kBlue.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                if (seSuperpone) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: kYellow.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kYellow, width: 1.5),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: Color(0xFFB45309),
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: NoSplitText(
                              'Aviso: se superpone en horario con la actividad anterior.',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }

      widgets.add(actual.widget);
      if (actual.finMin != null) {
        if (maxFinAnterior == null || actual.finMin! > maxFinAnterior) {
          maxFinAnterior = actual.finMin;
        }
      }
    }
    return widgets;
  }
}
