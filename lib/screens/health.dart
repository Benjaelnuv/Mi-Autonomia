import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pedometer/pedometer.dart';

import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/salud/tarjeta_remedios.dart';
import '../services/pasos_service.dart';
import '../services/voz/tts_service.dart';
import '../shared/widgets/barra_agua_ondulante.dart';
import '../shared/widgets/celebracion_logro.dart';
import 'cycle.dart';
import '../shared/base/base.dart';

part 'health_widgets.dart';

enum _SeccionSalud { alimentacion, remedios, actividadSueno }

/// Modo salud renovado en secciones claras de baja carga cognitiva:
///   1. Agua y comidas
///   2. Pasos y sueño (sensor integrado del teléfono)
///   3. Acceso directo a Mi ciclo (si corresponde)
class PantallaSalud extends StatefulWidget {
  const PantallaSalud({super.key});

  /// Sugiere la comida según la hora (se puede cambiar en la hoja).
  static int _slotPorHora() => slotComidaPorHora(DateTime.now());

  /// Último PIN correcto en este módulo: evita pedirlo dos veces seguidas
  /// (al entrar a "Mi salud" y luego al ciclo).
  static DateTime? _ultimoPinCorrecto;

  static bool get _pinRecienIngresado {
    final ultimo = _ultimoPinCorrecto;
    return ultimo != null &&
        DateTime.now().difference(ultimo) < const Duration(minutes: 5);
  }

  /// Parte 5.4: si en "Mi perfil" se activó "Pedir PIN para Mi salud",
  /// se pide antes de abrir el módulo. Devuelve `true` si se puede entrar.
  static Future<bool> verificarAcceso(BuildContext context) async {
    if (!appState.saludProtegidaConPin || _pinRecienIngresado) return true;
    return pedirPinPrivado(
      context,
      titulo: 'Mi salud',
      mensaje:
          'Ingresa tu clave PIN de 4 números para ver tu información de salud.',
    );
  }

  static Future<void> _add(BuildContext context, int slot) =>
      showSheet<void>(context, _HojaAgregarComida(slot: slot));

  static Future<void> _remove(BuildContext context, Comida m) async {
    if (await confirm(context, '¿Borrar esta comida?')) {
      appState.removeMeal(m);
    }
  }

  static Future<bool> pedirPinCiclo(BuildContext context) {
    if (_pinRecienIngresado) return Future.value(true);
    return pedirPinPrivado(
      context,
      titulo: 'Ciclo menstrual',
      mensaje: 'Ingresa tu clave PIN de 4 números para ver tu ciclo privado.',
    );
  }

  /// Diálogo de PIN para datos íntimos. Respeta el bloqueo de 60 segundos
  /// tras 5 intentos fallidos (Regla de Oro 4), igual que la pantalla de
  /// bloqueo.
  static Future<bool> pedirPinPrivado(
    BuildContext context, {
    required String titulo,
    required String mensaje,
  }) async {
    final pinCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final bloqueado = appState.pinLockedOut;
            void verificar() {
              // Campo vacío (por ejemplo al terminar la espera): solo refresca.
              if (pinCtrl.text.trim().isEmpty) {
                setDialogState(() => error = null);
                return;
              }
              if (appState.pinLockedOut) {
                HapticFeedback.heavyImpact();
                setDialogState(() {});
                return;
              }
              if (pinCtrl.text.trim() == appState.pin) {
                HapticFeedback.mediumImpact();
                appState.resetPinFailures();
                _ultimoPinCorrecto = DateTime.now();
                Navigator.of(ctx).pop(true);
              } else {
                HapticFeedback.heavyImpact();
                appState.recordPinFailure();
                pinCtrl.clear();
                setDialogState(() {
                  error = appState.pinLockedOut
                      ? 'Muchos intentos. Espera '
                            '${appState.pinLockoutSecondsRemaining} segundos.'
                      : 'PIN incorrecto';
                });
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  const Icon(Icons.lock_rounded, color: kRed, size: 28),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      titulo,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(mensaje, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: pinCtrl,
                      enabled: !bloqueado,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      obscureText: true,
                      textAlign: TextAlign.center,
                      autofocus: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 28,
                        letterSpacing: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '••••',
                        errorText: bloqueado
                            ? 'Muchos intentos. Espera '
                                  '${appState.pinLockoutSecondsRemaining} '
                                  'segundos.'
                            : error,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => verificar(),
                    ),
                  ],
                ),
              ),
              actionsAlignment: MainAxisAlignment.spaceEvenly,
              actions: [
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(88, 52)),
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancelar', style: TextStyle(fontSize: 18)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kRed,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(88, 52),
                  ),
                  onPressed: verificar,
                  child: const Text(
                    'Entrar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    // El controlador no se libera aquí: el diálogo aún lo usa durante su
    // animación de cierre (mismo problema que BUG-01).
    return result ?? false;
  }

  @override
  State<PantallaSalud> createState() => _EstadoPantallaSalud();
}

