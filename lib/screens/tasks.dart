import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/mi_dia/pantalla_mi_dia.dart';
import '../features/tasks/parser_voz_tarea.dart';
import '../features/tasks/tasks_controller.dart';
import '../services/phone_notification_service.dart';
import '../services/sonidos_notificacion.dart';
import '../services/voz/stt_service.dart';
import '../services/voz/tts_service.dart';
import '../shared/base/base.dart';
import '../shared/widgets/barra_dictado_voz.dart';
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/selector_horario_turno.dart';

/// "Mis tareas" abre "Mi día" (Fase B). La clase y su ruta se mantienen
/// para que el Inicio la abra igual que antes.
class PantallaTareas extends StatelessWidget {
  const PantallaTareas({super.key});

  @override
  Widget build(BuildContext context) => const PantallaMiDia();
}

/// Abre la hoja accesible para crear una tarea por medio no verbal (dibujos),
/// por voz (reutilizando [SttService] del asistente) o escribiendo.
///
/// Si [fecha] corresponde a un día distinto de hoy, la guarda con su fecha
/// exacta para que aparezca en ese día (tanto en Mi día como en Mi calendario).
Future<void> abrirHojaAgregarTarea(
  BuildContext context, {
  DateTime? fecha,
  SttService? stt,
}) => showSheet<void>(context, _HojaAgregarTarea(fecha: fecha, stt: stt));

enum _ModoIngresoTarea { dibujos, voz, escribir }

class _MomentoRapido {
  const _MomentoRapido(this.etiqueta, this.icono, this.hora);

  final String etiqueta;
  final IconData icono;
  final TimeOfDay hora;
}

const _momentosRapidos = [
  _MomentoRapido('Mañana 09:00', Icons.wb_sunny_rounded, TimeOfDay(hour: 9, minute: 0)),
  _MomentoRapido('Mediodía 13:00', Icons.lunch_dining_rounded, TimeOfDay(hour: 13, minute: 0)),
  _MomentoRapido('Tarde 17:00', Icons.wb_twilight_rounded, TimeOfDay(hour: 17, minute: 0)),
  _MomentoRapido('Noche 20:00', Icons.nights_stay_rounded, TimeOfDay(hour: 20, minute: 0)),
];

class _HojaAgregarTarea extends StatefulWidget {
  const _HojaAgregarTarea({this.fecha, this.stt});

  final DateTime? fecha;
  final SttService? stt;

  @override
  State<_HojaAgregarTarea> createState() => _EstadoHojaAgregarTarea();
}

