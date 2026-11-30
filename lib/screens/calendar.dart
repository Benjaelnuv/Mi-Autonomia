import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
import '../shared/widgets/selector_horario_turno.dart';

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
              decoration: const InputDecoration(
                labelText: '¿Qué quieres recordar?',
                prefixIcon: Icon(Icons.edit_calendar),
              ),
              onSubmitted: (_) => _addEvent(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(width: 48),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _pickEventTime();
                      setSheetState(() {});
                    },
                    icon: const Icon(Icons.access_time),
                    label: Text(
                      _eventTime == null
                          ? 'Elegir hora (opcional)'
                          : 'Hora: ${_eventTime!.format(context)}',
                      style: const TextStyle(fontSize: 17),
                    ),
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
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _pickEventDuration();
                      setSheetState(() {});
                    },
                    icon: const Icon(Icons.timelapse),
                    label: Text(
                      _eventDuration == null
                          ? 'Elegir duración (opcional)'
                          : 'Duración: ${_formatDuration(_eventDuration!)}',
                      style: const TextStyle(fontSize: 17),
                    ),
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
              final partes = <String>['Día $_selectedLabel.'];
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
              if (turnos.isEmpty && eventos.isEmpty) {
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
          child: FilledButton.icon(
            onPressed: _showAddChooser,
            style: FilledButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            icon: const Icon(Icons.add, size: 28),
            label: const NoSplitText(
              'Agregar',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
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
                                'Horario semanal (${_diasTurnoFijo(appState.workShift!.weekdays)}): '
                                '${_rangoHoras(context, appState.workShift!.start, appState.workShift!.end)}',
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
                                      onTap: () => setState(
                                        () => _selected = fechaCelda,
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              Row(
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
                              Row(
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
                              Row(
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

class _EntradaFlujoCalendario {
  const _EntradaFlujoCalendario({
    required this.inicioMin,
    required this.finMin,
    required this.widget,
  });

  final int? inicioMin;
  final int? finMin;
  final Widget widget;
}

class _TarjetaEventoGlobal extends StatelessWidget {
  const _TarjetaEventoGlobal({required this.event});

  final EventoGlobalModel event;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.red.shade300, width: 2),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const Icon(Icons.celebration, color: Colors.red, size: 36),
        title: Text(
          event.titulo,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          event.tipo == 'feriado' ? 'Feriado Oficial en Chile' : event.tipo,
          style: const TextStyle(color: Color(0xFF475569), fontSize: 16),
        ),
      ),
    );
  }
}

String _diasTurnoFijo(Set<int> weekdays) {
  final ordenados = weekdays.toList()..sort();
  if (ordenados.length == 5 &&
      ordenados.first == 1 &&
      ordenados.last == 5) {
    return 'Lun a Vie';
  }
  const cortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  return ordenados
      .where((d) => d >= 1 && d <= 7)
      .map((d) => cortos[d - 1])
      .join(', ');
}

String _capitalizar(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String _rangoHoras(BuildContext context, TimeOfDay? start, TimeOfDay? end) {
  if (start == null && end == null) return 'Horario flexible';
  if (end == null) return 'Desde las ${start!.format(context)}';
  if (start == null) return 'Hasta las ${end.format(context)}';
  return '${start.format(context)} a ${end.format(context)}';
}

class _TarjetaTurno extends StatelessWidget {
  const _TarjetaTurno({required this.shift, required this.onDelete});
  final TurnoCalendario shift;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final esCubierto = shift.esTurnoCubierto;
    final colorBase = esCubierto ? const Color(0xFF0369A1) : kGreen;
    final detalle = [
      if (esCubierto) 'Turno cubierto en el trabajo',
      _rangoHoras(context, shift.start, shift.end),
      if (shift.place != null) shift.place!,
      switch (shift.origen) {
        OrigenDato.perfil => 'Horario semanal (Mi perfil)',
        OrigenDato.remoto => 'Solo este día · Base de datos',
        _ => 'Solo este día',
      },
    ].whereType<String>().join(' · ');
    return Card(
      color: colorBase.withValues(alpha: 0.14),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: colorBase,
          child: Icon(
            esCubierto ? Icons.swap_horiz_rounded : Icons.work,
            color: Colors.white,
          ),
        ),
        title: Text(
          shift.title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(detalle, style: const TextStyle(fontSize: 16)),
        trailing: IconButton(
          tooltip: shift.origen == OrigenDato.perfil
              ? 'Cambiar en Mi perfil'
              : 'Borrar turno',
          icon: Icon(
            shift.origen == OrigenDato.perfil
                ? Icons.info_outline
                : Icons.delete_outline,
            color: shift.origen == OrigenDato.perfil ? kBlue : kRed,
          ),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

/// Ícono de la barra: muestra si el calendario está conectado a la base de
/// datos. Al tocarlo se vuelve a sincronizar.
class _EstadoConexion extends StatelessWidget {
  const _EstadoConexion({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (appState.calendarSyncing) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
        ),
      );
    }
    final connected = appState.databaseConnected;
    final error = appState.calendarSyncError != null;
    return IconButton(
      tooltip: !connected
          ? 'Guardado en el teléfono'
          : error
          ? 'Sin conexión con la base de datos'
          : 'Conectado a la base de datos',
      icon: Icon(
        !connected
            ? Icons.smartphone
            : error
            ? Icons.cloud_off
            : Icons.cloud_done,
      ),
      onPressed: () {
        if (!connected) {
          showNotice(
            'Tus turnos y eventos se guardan en este teléfono.',
            color: kBlue,
            icon: Icons.smartphone,
          );
          return;
        }
        onRefresh();
      },
    );
  }
}

class _AvisoSinConexion extends StatelessWidget {
  const _AvisoSinConexion();

  @override
  Widget build(BuildContext context) => Card(
    color: kYellow.withValues(alpha: 0.22),
    child: const ListTile(
      leading: Icon(Icons.cloud_off, color: kInk, size: 30),
      title: Text(
        'Sin conexión',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        'Te muestro lo guardado en el teléfono. Desliza hacia abajo para '
        'intentar de nuevo.',
        style: TextStyle(fontSize: 16),
      ),
    ),
  );
}

class _Punto extends StatelessWidget {
  const _Punto({required this.color, this.size = 10});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _DialogoDuracion extends StatefulWidget {
  const _DialogoDuracion({this.inicial});
  final Duration? inicial;

  @override
  State<_DialogoDuracion> createState() => _EstadoDialogoDuracion();
}

class _EstadoDialogoDuracion extends State<_DialogoDuracion> {
  late final _hours = TextEditingController(
    text: '${widget.inicial?.inHours ?? 1}',
  );
  late final _minutes = TextEditingController(
    text: '${widget.inicial?.inMinutes.remainder(60) ?? 0}',
  );
  String? _error;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _accept() {
    final result = validarDuracion(_hours.text, _minutes.text);
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    Navigator.pop(context, result.duracion);
  }

  Widget _field(TextEditingController controller, String label) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(2),
    ],
    decoration: InputDecoration(labelText: label),
    onChanged: (_) {
      if (_error != null) setState(() => _error = null);
    },
    onSubmitted: (_) => _accept(),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Duración personalizada'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: _field(_hours, 'Horas (0 a 23)')),
            const SizedBox(width: 12),
            Expanded(child: _field(_minutes, 'Minutos (0 a 59)')),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: const TextStyle(color: kRed)),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _accept, child: const Text('Usar duración')),
    ],
  );
}

class _DiaCalendario extends StatelessWidget {
  const _DiaCalendario({
    required this.date,
    required this.selected,
    required this.today,
    required this.hasFixedShift,
    required this.hasShift,
    required this.hasCoveredShift,
    required this.hasEvent,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final bool today;
  final bool hasFixedShift;
  final bool hasShift;
  final bool hasCoveredShift;
  final bool hasEvent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: [
      '${date.day} de ${monthNames[date.month - 1]}',
      if (today) 'hoy',
      if (hasCoveredShift) 'tiene turno cubierto',
      if (hasShift) 'tiene turno único',
      if (hasFixedShift) 'tiene horario semanal',
      if (hasEvent) 'tiene evento',
    ].join(', '),
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected
              ? kBlue
              : (hasFixedShift ? kGreen.withValues(alpha: 0.13) : null),
          border: today ? Border.all(color: kYellow, width: 3) : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : contentColor(context),
                  ),
                ),
              ),
            ),
            if (hasShift || hasCoveredShift || hasEvent)
              Positioned(
                bottom: 3,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasShift)
                      _Punto(color: selected ? Colors.white : kGreen, size: 6),
                    if (hasShift && (hasCoveredShift || hasEvent))
                      const SizedBox(width: 2),
                    if (hasCoveredShift)
                      _Punto(
                        color: selected
                            ? Colors.white
                            : const Color(0xFF0369A1),
                        size: 6,
                      ),
                    if (hasCoveredShift && hasEvent) const SizedBox(width: 2),
                    if (hasEvent)
                      _Punto(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.75)
                            : kRed,
                        size: 6,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