class _EstadoPantallaSalud extends State<PantallaSalud> {
  _SeccionSalud _seccion = _SeccionSalud.alimentacion;

  Widget _botonSeccion({
    required IconData icono,
    required String texto,
    required Color color,
    required bool activa,
    required VoidCallback onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      selected: activa,
      label: texto,
      excludeSemantics: true,
      child: Material(
        color: activa ? color : surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icono, size: 22, color: activa ? Colors.white : color),
                  const SizedBox(width: 6),
                  NoSplitText(
                    texto,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: activa ? Colors.white : contentColor(context),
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final done = appState.slotsDone;
        final total = mealSlots.length;
        final enAlimentacion = _seccion == _SeccionSalud.alimentacion;

        return Scaffold(
          appBar: AppBar(
            title: const NoSplitText('Mi salud'),
            backgroundColor: kRed,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                key: const Key('salud_escuchar_resumen'),
                tooltip: 'Escuchar resumen de mi salud',
                icon: const Icon(Icons.volume_up_rounded, size: 28),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final vasos = appState.waterGlassesToday;
                  final meta = appState.metaVasos;
                  final textoAgua = meta > 0
                      ? '$vasos de tu meta de $meta vasos de agua'
                      : '$vasos vasos de agua';
                  TtsService.instancia.hablar(
                    'Hoy llevas $textoAgua, $done de $total comidas '
                    'registradas y ${appState.pasosHoy} pasos.',
                  );
                },
              ),
            ],
          ),
          bottomNavigationBar: enAlimentacion
              ? SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton.icon(
                      onPressed: () => PantallaSalud._add(
                        context,
                        PantallaSalud._slotPorHora(),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: kYellow,
                        foregroundColor: kInk,
                        minimumSize: const Size.fromHeight(56),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: const Icon(Icons.add, size: 28),
                      label: const NoSplitText(
                        'Agregar comida',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                // Barra compacta de secciones (no ocupa media pantalla).
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      _botonSeccion(
                        icono: Icons.restaurant_rounded,
                        texto: 'Agua y comidas',
                        color: kRed,
                        activa: enAlimentacion,
                        onTap: () => setState(
                          () => _seccion = _SeccionSalud.alimentacion,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _botonSeccion(
                        icono: Icons.medication_rounded,
                        texto: 'Remedios',
                        color: kBlue,
                        activa: _seccion == _SeccionSalud.remedios,
                        onTap: () => setState(
                          () => _seccion = _SeccionSalud.remedios,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _botonSeccion(
                        icono: Icons.directions_walk_rounded,
                        texto: 'Pasos y sueño',
                        color: kGreen,
                        activa: _seccion == _SeccionSalud.actividadSueno,
                        onTap: () => setState(
                          () => _seccion = _SeccionSalud.actividadSueno,
                        ),
                      ),
                      if (appState.showCycle) ...[
                        const SizedBox(width: 8),
                        _botonSeccion(
                          icono: Icons.favorite_rounded,
                          texto: 'Mi ciclo',
                          color: const Color(0xFFBE185D),
                          activa: false,
                          onTap: () async {
                            if (appState.pinEnabled) {
                              final ok = await PantallaSalud.pedirPinCiclo(
                                context,
                              );
                              if (!ok || !context.mounted) return;
                            }
                            if (!context.mounted) return;
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const PantallaCiclo(),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: switch (_seccion) {
                      _SeccionSalud.alimentacion => [
                        _ResumenComidasHoy(done: done, total: total),
                        const SizedBox(height: 12),
                        const _TarjetaAlimentacion(),
                        const SizedBox(height: 12),
                        for (var i = 0; i < total; i++) ...[
                          _FichaHorario(
                            slot: i,
                            onAdd: () => PantallaSalud._add(context, i),
                            onRemove: (m) => PantallaSalud._remove(context, m),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const Padding(
                          padding: EdgeInsets.only(top: 4, bottom: 12),
                          child: NoSplitText(
                            'Mantén apretada una comida para borrarla.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                        const _NotaMedico(),
                      ],
                      _SeccionSalud.remedios => const [
                        SeccionRemedios(),
                        SizedBox(height: 14),
                        _NotaMedico(),
                      ],
                      _SeccionSalud.actividadSueno => const [
                        _TarjetaPasos(),
                        SizedBox(height: 14),
                        _TarjetaSueno(),
                        SizedBox(height: 14),
                        _NotaMedico(),
                      ],
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ResumenComidasHoy extends StatelessWidget {
  const _ResumenComidasHoy({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kRed,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoSplitText(
            done == total
                ? '¡Registraste todas tus comidas! 🌟'
                : '$done de $total comidas de hoy',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              minHeight: 14,
              value: done / total,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              color: kYellow,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Dulces

class _TarjetaAlimentacion extends StatelessWidget {
  const _TarjetaAlimentacion();

  // Es `const` dentro de la lista: sin escuchar a appState no se redibujaría
  // al registrar un vaso (la barra de agua quedaba atrasada).
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: appState,
    builder: (context, _) => _contenido(context),
  );

  Widget _contenido(BuildContext context) {
    final sweets = appState.sweetsToday;
    const limit = EstadoAplicacion.sweetLimit;
    final over = sweets > limit;
    final msg = sweets == 0
        ? 'Ningún dulce ni bebida azucarada todavía. ¡Bien ahí!'
        : over
        ? 'Hoy ya fueron varios. Toma más agua y descansa 💪'
        : 'Vas muy bien. ¡El agua es tu mejor amiga! 👍';

    return Material(
      color: surfaceColor(context),
      borderRadius: BorderRadius.circular(22),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: kYellow.withValues(alpha: 0.25),
                  child: const SpriteDecorativo('corazon', size: 40),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const NoSplitText(
                        'Dulces, bebidas y chatarra',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < limit; i++)
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < sweets
                                    ? kYellow
                                    : Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                border: Border.all(color: kYellow, width: 3),
                              ),
                              child: i < sweets
                                  ? const Icon(
                                      Icons.cookie,
                                      size: 18,
                                      color: kInk,
                                    )
                                  : null,
                            ),
                          if (over)
                            Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: kRed,
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '+${sweets - limit}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      NoSplitText(msg, style: const TextStyle(fontSize: 16)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Barra de agua viva con la meta que eligió la persona.
            BarraAguaOndulante(
              vasos: appState.waterGlassesToday,
              metaVasos: appState.metaVasos,
            ),
            if (appState.precaucionMuchaAgua) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('salud_precaucion_agua'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (appState.limiteAguaAlcanzado ? kRed : kYellow)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: appState.limiteAguaAlcanzado ? kRed : kYellow,
                    width: 2,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: appState.limiteAguaAlcanzado
                          ? kRed
                          : const Color(0xFFB45309),
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: NoSplitText(
                        appState.limiteAguaAlcanzado
                            ? 'Precaución: ya llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos (3,0 L). Tomar demasiada agua también puede hacerte mal. Descansa por hoy.'
                            : 'Precaución: ya llevas ${appState.waterGlassesToday} vasos de agua hoy. No tomes de más si no tienes sed.',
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
            const SizedBox(height: 12),
            // Antirrebote de 600 ms y límite diario seguro (12 vasos).
            DebouncedButton(
              key: const Key('salud_registrar_vaso'),
              texto: appState.limiteAguaAlcanzado
                  ? 'Límite diario alcanzado (${appState.waterGlassesToday}/${EstadoAplicacion.maxWaterGlasses})'
                  : 'Tomé un vaso de agua',
              icono: appState.limiteAguaAlcanzado
                  ? Icons.warning_amber_rounded
                  : Icons.water_drop_rounded,
              contorno: true,
              color: appState.limiteAguaAlcanzado ? kRed : kBlue,
              alTocar: () {
                if (appState.limiteAguaAlcanzado) {
                  HapticFeedback.heavyImpact();
                  showNotice(
                    'Ya llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos (3,0 L). Descansa del agua por hoy.',
                    color: kRed,
                    icon: Icons.warning_amber_rounded,
                  );
                  return;
                }
                SystemSound.play(SystemSoundType.click);
                final meta = appState.registrarVasoDeAgua();
                if (meta) {
                  CelebracionLogro.mostrar(
                    context,
                    mensaje: '¡Meta de agua lograda!',
                  );
                } else if (appState.limiteAguaAlcanzado) {
                  showNotice(
                    'Precaución: llegaste al límite diario de ${EstadoAplicacion.maxWaterGlasses} vasos (3,0 L).',
                    color: kRed,
                    icon: Icons.warning_amber_rounded,
                  );
                } else if (appState.precaucionMuchaAgua) {
                  showNotice(
                    'Precaución: ya tomaste mucha agua hoy (${appState.waterGlassesToday} vasos).',
                    color: kBlue,
                    icon: Icons.warning_amber_rounded,
                  );
                }
                showNotice(
                  meta
                      ? '¡Cumpliste tu meta de agua de hoy! 💧'
                      : 'Anotado: un vaso de agua. 💧',
                  color: kBlue,
                  icon: Icons.water_drop,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

