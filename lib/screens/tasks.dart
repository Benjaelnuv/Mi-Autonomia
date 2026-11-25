import 'package:flutter/material.dart';

import '../features/tasks/tasks_controller.dart';
import '../core/mixins.dart';
import '../services/phone_notification_service.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/mi_dia/pantalla_mi_dia.dart';

/// "Mis tareas" abre "Mi día" (Fase B). La clase y su ruta se mantienen
/// para que el Inicio la abra igual que antes.
class PantallaTareas extends StatelessWidget {
  const PantallaTareas({super.key});

  @override
  Widget build(BuildContext context) => const PantallaMiDia();
}

/// Abre la hoja existente para crear una tarea (la usa "Mi día").
Future<void> abrirHojaAgregarTarea(BuildContext context) =>
    showSheet<void>(context, const _HojaAgregarTarea());

class _HojaAgregarTarea extends StatefulWidget {
  const _HojaAgregarTarea();

  @override
  State<_HojaAgregarTarea> createState() => _EstadoHojaAgregarTarea();
}

class _EstadoHojaAgregarTarea extends State<_HojaAgregarTarea>
    with MixinLimpieza<_HojaAgregarTarea> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  PlantillaTarea? _picked;
  late TimeOfDay _time = TimeOfDay(
    hour: (TimeOfDay.now().hour + 1) % 24,
    minute: 0,
  );
  bool _sinHora = false;
  bool _error = false;
  bool _saving = false;

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (t != null) {
      setState(() {
        _time = t;
        _sinHora = false;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final typed = _ctrl.text.trim();
    final title = typed.isNotEmpty ? typed : _picked?.title;
    if (title == null) {
      setState(() => _error = true);
      return;
    }
    _saving = true;
    final TimeOfDay? time = _sinHora ? null : _time;
    final task = ElementoTarea(
      title: title,
      icon: _picked?.icon ?? Icons.star,
      sprite: _picked?.sprite,
      color: _picked?.color ?? kBlue,
      time: time,
    );
    ControladorTareas(appState).add(task);
    // Se cierra la hoja antes de esperar el permiso de notificaciones.
    Navigator.of(context).pop();
    final notificationsScheduled =
        time == null ||
        !PhoneNotificationService.instance.isSupported ||
        (task.notificationId = await PhoneNotificationService.instance
                .scheduleDailyReminder(title: title, time: time)) !=
            null;
    showNotice(
      notificationsScheduled
          ? '¡Tarea agregada! Tú puedes 💪'
          : 'Tarea agregada, pero no se pudo activar la notificación. '
                'Revisa los permisos del teléfono.',
      color: notificationsScheduled ? kGreen : kRed,
      icon: notificationsScheduled ? Icons.thumb_up : Icons.notifications_off,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final w = (MediaQuery.of(context).size.width - 40 - 20) / 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloHoja('¿Qué vas a hacer?'),
        const Text('Elige una:', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in taskTemplates)
              SizedBox(
                width: w,
                child: _FichaPlantilla(
                  template: t,
                  selected: _picked == t,
                  onTap: () => setState(() {
                    _picked = t;
                    _error = false;
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('O escríbela tú:', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrl,
          style: TextStyle(
            fontSize: 20,
            color: isDark ? Colors.white : kInk,
            fontWeight: FontWeight.w600,
          ),
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() => _error = false),
          decoration: InputDecoration(
            hintText: 'Mi tarea...',
            hintStyle: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xFF475569),
            ),
            filled: true,
            fillColor: isDark ? const Color(0xFF1E2638) : const Color(0xFFF1F5F9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: kBlue, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_sinHora)
          OutlinedButton.icon(
            onPressed: _pickTime,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              side: BorderSide(
                color: isDark ? const Color(0xFF60A5FA) : kBlue,
                width: 2,
              ),
              backgroundColor: isDark
                  ? const Color(0xFF1E2638)
                  : kBlue.withValues(alpha: 0.08),
            ),
            icon: Icon(
              Icons.access_time_rounded,
              size: 28,
              color: isDark ? const Color(0xFF60A5FA) : kBlue,
            ),
            label: Text(
              'Hora: ${_time.format(context)} (tocar para cambiar)',
              style: TextStyle(
                fontSize: 18,
                color: isDark ? Colors.white : kInk,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Hacerla cuando quiera (opcional)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Sin hora fija ni recordatorio.',
            style: TextStyle(fontSize: 15),
          ),
          value: _sinHora,
          onChanged: (v) => setState(() => _sinHora = v),
        ),
        if (_error)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Elige una tarea o escríbela 😊',
              style: TextStyle(fontSize: 18, color: kRed),
            ),
          ),
        const SizedBox(height: 16),
        BotonGrande(
          label: 'Listo',
          icon: Icons.check_circle,
          color: kGreen,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _FichaPlantilla extends StatelessWidget {
  const _FichaPlantilla({
    required this.template,
    required this.selected,
    required this.onTap,
  });
  final PlantillaTarea template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bgColor;
    final Color textColor;
    if (selected) {
      bgColor = template.color.withValues(alpha: isDark ? 0.45 : 0.25);
      textColor = isDark ? Colors.white : template.color;
    } else {
      bgColor = isDark ? const Color(0xFF1E2638) : const Color(0xFFF1F5F9);
      textColor = isDark ? Colors.white : kInk;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? (isDark ? Colors.white : template.color)
                  : (isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0)),
              width: selected ? 3 : 1.5,
            ),
          ),
          child: Column(
            children: [
              SpriteDecorativo(template.sprite, size: 44),
              const SizedBox(height: 6),
              Text(
                template.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
