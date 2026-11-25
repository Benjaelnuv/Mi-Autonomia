import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/validaciones.dart';
import '../core/mixins.dart';
import '../services/phone_notification_service.dart';
import '../shared/base/base.dart';
import '../shared/widgets/celebracion_logro.dart';
import '../core/state.dart';
import '../core/theme.dart';

class PantallaCrearRutina extends StatefulWidget {
  const PantallaCrearRutina({super.key});

  @override
  State<PantallaCrearRutina> createState() => _EstadoPantallaCrearRutina();
}

class _EstadoPantallaCrearRutina extends State<PantallaCrearRutina>
    with MixinLimpieza<PantallaCrearRutina> {
  Future<void> _openEditor([Rutina? routine]) async {
    final saved = await showSheet<Rutina>(
      context,
      _EditorRutina(initial: routine),
    );
    if (!mounted || saved == null) return;
    if (routine == null) {
      appState.addRoutine(saved);
    } else {
      // Avisos antiguos de calendario (versiones anteriores): se limpian.
      final oldEvents = appState.calendarEvents
          .where((event) => event.title == 'Rutina: ${routine.title}')
          .toList();
      await PhoneNotificationService.instance.cancelCalendarEvents(oldEvents);
      appState.updateRoutine(routine, saved);
    }
    // El aviso de la hora ya no es una notificación simple: lo programa el
    // despertador de rutinas (AlarmaRutinasService) vía appState, así no
    // suenan dos avisos a la misma hora.
    final permiso = saved.time == null
        ? true
        : await PhoneNotificationService.instance.ensurePermission();
    if (!mounted) return;
    final base = routine == null
        ? 'Rutina creada y conectada con el calendario.'
        : 'Rutina actualizada.';
    showNotice(
      saved.time == null
          ? base
          : permiso
          ? '$base El despertador sonará a las ${saved.time!.format(context)}.'
          : 'Rutina guardada, pero no se pudo activar el despertador. '
                'Revisa los permisos del teléfono.',
      color: permiso ? kGreen : kRed,
    );
    setState(() {});
  }

  Future<void> _remove(Rutina routine) async {
    if (!await confirm(context, '¿Eliminar la rutina "${routine.title}"?')) {
      return;
    }
    final events = appState.calendarEvents
        .where((event) => event.title == 'Rutina: ${routine.title}')
        .toList();
    await PhoneNotificationService.instance.cancelCalendarEvents(events);
    appState.removeRoutine(routine);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis rutinas'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openEditor,
        backgroundColor: kYellow,
        foregroundColor: kInk,
        icon: const Icon(Icons.add),
        label: const Text(
          'Crear rutina',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          if (appState.routines.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Aquí podrás organizar tus días.\n'
                  'Toca “Crear rutina” para comenzar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: appState.routines.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final routine = appState.routines[index];
              return _RoutineCard(
                routine: routine,
                onEdit: () => _openEditor(routine),
                onDelete: () => _remove(routine),
              );
            },
          );
        },
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.onEdit,
    required this.onDelete,
  });

  final Rutina routine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String get _typeLabel => switch (routine.type) {
    TipoRutina.diaria => 'Todos los días',
    TipoRutina.semanal => 'Cada semana',
    TipoRutina.diaEspecial => 'Día especial',
  };

  @override
  Widget build(BuildContext context) {
    final exitosa = routine.exitosa;
    final horaTexto = routine.time != null
        ? routine.time!.format(context)
        : 'Horario flexible';

    return Card(
      elevation: exitosa ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: exitosa
              ? kGreen
              : Theme.of(context).dividerColor.withValues(alpha: 0.2),
          width: exitosa ? 2.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera de la rutina (sin color fijo de tarjeta)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              routine.title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (exitosa) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: kGreen.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: kGreen, width: 1.5),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: kGreen,
                                    size: 18,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    '¡Éxito!',
                                    style: TextStyle(
                                      color: kGreen,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time_filled,
                            size: 18,
                            color: Theme.of(context).hintColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: NoSplitText(
                              '$horaTexto · $_typeLabel',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).hintColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Editar rutina',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, color: kBlue, size: 26),
                ),
                IconButton(
                  tooltip: 'Eliminar rutina',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline, color: kRed, size: 26),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Barra de progreso y pasos
            NoSplitText(
              exitosa
                  ? '¡Completaste todos los pasos!'
                  : '${routine.pasosCompletados} de ${routine.pasos.length} pasos completados',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: exitosa ? kGreen : null,
              ),
            ),
            const SizedBox(height: 8),

            // Lista interactiva de pasos (los colores son individuales por paso)
            for (var i = 0; i < routine.pasos.length; i++) ...[
              _PasoRutinaTile(
                index: i + 1,
                paso: routine.pasos[i],
                onToggle: () {
                  HapticFeedback.mediumImpact();
                  final completa = appState.togglePasoRutina(
                    routine,
                    routine.pasos[i],
                  );
                  if (completa) {
                    CelebracionLogro.mostrar(
                      context,
                      mensaje: '¡Completaste "${routine.title}"!',
                    );
                  }
                },
              ),
              if (i < routine.pasos.length - 1) const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}

