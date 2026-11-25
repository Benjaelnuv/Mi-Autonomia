import 'package:flutter/material.dart';

import '../shared/base/no_split_text.dart';
import 'theme/app_theme.dart';
import 'widgets.dart';

export 'theme/app_theme.dart';
export 'theme/app_tokens.dart';

// Colores primarios (pedido del cliente): rojo, azul, amarillo y verde.
const kRed = Color(0xFFE53935);
const kBlue = Color(0xFF1E66F5);
const kYellow = Color(0xFFFFB300);
const kGreen = Color(0xFF2EA84F);
const kBg = Color(0xFFF6F8FC);
const kInk = Color(0xFF1B2333);

Color surfaceColor(BuildContext context) =>
    Theme.of(context).colorScheme.surface;

Color contentColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

/// Permite mostrar avisos desde cualquier pantalla (simula una notificación).
final messengerKey = GlobalKey<ScaffoldMessengerState>();

const monthNames = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
const weekdayNames = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const weekdayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

/// Compatibilidad: todas las pantallas usan el tema de [AppTheme].
ThemeData buildTheme({bool dark = false, bool highContrast = false}) =>
    AppTheme.construir(oscuro: dark, altoContraste: highContrast);

/// Formato de dinero chileno: $12.500
String money(num v) {
  // Un monto infinito o NaN hacía caer la pantalla de ahorros (BUG-02).
  if (!v.isFinite) return '\$0';
  final rounded = v.round();
  if (rounded == 0) return '\$0';
  final negative = rounded < 0;
  final s = rounded.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${negative ? '-' : ''}\$$b';
}

String dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

String dateLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final day = DateTime.utc(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Ayer';
  return '${d.day} de ${monthNames[d.month - 1]}';
}

/// Aviso positivo tipo notificación.
void showNotice(
  String msg, {
  Color color = kGreen,
  IconData icon = Icons.celebration,
  bool coin = false,
  String? sprite,
}) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: color,
      duration: const Duration(seconds: 5),
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Row(
        children: [
          if (coin)
            const SpriteMoneda(size: 44)
          else if (sprite != null)
            SpriteDecorativo(sprite, size: 44)
          else
            Icon(icon, color: Colors.white, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<T?> showSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(c).size.height * 0.9,
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: child,
          ),
        ),
      ),
    ),
  );
}

Future<bool> confirm(BuildContext context, String question) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(question, style: const TextStyle(fontSize: 22)),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('No', style: TextStyle(fontSize: 20)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(backgroundColor: kRed),
          child: const Text('Sí', style: TextStyle(fontSize: 20)),
        ),
      ],
    ),
  );
  return r ?? false;
}

class BotonGrande extends StatelessWidget {
  const BotonGrande({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = kBlue,
    this.foreground = Colors.white,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: foreground,
      minimumSize: const Size.fromHeight(62),
      textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
    if (icon == null) {
      return FilledButton(
        onPressed: onPressed,
        style: style,
        child: NoSplitText(label, textAlign: TextAlign.center),
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon, size: 28),
      label: NoSplitText(label, textAlign: TextAlign.center),
    );
  }
}

class TituloHoja extends StatelessWidget {
  const TituloHoja(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: NoSplitText(
      text,
      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
    ),
  );
}

class NotaPrivacidad extends StatelessWidget {
  const NotaPrivacidad({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: surfaceColor(context),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Row(
      children: [
        Icon(Icons.lock, color: kBlue),
        SizedBox(width: 12),
        Expanded(
          child: NoSplitText(
            'Esto es privado. Solo tú lo ves con tu PIN o tu cara.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
