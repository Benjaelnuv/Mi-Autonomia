import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../base/base.dart';
import 'selector_horario_turno.dart';

/// Editor modular del turno laboral semanal en "Mi perfil".
///
/// Soporta tanto un mismo horario para todos los días laborales como
/// horarios distintos por día de la semana (por ejemplo, martes 08:00–14:30 y
/// jueves 13:10–17:30) con botones grandes bajo estándar SENADIS / WCAG 2.2.
class EditorTurnoSemanal extends StatefulWidget {
  const EditorTurnoSemanal({
    super.key,
    required this.shift,
    required this.alCambiar,
    this.colorAcento = kGreen,
  });

  final TurnoLaboral shift;
  final VoidCallback alCambiar;
  final Color colorAcento;

  @override
  State<EditorTurnoSemanal> createState() => _EstadoEditorTurnoSemanal();
}

class _EstadoEditorTurnoSemanal extends State<EditorTurnoSemanal> {
  static const _diasCortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  static const _diasCompletos = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  late bool _porDia =
      widget.shift.tieneHorariosDistintos ||
      widget.shift.horariosPorDia.isNotEmpty;
  late int _diaEditando = _primerDiaValido(widget.shift);

  @override
  void didUpdateWidget(covariant EditorTurnoSemanal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.shift.weekdays.contains(_diaEditando)) {
      _diaEditando = _primerDiaValido(widget.shift);
    }
  }

  static int _primerDiaValido(TurnoLaboral shift) {
    if (shift.weekdays.isEmpty) return DateTime.monday;
    final ordenados = shift.weekdays.toList()..sort();
    return ordenados.first;
  }

  TimeOfDay get _inicioBase =>
      widget.shift.start ?? const TimeOfDay(hour: 9, minute: 0);

  TimeOfDay get _finBase =>
      widget.shift.end ?? const TimeOfDay(hour: 13, minute: 0);

  void _asegurarHorariosPorDiaInicializados() {
    for (final d in widget.shift.weekdays) {
      widget.shift.horariosPorDia.putIfAbsent(
        d,
        () => HorarioDiaTurno(inicio: _inicioBase, fin: _finBase),
      );
    }
    widget.shift.horariosPorDia.removeWhere(
      (k, _) => !widget.shift.weekdays.contains(k),
    );
    if (widget.shift.weekdays.isNotEmpty &&
        !widget.shift.weekdays.contains(_diaEditando)) {
      _diaEditando = _primerDiaValido(widget.shift);
    }
  }

  void _alternarModoPorDia(bool activo) {
    HapticFeedback.selectionClick();
    setState(() {
      final actual = widget.shift.horarioParaDia(_diaEditando);
      _porDia = activo;
      if (activo) {
        _asegurarHorariosPorDiaInicializados();
      } else {
        if (actual != null) {
          widget.shift.start = actual.inicio;
          widget.shift.end = actual.fin;
        }
        widget.shift.horariosPorDia.clear();
      }
    });
    widget.alCambiar();
  }

  void _alternarDia(int day, bool activo) {
    HapticFeedback.selectionClick();
    setState(() {
      if (activo) {
        widget.shift.weekdays.add(day);
        if (_porDia) {
          widget.shift.horariosPorDia.putIfAbsent(
            day,
            () => HorarioDiaTurno(inicio: _inicioBase, fin: _finBase),
          );
          _diaEditando = day;
        }
      } else {
        widget.shift.weekdays.remove(day);
        widget.shift.horariosPorDia.remove(day);
        if (_diaEditando == day) {
          _diaEditando = _primerDiaValido(widget.shift);
        }
      }
    });
    widget.alCambiar();
  }

  void _aplicarLunesAViernes() {
    HapticFeedback.selectionClick();
    setState(() {
      widget.shift.weekdays
        ..clear()
        ..addAll(const [1, 2, 3, 4, 5]);
      if (_porDia) _asegurarHorariosPorDiaInicializados();
    });
    widget.alCambiar();
  }

  void _copiarHorarioAOtrosDias() {
    final actual = widget.shift.horarioParaDia(_diaEditando);
    if (actual == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      for (final d in widget.shift.weekdays) {
        widget.shift.horariosPorDia[d] = actual.copiar();
      }
      widget.shift.start = actual.inicio;
      widget.shift.end = actual.fin;
    });
    widget.alCambiar();
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift;
    final diasOrdenados = shift.weekdays.toList()..sort();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inicioMostrado = _porDia && diasOrdenados.isNotEmpty
        ? (shift.inicioParaDia(_diaEditando) ?? _inicioBase)
        : _inicioBase;
    final finMostrado = _porDia && diasOrdenados.isNotEmpty
        ? (shift.finParaDia(_diaEditando) ?? _finBase)
        : _finBase;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const NoSplitText(
                '¿Qué días trabajas?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: _aplicarLunesAViernes,
                child: const Text(
                  'Lun a Vie',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  key: Key('turno_weekday_$day'),
                  label: Text(
                    _diasCortos[day - 1],
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  tooltip: weekdayNames[day - 1],
                  selected: shift.weekdays.contains(day),
                  selectedColor: widget.colorAcento.withValues(alpha: 0.28),
                  onSelected: (on) => _alternarDia(day, on),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: _porDia
                    ? widget.colorAcento
                    : Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              key: const Key('turno_modo_por_dia'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: const NoSplitText(
                'Cada día tiene su propio horario',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              subtitle: const NoSplitText(
                'Actívalo si entras o sales a horas distintas según el día.',
                style: TextStyle(fontSize: 14),
              ),
              value: _porDia,
              onChanged: _alternarModoPorDia,
            ),
          ),
          if (_porDia && diasOrdenados.isNotEmpty) ...[
            const SizedBox(height: 12),
            const NoSplitText(
              'Elige el día para ajustar su hora:',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in diasOrdenados)
                  Builder(
                    builder: (context) {
                      final hi = shift.inicioParaDia(d) ?? _inicioBase;
                      final hf = shift.finParaDia(d) ?? _finBase;
                      final activo = _diaEditando == d;
                      return Semantics(
                        button: true,
                        selected: activo,
                        label:
                            '${_diasCompletos[d - 1]}, '
                            '${HorarioTurnoHelper.formato24h(hi)} a '
                            '${HorarioTurnoHelper.formato24h(hf)}',
                        child: InkWell(
                          key: Key('turno_dia_chip_$d'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _diaEditando = d);
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 92,
                              minHeight: 48,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: activo
                                  ? widget.colorAcento
                                  : (isDark
                                        ? const Color(0xFF1E293B)
                                        : Colors.white),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: activo
                                    ? widget.colorAcento
                                    : Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                                width: activo ? 2 : 1.2,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _diasCortos[d - 1],
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: activo
                                        ? Colors.white
                                        : contentColor(context),
                                  ),
                                ),
                                Text(
                                  '${HorarioTurnoHelper.formato24h(hi)}–'
                                  '${HorarioTurnoHelper.formato24h(hf)}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: activo
                                        ? Colors.white
                                        : contentColor(
                                            context,
                                          ).withValues(alpha: 0.82),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: widget.colorAcento.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_calendar_rounded,
                        color: widget.colorAcento,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: NoSplitText(
                          'Horario del ${_diasCompletos[_diaEditando - 1]}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: widget.colorAcento,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (diasOrdenados.length > 1)
                    TextButton(
                      onPressed: _copiarHorarioAOtrosDias,
                      child: const Text(
                        'Copiar a todos',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else if (_porDia && diasOrdenados.isEmpty) ...[
            const SizedBox(height: 10),
            const NoSplitText(
              'Elige arriba al menos un día para ponerle su horario.',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 14),
          SelectorHorarioTurnoSenadis(
            inicio: inicioMostrado,
            fin: finMostrado,
            colorAcento: widget.colorAcento,
            onCambiar: (nuevoInicio, nuevoFin) {
              setState(() {
                if (_porDia && diasOrdenados.isNotEmpty) {
                  _asegurarHorariosPorDiaInicializados();
                  shift.horariosPorDia[_diaEditando] = HorarioDiaTurno(
                    inicio: nuevoInicio,
                    fin: nuevoFin,
                  );
                  if (_diaEditando == diasOrdenados.first ||
                      shift.start == null ||
                      shift.end == null) {
                    shift.start = nuevoInicio;
                    shift.end = nuevoFin;
                  }
                } else {
                  shift.start = nuevoInicio;
                  shift.end = nuevoFin;
                }
              });
              widget.alCambiar();
            },
          ),
        ],
      ),
    );
  }
}