class _PasoRutinaTile extends StatelessWidget {
  const _PasoRutinaTile({
    required this.index,
    required this.paso,
    required this.onToggle,
  });

  final int index;
  final PasoRutina paso;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final horaTexto = paso.time?.format(context);

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: paso.done
              ? kGreen.withValues(alpha: 0.1)
              : paso.color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: paso.done ? kGreen : paso.color,
            width: paso.done ? 2 : 1.5,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: paso.color,
              child: Text(
                '$index',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paso.title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      decoration: paso.done ? TextDecoration.lineThrough : null,
                      color: paso.done ? Theme.of(context).hintColor : null,
                    ),
                  ),
                  if (horaTexto != null)
                    Text(
                      'Hora sugerida: $horaTexto',
                      style: TextStyle(
                        fontSize: 16,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                ],
              ),
            ),
            Checkbox(
              value: paso.done,
              activeColor: kGreen,
              onChanged: (_) => onToggle(),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorRutina extends StatefulWidget {
  const _EditorRutina({this.initial});
  final Rutina? initial;

  @override
  State<_EditorRutina> createState() => _EstadoEditorRutina();
}

class _EstadoEditorRutina extends State<_EditorRutina>
    with MixinLimpieza<_EditorRutina> {
  static const _stepColors = [kBlue, kGreen, kYellow, kRed, Color(0xFF9333EA)];
  static const _stepColorLabels = [
    'Azul',
    'Verde',
    'Amarillo',
    'Rojo',
    'Violeta',
  ];

  late final _title = registrarLimpieza(
    TextEditingController(text: widget.initial?.title),
    (controller) => controller.dispose(),
  );
  late TipoRutina _type;
  late Set<int> _weekdays;
  DateTime? _specialDate;
  TimeOfDay? _time;
  late List<PasoRutina> _pasos;
  final _taskController = TextEditingController();
  Color _newStepColor = kBlue;
  TimeOfDay? _newStepTime;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _type = initial?.type ?? TipoRutina.diaria;
    _weekdays = {...?initial?.weekdays};
    _specialDate = initial?.specialDate;
    _time = initial?.time;
    _pasos =
        initial?.pasos
            .map(
              (p) => PasoRutina(
                title: p.title,
                time: p.time,
                color: p.color,
                done: p.done,
              ),
            )
            .toList() ??
        [];
  }

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: fechaInicialNoPasada(_specialDate, DateTime.now()),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      helpText: 'Elige el día especial',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _specialDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Hora de inicio de la rutina',
      cancelText: 'Horario flexible',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _pickStepTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          _newStepTime ?? (_time ?? const TimeOfDay(hour: 9, minute: 0)),
      helpText: 'Hora para este paso',
      cancelText: 'Sin hora fija',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _newStepTime = picked);
  }

  void _addTask() {
    final task = _taskController.text.trim();
    if (task.isEmpty) return;
    setState(() {
      _pasos.add(
        PasoRutina(title: task, color: _newStepColor, time: _newStepTime),
      );
      _taskController.clear();
      _newStepTime = null;
    });
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty || _pasos.isEmpty) {
      showNotice(
        'Escribe un nombre y agrega al menos un paso.',
        color: kRed,
        icon: Icons.info_outline,
      );
      return;
    }
    if (_type == TipoRutina.semanal && _weekdays.isEmpty) {
      showNotice('Elige al menos un día de la semana.', color: kRed);
      return;
    }
    if (_type == TipoRutina.diaEspecial && _specialDate == null) {
      showNotice('Elige la fecha especial.', color: kRed);
      return;
    }
    Navigator.of(context).pop(
      Rutina(
        title: title,
        type: _type,
        pasos: _pasos,
        time: _time,
        weekdays: _weekdays,
        specialDate: _specialDate,
      ),
    );
  }

  bool get _hayCambios {
    final title = _title.text.trim();
    final initial = widget.initial;
    if (initial == null) {
      return title.isNotEmpty || _pasos.isNotEmpty || _specialDate != null;
    }
    return title != initial.title ||
        _pasos.length != initial.pasos.length ||
        _type != initial.type;
  }

  Future<bool> _confirmarSalida() async {
    if (!_hayCambios) return true;
    return confirm(
      context,
      '¿Quieres salir sin guardar? Los cambios que hiciste no se guardarán.',
    );
  }

  String _dateLabel(DateTime date) =>
      '${date.day} de ${monthNames[date.month - 1]} de ${date.year}';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hayCambios,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalida();
        if (salir && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: TituloHoja(
                  widget.initial == null ? 'Crear rutina' : 'Editar rutina',
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 28),
                tooltip: 'Cerrar sin guardar',
                onPressed: () async {
                  final salir = await _confirmarSalida();
                  if (salir && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
          const Text(
            'Organiza tus pasos con su propia hora y color.',
            style: TextStyle(fontSize: 17),
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          maxLength: 35,
          style: const TextStyle(fontSize: 21),
          decoration: const InputDecoration(
            labelText: 'Nombre de la rutina',
            hintText: 'Ejemplo: Prepararme para salir',
            prefixIcon: Icon(Icons.edit),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '¿Cuándo se repite?',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (valor, etiqueta, icono) in const [
              (TipoRutina.diaria, 'Diaria', Icons.today),
              (TipoRutina.semanal, 'Semanal', Icons.date_range),
              (TipoRutina.diaEspecial, 'Especial', Icons.star),
            ])
              ChoiceChip(
                avatar: Icon(icono, size: 18),
                label: Text(etiqueta),
                selected: _type == valor,
                onSelected: (_) => setState(() => _type = valor),
              ),
          ],
        ),
        if (_type == TipoRutina.semanal) ...[
          const SizedBox(height: 12),
          const Text('Selecciona los días:', style: TextStyle(fontSize: 18)),
          Wrap(
            spacing: 6,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(weekdayNames[day - 1].substring(0, 3)),
                  selected: _weekdays.contains(day),
                  onSelected: (selected) => setState(
                    () => selected ? _weekdays.add(day) : _weekdays.remove(day),
                  ),
                ),
            ],
          ),
        ],
        if (_type == TipoRutina.diaEspecial) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: kBlue.withValues(alpha: 0.08),
                foregroundColor: contentColor(context),
                side: const BorderSide(color: kBlue, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.event, color: kBlue, size: 26),
              label: NoSplitText(
                _specialDate == null
                    ? 'Elegir fecha (tocar aquí)'
                    : 'Fecha: ${_dateLabel(_specialDate!)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: contentColor(context),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _pickTime,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: kBlue.withValues(alpha: 0.08),
              foregroundColor: contentColor(context),
              side: const BorderSide(color: kBlue, width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.access_time_rounded, color: kBlue, size: 26),
            label: NoSplitText(
              _time == null
                  ? 'Horario flexible (tocar para elegir hora)'
                  : 'Hora general: ${_time!.format(context)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: contentColor(context),
              ),
            ),
          ),
        ),
        if (_time != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() => _time = null),
              icon: const Icon(Icons.clear),
              label: const Text('Usar horario flexible'),
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Agregar paso con su color y hora',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _taskController,
          maxLength: 40,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: 'Ejemplo: Cepillarme los dientes',
            counterText: '',
            prefixIcon: const Icon(Icons.format_list_bulleted),
            suffixIcon: IconButton(
              icon: const Icon(Icons.add_circle, color: kGreen, size: 30),
              onPressed: _addTask,
              tooltip: 'Agregar este paso',
            ),
          ),
          onSubmitted: (_) => _addTask(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Flexible(
              child: OutlinedButton.icon(
                onPressed: _pickStepTime,
                icon: const Icon(Icons.schedule, size: 20),
                label: NoSplitText(
                  _newStepTime == null
                      ? 'Hora opcional'
                      : _newStepTime!.format(context),
                ),
              ),
            ),
            if (_newStepTime != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _newStepTime = null),
                tooltip: 'Quitar hora al paso',
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _stepColors.length; i++)
              ChoiceChip(
                avatar: CircleAvatar(
                  backgroundColor: _stepColors[i],
                  radius: 9,
                ),
                label: Text(_stepColorLabels[i]),
                selected: _newStepColor == _stepColors[i],
                onSelected: (_) =>
                    setState(() => _newStepColor = _stepColors[i]),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_pasos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Agrega los pasos uno por uno.',
              style: TextStyle(fontSize: 16),
            ),
          )
        else
          ..._pasos.asMap().entries.map((entry) {
            final p = entry.value;
            final horaPaso = p.time != null
                ? ' · ${p.time!.format(context)}'
                : '';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: p.color,
                foregroundColor: Colors.white,
                child: Text('${entry.key + 1}'),
              ),
              title: Text(
                '${p.title}$horaPaso',
                style: const TextStyle(fontSize: 18),
              ),
              trailing: IconButton(
                onPressed: () => setState(() => _pasos.removeAt(entry.key)),
                icon: const Icon(Icons.close, color: kRed),
                tooltip: 'Quitar paso',
              ),
            );
          }),
        const SizedBox(height: 16),
        BotonGrande(
          label: widget.initial == null ? 'Guardar rutina' : 'Guardar cambios',
          icon: Icons.check_circle,
          color: kGreen,
          onPressed: _save,
        ),
      ],
    ),
  );
  }
}
