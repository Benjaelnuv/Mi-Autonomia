import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import 'cumpleanos_helper.dart';

const Color kColorCumpleanos = Color(0xFFDB2777);
const Color kColorCumpleanosDorado = Color(0xFFD97706);

/// Diálogo accesible con felicitaciones, edad celebrada y mensaje motivacional
/// para el cumpleaños del usuario (estándar SENADIS / WCAG 2.2).
Future<void> mostrarCelebracionCumpleanos(
  BuildContext context, {
  String? nombre,
  DateTime? nacimiento,
  DateTime? fechaReferencia,
}) {
  final ref = fechaReferencia ?? DateTime.now();
  final hoy = DateTime.now();
  final esHoy =
      ref.year == hoy.year && ref.month == hoy.month && ref.day == hoy.day;
  final edad = edadEnFecha(nacimiento, ref);
  final titulo = tituloCumpleanos(nombre: nombre, esHoy: esHoy);
  final mensaje = mensajeCumpleanosMotivacional(
    nombre: nombre,
    edad: edad,
    esHoy: esHoy,
  );
  final textoVoz = mensajeVozCumpleanos(
    nombre: nombre,
    edad: edad,
    esHoy: esHoy,
  );

  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final fondoMensaje = isDark
          ? const Color(0xFF3B1328)
          : const Color(0xFFFDF2F8);

      return AlertDialog(
        key: const Key('dialogo_celebracion_cumpleanos'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: kColorCumpleanos, width: 2),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: kColorCumpleanosDorado,
                    size: 26,
                  ),
                  SizedBox(width: 10),
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: kColorCumpleanos,
                    child: Icon(
                      Icons.cake_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                  SizedBox(width: 10),
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: kColorCumpleanosDorado,
                    size: 26,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              NoSplitText(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (edad != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: kColorCumpleanosDorado.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: kColorCumpleanosDorado,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      esHoy ? '¡$edad años!' : '$edad años',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: isDark
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fondoMensaje,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: kColorCumpleanos.withValues(alpha: 0.45),
                  ),
                ),
                child: NoSplitText(
                  mensaje,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: contentColor(ctx),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton.icon(
            key: const Key('cumpleanos_dialogo_escuchar'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              side: const BorderSide(color: kColorCumpleanos, width: 1.5),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              TtsService.instancia.hablar(textoVoz);
            },
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text(
              'Escuchar saludo',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          FilledButton.icon(
            key: const Key('cumpleanos_dialogo_cerrar'),
            style: FilledButton.styleFrom(
              backgroundColor: kColorCumpleanos,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(ctx).pop();
            },
            icon: const Icon(Icons.celebration_rounded),
            label: const Text(
              '¡Gracias!',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      );
    },
  );
}

/// Banner festivo en Inicio cuando hoy es el cumpleaños del usuario.
/// Muestra automáticamente una vez por año el diálogo especial de celebración.
class BannerCumpleanosInicio extends StatefulWidget {
  const BannerCumpleanosInicio({super.key});

  @override
  State<BannerCumpleanosInicio> createState() => _EstadoBannerCumpleanosInicio();
}

class _EstadoBannerCumpleanosInicio extends State<BannerCumpleanosInicio> {
  bool _evaluando = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _intentarMostrarCelebracion(),
    );
  }

  @override
  void didUpdateWidget(covariant BannerCumpleanosInicio oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _intentarMostrarCelebracion(),
    );
  }

  Future<void> _intentarMostrarCelebracion() async {
    if (!mounted || _evaluando) return;
    if (!appState.debeMostrarCelebracionCumpleanosHoy()) return;
    final ruta = ModalRoute.of(context);
    if (ruta != null && !ruta.isCurrent) return;

    _evaluando = true;
    try {
      appState.marcarCumpleanosCelebrado();
      if (!mounted) return;
      await mostrarCelebracionCumpleanos(
        context,
        nombre: appState.username,
        nacimiento: appState.birthday,
      );
    } finally {
      _evaluando = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!appState.esCumpleanosHoy()) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final edad = edadEnFecha(appState.birthday, DateTime.now());
    final textoVoz = mensajeVozCumpleanos(
      nombre: appState.username,
      edad: edad,
      esHoy: true,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        key: const Key('inicio_banner_cumpleanos'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF4C0519), Color(0xFF701A75)]
                : const [Color(0xFFFDF2F8), Color(0xFFFEF3C7)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kColorCumpleanos, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: kColorCumpleanos,
                  child: Icon(
                    Icons.cake_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        tituloCumpleanos(nombre: appState.username, esHoy: true),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: contentColor(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      NoSplitText(
                        'Hoy es tu día especial. ¡Celebra tus logros y tu autonomía!',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: contentColor(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('inicio_cumpleanos_abrir'),
                  style: FilledButton.styleFrom(
                    backgroundColor: kColorCumpleanos,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    mostrarCelebracionCumpleanos(
                      context,
                      nombre: appState.username,
                      nacimiento: appState.birthday,
                    );
                  },
                  icon: const Icon(Icons.celebration_rounded),
                  label: const Text(
                    'Ver saludo',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('inicio_cumpleanos_escuchar'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    side: const BorderSide(color: kColorCumpleanos, width: 1.5),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    TtsService.instancia.hablar(textoVoz);
                  },
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text(
                    'Escuchar',
                    style: TextStyle(fontWeight: FontWeight.w800),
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
