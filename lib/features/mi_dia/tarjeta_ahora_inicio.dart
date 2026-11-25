import 'package:flutter/material.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../screens/tasks.dart';
import 'adaptivo.dart';
import 'mi_dia_logica.dart';

/// Tarjeta opcional "Ahora" en el Inicio. Está apagada: el cliente decide
/// después si se muestra. Para mostrarla, cambia esta constante a `true`.
const bool kMostrarAhoraEnInicio = false;

/// Muestra el ítem urgente de hoy (si hay) y abre "Mi día" al tocarla.
class TarjetaAhoraInicio extends StatelessWidget {
  const TarjetaAhoraInicio({super.key});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final items = itemsDelDia(
      dia: DateTime(ahora.year, ahora.month, ahora.day),
      ahora: ahora,
      tareas: appState.tasks,
      rutinas: appState.routines,
      eventos: appState.calendarEvents,
    );
    final urgente = elegirUrgente(items, ahora);
    if (urgente == null) return const SizedBox.shrink();
    final atrasado = estadoDe(urgente, ahora) == EstadoItem.atrasado;
    final oscura = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: 'Ahora: ${urgente.titulo}, ${textoPildora(urgente, ahora)}. '
          'Abrir Mi día',
      excludeSemantics: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: atrasado ? const Color(0xFFDC2626) : kYellow,
            width: 2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PantallaTareas()),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: altoMinimoTactil(context, principal: true),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    atrasado
                        ? Icons.warning_amber_rounded
                        : Icons.schedule_rounded,
                    size: 30,
                    color: atrasado
                        ? (oscura
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFB91C1C))
                        : (oscura
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFF854D0E)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${urgente.titulo} · ${textoPildora(urgente, ahora)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: contentColor(context),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 28,
                    color: contentColor(context),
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