class _EstadoHojaAgregarTarea extends State<_HojaAgregarTarea>
    with MixinLimpieza<_HojaAgregarTarea> {
  late final _ctrl = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );

  _ModoIngresoTarea _modo = _ModoIngresoTarea.dibujos;
  CategoriaPlantillaTarea? _categoria;
  PlantillaTarea? _picked;
  bool _horaDetectadaPorVoz = false;
  TipoSonidoNotificacion? _sonidoManual;

  TipoSonidoNotificacion get _sonidoEfectivo {
    if (_sonidoManual != null) return _sonidoManual!;
    final titulo = _ctrl.text.trim().isNotEmpty
        ? _ctrl.text.trim()
        : (_picked?.title ?? '');
    return inferirSonidoNotificacion(
      titulo,
      categoria: _categoria?.name,
    );
  }

  DateTime get _diaObjetivo {
    final base = widget.fecha ?? DateTime.now();
    return DateTime(base.year, base.month, base.day);
  }

  bool get _esHoy {
    final now = DateTime.now();
    final hoy = DateTime(now.year, now.month, now.day);
    return _diaObjetivo == hoy;
  }

  late TimeOfDay _time = _esHoy
      ? TimeOfDay(hour: (TimeOfDay.now().hour + 1) % 24, minute: 0)
      : const TimeOfDay(hour: 9, minute: 0);
  bool _sinHora = false;
  bool _error = false;
  bool _saving = false;

  void _elegirPlantilla(PlantillaTarea t) {
    HapticFeedback.selectionClick();
    setState(() {
      _picked = t;
      _error = false;
      _horaDetectadaPorVoz = false;
    });
    if (appState.accessibilityAutoRead) {
      unawaited(_leerSuave(t.title));
    }
  }

  Future<void> _leerSuave(String texto) async {
    try {
      await TtsService.instancia.hablar(texto);
    } catch (_) {
      // Sin TTS disponible en entorno de pruebas o sin motor.
    }
  }

  void _aplicarTextoVoz(String texto) {
    final resultado = extraerTareaYHoraDeVoz(texto);
    if (resultado.titulo.isEmpty) return;
    _ctrl.value = TextEditingValue(
      text: resultado.titulo,
      selection: TextSelection.collapsed(offset: resultado.titulo.length),
    );
    setState(() {
      _error = false;
      if (resultado.hora != null) {
        _time = resultado.hora!;
        _sinHora = false;
        _horaDetectadaPorVoz = true;
      } else {
        _horaDetectadaPorVoz = false;
      }
    });
  }

  Future<void> _pickTime() async {
    final t = await mostrarSelectorHoraDigitalSenadis(
      context,
      titulo: 'Hora de la tarea',
      horaInicial: _time,
      colorAcento: kBlue,
    );
    if (t != null) {
      setState(() {
        _time = t;
        _sinHora = false;
        _horaDetectadaPorVoz = false;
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
    final dia = _diaObjetivo;
    final esHoy = _esHoy;
    final sonidoElegido = _sonidoEfectivo;

    // Se cierra la hoja antes de esperar permisos o persistencia.
    unawaited(detenerVistaPreviaSonido());
    Navigator.of(context).pop();

    if (!esHoy) {
      final evento = await appState.addCalendarEvent(title, dia, time: time);
      final notificationsScheduled =
          time == null ||
          !PhoneNotificationService.instance.isSupported ||
          await PhoneNotificationService.instance.scheduleCalendarEvents(
            [evento],
            sonido: sonidoElegido,
          );
      if (evento.notificationId != null) {
        await appState.saveLocalEvent(evento);
      }
      final nombreDia =
          '${weekdayNames[dia.weekday - 1]} ${dia.day} de ${monthNames[dia.month - 1]}';
      showNotice(
        notificationsScheduled
            ? '¡Guardado para el $nombreDia!'
            : 'Guardado para el $nombreDia, pero no se pudo activar la notificación.',
        color: notificationsScheduled ? kGreen : kRed,
        icon: notificationsScheduled
            ? Icons.event_available_rounded
            : Icons.notifications_off,
      );
      return;
    }

    final task = ElementoTarea(
      title: title,
      icon: _picked?.icon ?? Icons.star,
      sprite: _picked?.sprite,
      color: _picked?.color ?? kBlue,
      time: time,
      fecha: dia,
    );
    ControladorTareas(appState).add(task);
    final ahora = DateTime.now();
    final horaPendienteHoy =
        time != null &&
        DateTime(
          dia.year,
          dia.month,
          dia.day,
          time.hour,
          time.minute,
        ).isAfter(ahora);
    final notificationsScheduled =
        !horaPendienteHoy ||
        !PhoneNotificationService.instance.isSupported ||
        (task.notificationId = await PhoneNotificationService.instance
                .scheduleTaskReminder(
                  title: title,
                  fecha: dia,
                  time: time,
                  sonido: sonidoElegido,
                )) !=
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

  List<PlantillaTarea> get _plantillasFiltradas => _categoria == null
      ? taskTemplates
      : taskTemplates.where((t) => t.categoria == _categoria).toList();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plantillas = _plantillasFiltradas;
    final resumenElegido = _ctrl.text.trim().isNotEmpty
        ? _ctrl.text.trim()
        : _picked?.title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('¿Qué vas a hacer?'),
        if (!_esHoy) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: kBlue.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppTokens.radio),
              border: Border.all(color: kBlue, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_rounded, color: kBlue, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: NoSplitText(
                    'Para el ${weekdayNames[_diaObjetivo.weekday - 1]} ${_diaObjetivo.day} de ${monthNames[_diaObjetivo.month - 1]}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const NoSplitText(
          'Elige cómo quieres agregar tu tarea:',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ChipModoTarea(
              key: const Key('tarea_modo_dibujos'),
              etiqueta: 'Con dibujos',
              icono: Icons.grid_view_rounded,
              activo: _modo == _ModoIngresoTarea.dibujos,
              color: AppTokens.azul,
              onTap: () => setState(() => _modo = _ModoIngresoTarea.dibujos),
            ),
            _ChipModoTarea(
              key: const Key('tarea_modo_voz'),
              etiqueta: 'Por voz',
              icono: Icons.mic_rounded,
              activo: _modo == _ModoIngresoTarea.voz,
              color: AppTokens.verde,
              onTap: () => setState(() => _modo = _ModoIngresoTarea.voz),
            ),
            _ChipModoTarea(
              key: const Key('tarea_modo_escribir'),
              etiqueta: 'Escribir',
              icono: Icons.edit_rounded,
              activo: _modo == _ModoIngresoTarea.escribir,
              color: AppTokens.morado,
              onTap: () => setState(() => _modo = _ModoIngresoTarea.escribir),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_modo == _ModoIngresoTarea.dibujos) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const Key('tarea_cat_todas'),
                label: const Text('Todas'),
                selected: _categoria == null,
                onSelected: (_) => setState(() => _categoria = null),
              ),
              for (final cat in CategoriaPlantillaTarea.values)
                ChoiceChip(
                  key: Key('tarea_cat_${cat.name}'),
                  avatar: Icon(cat.icono, size: 18, color: cat.color),
                  label: Text(cat.titulo),
                  selected: _categoria == cat,
                  onSelected: (_) => setState(() => _categoria = cat),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final escala = MediaQuery.textScalerOf(context).scale(1);
              final cols = (constraints.maxWidth < 340 || escala > 1.35) ? 2 : 3;
              final itemW = (constraints.maxWidth - (cols - 1) * 10) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in plantillas)
                    SizedBox(
                      width: itemW,
                      child: _FichaPlantilla(
                        template: t,
                        selected: _picked == t,
                        onTap: () => _elegirPlantilla(t),
                      ),
                    ),
                ],
              );
            },
          ),
        ] else if (_modo == _ModoIngresoTarea.voz) ...[
          BarraDictadoVoz(
            stt: widget.stt,
            etiqueta: 'Tocar y decir mi tarea',
            ayuda:
                'Ejemplo: “Comprar pan a las 10:30” o “Tomar remedios a las 8”.',
            colorAcento: AppTokens.verde,
            alReconocer: _aplicarTextoVoz,
          ),
          const SizedBox(height: 12),
          _CampoTextoTarea(
            controller: _ctrl,
            isDark: isDark,
            hint: 'Aquí aparecerá lo que digas…',
            onChanged: (_) => setState(() {
              _error = false;
              _horaDetectadaPorVoz = false;
            }),
          ),
        ] else ...[
          _CampoTextoTarea(
            controller: _ctrl,
            isDark: isDark,
            hint: 'Mi tarea...',
            onChanged: (_) => setState(() => _error = false),
          ),
          const SizedBox(height: 10),
          BarraDictadoVoz(
            stt: widget.stt,
            etiqueta: 'También puedo dictarla por voz',
            ayuda: 'Opcional: dicta y edita el texto si quieres.',
            colorAcento: AppTokens.azul,
            alReconocer: _aplicarTextoVoz,
          ),
        ],
        if (resumenElegido != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('tarea_resumen_elegido'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTokens.verde.withValues(alpha: isDark ? 0.22 : 0.10),
              borderRadius: BorderRadius.circular(AppTokens.radio),
              border: Border.all(color: AppTokens.verde, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppTokens.verde,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NoSplitText(
                    _horaDetectadaPorVoz
                        ? 'Tarea: $resumenElegido · Hora ${_time.format(context)}'
                        : 'Tarea elegida: $resumenElegido',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Escuchar tarea',
                  onPressed: () => _leerSuave(resumenElegido),
                  icon: const Icon(Icons.volume_up_rounded),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (!_sinHora) ...[
          const NoSplitText(
            'Elige un momento rápido o cambia la hora:',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in _momentosRapidos)
                ChoiceChip(
                  key: Key('tarea_hora_${m.hora.hour}'),
                  avatar: Icon(m.icono, size: 18),
                  label: Text(m.etiqueta),
                  selected: _time.hour == m.hora.hour && _time.minute == m.hora.minute,
                  onSelected: (_) => setState(() {
                    _time = m.hora;
                    _sinHora = false;
                    _horaDetectadaPorVoz = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          BotonArmonioso(
            texto: 'Hora: ${_time.format(context)} (cambiar)',
            icono: Icons.access_time_rounded,
            color: AppTokens.azul,
            variante: VarianteBoton.tonal,
            alTocar: _pickTime,
          ),
          const SizedBox(height: 12),
          _SelectorSonidoNotificacion(
            sonido: _sonidoEfectivo,
            onElegir: (s) {
              HapticFeedback.selectionClick();
              setState(() => _sonidoManual = s);
              unawaited(reproducirVistaPreviaSonido(s));
            },
            onProbar: () {
              HapticFeedback.selectionClick();
              unawaited(reproducirVistaPreviaSonido(_sonidoEfectivo));
            },
          ),
        ],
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
            child: NoSplitText(
              'Elige un dibujo, dicta por voz o escribe tu tarea 😊',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: kRed,
              ),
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

class _ChipModoTarea extends StatelessWidget {
  const _ChipModoTarea({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.activo,
    required this.color,
    required this.onTap,
  });

  final String etiqueta;
  final IconData icono;
  final bool activo;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final fondo = activo
        ? color
        : (esOscuro ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9));
    final texto = activo ? AppTokens.textoSobre(color) : contentColor(context);
    return Semantics(
      button: true,
      selected: activo,
      child: Material(
        color: fondo,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          side: BorderSide(
            color: activo ? color : const Color(0xFF94A3B8),
            width: activo ? 2.5 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTokens.toqueMinimo),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icono, size: 22, color: activo ? texto : color),
                  const SizedBox(width: 8),
                  NoSplitText(
                    etiqueta,
                    style: TextStyle(
                      fontSize: 17,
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

class _CampoTextoTarea extends StatelessWidget {
  const _CampoTextoTarea({
    required this.controller,
    required this.isDark,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool isDark;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      style: TextStyle(
        fontSize: 20,
        color: isDark ? Colors.white : kInk,
        fontWeight: FontWeight.w600,
      ),
      textCapitalization: TextCapitalization.sentences,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: isDark ? Colors.white70 : const Color(0xFF475569),
        ),
        suffixIcon: BotonDictadoInput(
          controller: controller,
          onDictado: onChanged,
        ),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E2638) : const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          borderSide: BorderSide(
            color: isDark ? const Color(0xFF2D3748) : const Color(0xFFE2E8F0),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radioBoton),
          borderSide: const BorderSide(color: kBlue, width: 2),
        ),
      ),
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
        borderRadius: BorderRadius.circular(AppTokens.radioBoton),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppTokens.radioBoton),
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

class _SelectorSonidoNotificacion extends StatelessWidget {
  const _SelectorSonidoNotificacion({
    required this.sonido,
    required this.onElegir,
    required this.onProbar,
  });

  final TipoSonidoNotificacion sonido;
  final ValueChanged<TipoSonidoNotificacion> onElegir;
  final VoidCallback onProbar;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('selector_sonido_notificacion'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2638) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppTokens.radio),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_rounded, color: kBlue),
              const SizedBox(width: 8),
              const Expanded(
                child: NoSplitText(
                  'Sonido del aviso',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.filledTonal(
                key: const Key('boton_probar_sonido'),
                tooltip: 'Probar sonido elegido',
                onPressed: onProbar,
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            sonido.descripcion,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tipo in TipoSonidoNotificacion.values)
                ChoiceChip(
                  key: Key('sonido_chip_${tipo.clave}'),
                  avatar: Icon(tipo.icono, size: 18),
                  label: Text(tipo.etiqueta),
                  selected: sonido == tipo,
                  onSelected: (_) => onElegir(tipo),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
