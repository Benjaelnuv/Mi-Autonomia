import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../screens/wishlist.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import '../../shared/widgets/boton_dictado_input.dart';
import '../validaciones.dart';
import 'calculadora_vuelto.dart';

/// Hoja visual para calcular el vuelto con billetes y monedas de Chile.
class HojaCalculadoraVuelto extends StatefulWidget {
  const HojaCalculadoraVuelto({super.key});

  @override
  State<HojaCalculadoraVuelto> createState() => _EstadoHojaCalculadoraVuelto();
}

class _EstadoHojaCalculadoraVuelto extends State<HojaCalculadoraVuelto> {
  final _ctrlPrecio = TextEditingController();
  int _pagado = 0;

  static const _billetesRapidos = [
    (20000, '\$20.000', Color(0xFFC2410C)),
    (10000, '\$10.000', Color(0xFF1D4ED8)),
    (5000, '\$5.000', Color(0xFFBE123C)),
    (2000, '\$2.000', Color(0xFF6D28D9)),
    (1000, '\$1.000', Color(0xFF15803D)),
    (500, '\$500', Color(0xFFB45309)),
    (100, '\$100', Color(0xFF475569)),
  ];

  @override
  void dispose() {
    _ctrlPrecio.dispose();
    super.dispose();
  }

  int get _precio => montoDesdeTexto(_ctrlPrecio.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final res = calcularVueltoClp(precio: _precio, pagado: _pagado);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: NoSplitText(
                  'Calcular mi vuelto',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close_rounded, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const NoSplitText(
            '1. ¿Cuánto cuesta lo que vas a comprar?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('vuelto_precio'),
            controller: _ctrlPrecio,
            keyboardType: TextInputType.number,
            inputFormatters: const [FormateadorMilesMonto()],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            decoration: InputDecoration(
              prefixText: '\$ ',
              hintText: '3.500',
              suffixIcon: BotonDictadoInput(
                controller: _ctrlPrecio,
                esMonto: true,
                onDictado: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: NoSplitText(
                  '2. Toca los billetes o monedas con que pagas:',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (_pagado > 0)
                TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _pagado = 0);
                  },
                  child: const Text('Limpiar'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in _billetesRapidos)
                ActionChip(
                  backgroundColor: b.$3.withValues(alpha: isDark ? 0.35 : 0.14),
                  side: BorderSide(color: b.$3, width: 1.8),
                  label: Text(
                    '+${b.$2}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : b.$3,
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _pagado += b.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          NoSplitText(
            'Pagas con: ${money(_pagado.toDouble())}',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: res.falta > 0
                  ? kRed.withValues(alpha: 0.12)
                  : kGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: res.falta > 0 ? kRed : kGreen,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NoSplitText(
                  res.explicacionLecturaFacil,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                BotonArmonioso(
                  key: const Key('vuelto_escuchar'),
                  texto: 'Escuchar vuelto',
                  icono: Icons.volume_up_rounded,
                  color: AppTokens.verde,
                  variante: VarianteBoton.tonal,
                  compacto: true,
                  alTocar: () => TtsService.instancia.hablar(
                    res.explicacionLecturaFacil,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
