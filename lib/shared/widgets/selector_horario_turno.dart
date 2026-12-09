import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../services/voz/tts_service.dart';
import '../base/base.dart';

/// Turno laboral rápido preconfigurado para elegir en 1 toque (estándar SENADIS).
class PresetTurnoLaboral {
  const PresetTurnoLaboral({
    required this.id,
    required this.nombre,
    required this.icono,
    required this.inicio,
    required this.fin,
  });

  final String id;
  final String nombre;
  final IconData icono;
  final TimeOfDay inicio;
  final TimeOfDay fin;
}

/// Presets cotidianos de jornadas laborales en Chile.
const List<PresetTurnoLaboral> kPresetsTurnoLaboral = [
  PresetTurnoLaboral(
    id: 'manana',
    nombre: 'Mañana',
    icono: Icons.wb_sunny_rounded,
    inicio: TimeOfDay(hour: 9, minute: 0),
    fin: TimeOfDay(hour: 13, minute: 0),
  ),
  PresetTurnoLaboral(
    id: 'tarde',
    nombre: 'Tarde',
    icono: Icons.wb_twilight_rounded,
    inicio: TimeOfDay(hour: 14, minute: 0),
    fin: TimeOfDay(hour: 18, minute: 0),
  ),
  PresetTurnoLaboral(
    id: 'completo',
    nombre: 'Día completo',
    icono: Icons.work_rounded,
    inicio: TimeOfDay(hour: 9, minute: 0),
    fin: TimeOfDay(hour: 18, minute: 0),
  ),
  PresetTurnoLaboral(
    id: 'temprano',
    nombre: 'Temprano',
    icono: Icons.alarm_rounded,
    inicio: TimeOfDay(hour: 8, minute: 0),
    fin: TimeOfDay(hour: 14, minute: 0),
  ),
];

/// Utilidades de tiempo en Lectura Fácil (SENADIS): formato 24h claro, momento
/// del día en palabras y validación de rango horario.
class HorarioTurnoHelper {
  static int aMinutos(TimeOfDay t) => t.hour * 60 + t.minute;

  static TimeOfDay desdeMinutos(int minutos) {
    final acotado = minutos.clamp(0, 23 * 60 + 55);
    return TimeOfDay(hour: acotado ~/ 60, minute: acotado % 60);
  }

  static String formato24h(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String momentoDelDia(TimeOfDay t) {
    if (t.hour < 12) return 'mañana';
    if (t.hour < 20) return 'tarde';
    return 'noche';
  }

  static IconData iconoMomento(TimeOfDay t) {
    if (t.hour < 12) return Icons.wb_sunny_rounded;
    if (t.hour < 20) return Icons.wb_twilight_rounded;
    return Icons.nights_stay_rounded;
  }

  static bool rangoValido(TimeOfDay inicio, TimeOfDay fin) =>
      aMinutos(fin) > aMinutos(inicio);

  /// Devuelve duración legible (ej. `4 horas`, `4 horas y 30 minutos`) o `null`
  /// si el rango es inválido.
  static String? duracionLegible(TimeOfDay inicio, TimeOfDay fin) {
    final diff = aMinutos(fin) - aMinutos(inicio);
    if (diff <= 0) return null;
    final h = diff ~/ 60;
    final m = diff % 60;
    if (h == 0) return '$m minutos';
    final horasTxt = h == 1 ? '1 hora' : '$h horas';
    if (m == 0) return horasTxt;
    return '$horasTxt y $m min';
  }

  static String fraseVoz(TimeOfDay inicio, TimeOfDay fin) {
    final dur = duracionLegible(inicio, fin);
    if (dur == null) {
      return 'Revisa las horas. La hora de salida debe ser después de la entrada.';
    }
    return 'Entras a las ${formato24h(inicio)} de la ${momentoDelDia(inicio)} '
        'y sales a las ${formato24h(fin)} de la ${momentoDelDia(fin)}. '
        'En total trabajas $dur.';
  }
}

/// Selector moderno de horario laboral bajo estándar **SENADIS Chile y WCAG 2.2**:
/// - Presets en 1 toque (Mañana, Tarde, Día completo, Temprano).
/// - Tarjetas digitales 24 h con momento del día (*mañana / tarde / noche*).
/// - Botones táctiles `-30 min` / `+30 min` (sin arrastrar manecillas de reloj).
/// - Ajuste fino digital al tocar la hora (sin reloj analógico confuso).
/// - Resumen de duración + validación clara + lectura en voz alta.
class SelectorHorarioTurnoSenadis extends StatelessWidget {
  const SelectorHorarioTurnoSenadis({
    super.key,
    required this.inicio,
    required this.fin,
    required this.onCambiar,
    this.colorAcento = kGreen,
  });

  final TimeOfDay inicio;
  final TimeOfDay fin;
  final void Function(TimeOfDay nuevoInicio, TimeOfDay nuevoFin) onCambiar;
  final Color colorAcento;

  bool _coincidePreset(PresetTurnoLaboral p) =>
      p.inicio.hour == inicio.hour &&
      p.inicio.minute == inicio.minute &&
      p.fin.hour == fin.hour &&
      p.fin.minute == fin.minute;

  void _ajustar(bool esInicio, int deltaMinutos) {
    HapticFeedback.selectionClick();
    final actual = esInicio ? inicio : fin;
    final nuevo = HorarioTurnoHelper.desdeMinutos(
      HorarioTurnoHelper.aMinutos(actual) + deltaMinutos,
    );
    if (esInicio) {
      onCambiar(nuevo, fin);
    } else {
      onCambiar(inicio, nuevo);
    }
  }

  Future<void> _abrirAjusteDigital(
    BuildContext context, {
    required bool esInicio,
  }) async {
    HapticFeedback.selectionClick();
    final elegida = await mostrarSelectorHoraDigitalSenadis(
      context,
      titulo: esInicio ? 'Hora de entrada' : 'Hora de salida',
      horaInicial: esInicio ? inicio : fin,
      colorAcento: colorAcento,
    );
    if (elegida == null) return;
    if (esInicio) {
      onCambiar(elegida, fin);
    } else {
      onCambiar(inicio, elegida);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final altoContraste = appState.accessibilityHighContrast;
    final valido = HorarioTurnoHelper.rangoValido(inicio, fin);
    final duracion = HorarioTurnoHelper.duracionLegible(inicio, fin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NoSplitText(
          'Horarios rápidos (1 toque)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in kPresetsTurnoLaboral)
              _ChipPresetTurno(
                key: Key('turno_preset_${preset.id}'),
                preset: preset,
                seleccionado: _coincidePreset(preset),
                colorAcento: colorAcento,
                altoContraste: altoContraste,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onCambiar(preset.inicio, preset.fin);
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            final apilar = ResponsiveButtonPair.debeApilar(context, c.maxWidth);
            final tarjetaInicio = _TarjetaHoraTurno(
              key: const Key('turno_tarjeta_inicio'),
              etiqueta: 'Entro',
              hora: inicio,
              iconoAccion: Icons.login_rounded,
              colorAcento: colorAcento,
              altoContraste: altoContraste,
              onMenos: () => _ajustar(true, -30),
              onMas: () => _ajustar(true, 30),
              onTocarHora: () => _abrirAjusteDigital(context, esInicio: true),
            );
            final tarjetaFin = _TarjetaHoraTurno(
              key: const Key('turno_tarjeta_fin'),
              etiqueta: 'Salgo',
              hora: fin,
              iconoAccion: Icons.logout_rounded,
              colorAcento: valido ? colorAcento : kRed,
              altoContraste: altoContraste,
              onMenos: () => _ajustar(false, -30),
              onMas: () => _ajustar(false, 30),
              onTocarHora: () => _abrirAjusteDigital(context, esInicio: false),
            );
            if (apilar) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tarjetaInicio,
                  const SizedBox(height: 10),
                  tarjetaFin,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tarjetaInicio),
                const SizedBox(width: 10),
                Expanded(child: tarjetaFin),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          key: const Key('turno_resumen_horario'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: valido
                ? colorAcento.withValues(alpha: isDark ? 0.22 : 0.12)
                : kRed.withValues(alpha: isDark ? 0.25 : 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: altoContraste
                  ? contentColor(context)
                  : (valido ? colorAcento : kRed),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                valido ? Icons.schedule_rounded : Icons.error_outline_rounded,
                color: valido ? colorAcento : kRed,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoSplitText(
                      valido
                          ? 'Duración: $duracion'
                          : 'Revisa las horas del turno',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: valido ? contentColor(context) : kRed,
                      ),
                    ),
                    NoSplitText(
                      valido
                          ? 'De ${HorarioTurnoHelper.formato24h(inicio)} (${HorarioTurnoHelper.momentoDelDia(inicio)}) a ${HorarioTurnoHelper.formato24h(fin)} (${HorarioTurnoHelper.momentoDelDia(fin)})'
                          : 'La hora de salida debe ser después de la hora de entrada.',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('turno_escuchar_horario'),
                tooltip: 'Escuchar horario',
                icon: Icon(
                  Icons.volume_up_rounded,
                  color: valido ? colorAcento : kRed,
                  size: 26,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  TtsService.instancia.hablar(
                    HorarioTurnoHelper.fraseVoz(inicio, fin),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChipPresetTurno extends StatelessWidget {
  const _ChipPresetTurno({
    super.key,
    required this.preset,
    required this.seleccionado,
    required this.colorAcento,
    required this.altoContraste,
    required this.onTap,
  });

  final PresetTurnoLaboral preset;
  final bool seleccionado;
  final Color colorAcento;
  final bool altoContraste;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rango =
        '${HorarioTurnoHelper.formato24h(preset.inicio)}–${HorarioTurnoHelper.formato24h(preset.fin)}';
    return Semantics(
      button: true,
      selected: seleccionado,
      label: '${preset.nombre}, de $rango',
      child: Material(
        color: seleccionado
            ? colorAcento
            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: seleccionado
                ? (altoContraste ? Colors.white : colorAcento)
                : (altoContraste
                      ? contentColor(context)
                      : Theme.of(context).colorScheme.outlineVariant),
            width: seleccionado || altoContraste ? 2 : 1.2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    preset.icono,
                    size: 20,
                    color: seleccionado ? Colors.white : colorAcento,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: NoSplitText(
                      '${preset.nombre} · $rango',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: seleccionado
                            ? Colors.white
                            : contentColor(context),
                      ),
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

class _TarjetaHoraTurno extends StatelessWidget {
  const _TarjetaHoraTurno({
    super.key,
    required this.etiqueta,
    required this.hora,
    required this.iconoAccion,
    required this.colorAcento,
    required this.altoContraste,
    required this.onMenos,
    required this.onMas,
    required this.onTocarHora,
  });

  final String etiqueta;
  final TimeOfDay hora;
  final IconData iconoAccion;
  final Color colorAcento;
  final bool altoContraste;
  final VoidCallback onMenos;
  final VoidCallback onMas;
  final VoidCallback onTocarHora;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textoHora = HorarioTurnoHelper.formato24h(hora);
    final momento = HorarioTurnoHelper.momentoDelDia(hora);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: altoContraste ? contentColor(context) : colorAcento,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(iconoAccion, size: 22, color: colorAcento),
              const SizedBox(width: 6),
              Expanded(
                child: NoSplitText(
                  etiqueta,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Icon(
                HorarioTurnoHelper.iconoMomento(hora),
                size: 18,
                color: colorAcento,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            label: '$etiqueta a las $textoHora de la $momento. Toca para cambiar',
            child: InkWell(
              key: Key('turno_tocar_$etiqueta'),
              borderRadius: BorderRadius.circular(14),
              onTap: onTocarHora,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                decoration: BoxDecoration(
                  color: colorAcento.withValues(alpha: isDark ? 0.22 : 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      textoHora,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        letterSpacing: 1.0,
                      ),
                    ),
                    NoSplitText(
                      'en la $momento',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFFCBD5E1)
                            : const Color(0xFF334155),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: Key('turno_menos_$etiqueta'),
                  onPressed: onMenos,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    '-30m',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: Key('turno_mas_$etiqueta'),
                  onPressed: onMas,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    '+30m',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hoja modal moderna de ajuste digital de hora (sin reloj analógico de arrastre).
/// Permite ajustar hora con botones grandes `-` / `+` y elegir minutos (`00`, `15`, `30`, `45`).
Future<TimeOfDay?> mostrarSelectorHoraDigitalSenadis(
  BuildContext context, {
  required String titulo,
  required TimeOfDay horaInicial,
  Color colorAcento = kGreen,
}) {
  var hora = horaInicial.hour;
  var minuto = horaInicial.minute;

  return showDialog<TimeOfDay>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final actual = TimeOfDay(hour: hora, minute: minuto);
        final texto = HorarioTurnoHelper.formato24h(actual);
        final momento = HorarioTurnoHelper.momentoDelDia(actual);

        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 16,
          ),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: NoSplitText(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 12,
                  ),
                  decoration: BoxDecoration(
                    color: colorAcento.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colorAcento, width: 2),
                  ),
                  child: Row(
                    children: [
                      if (MediaQuery.textScalerOf(context).scale(1) < 1.35)
                        const SizedBox(width: 40),
                      Expanded(
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                texto,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            NoSplitText(
                              'En la $momento',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('digital_hora_escuchar'),
                        tooltip: 'Escuchar hora',
                        icon: Icon(
                          Icons.volume_up_rounded,
                          color: colorAcento,
                          size: 26,
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          TtsService.instancia.hablar(
                            'Las $texto de la $momento.',
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const NoSplitText(
                  'Cambiar hora:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('digital_hora_menos'),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => hora = (hora - 1 + 24) % 24);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(52, 52),
                        ),
                        icon: const Icon(Icons.remove_rounded),
                        label: const Text(
                          '1 h',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('digital_hora_mas'),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => hora = (hora + 1) % 24);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: colorAcento,
                          minimumSize: const Size(52, 52),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text(
                          '1 h',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const NoSplitText(
                  'Minutos:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final m in const [0, 10, 15, 20, 30, 45])
                      ChoiceChip(
                        key: Key('digital_min_$m'),
                        label: Text(
                          ':${m.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        selected: minuto == m,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setModalState(() => minuto = m);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('digital_min_menos_5'),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => minuto = (minuto - 5 + 60) % 60);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const Text(
                          '-5 min',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('digital_min_mas_5'),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() => minuto = (minuto + 5) % 60);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const Text(
                          '+5 min',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar', style: TextStyle(fontSize: 17)),
            ),
            FilledButton.icon(
              key: const Key('digital_hora_confirmar'),
              onPressed: () => Navigator.of(ctx).pop(actual),
              style: FilledButton.styleFrom(
                backgroundColor: colorAcento,
                minimumSize: const Size(110, 48),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text(
                'Listo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    ),
  );
}
