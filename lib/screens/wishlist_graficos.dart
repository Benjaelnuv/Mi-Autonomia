part of 'wishlist.dart';

/// Resumen gráfico del mes: barra proporcional Ingresos vs Retiros.
class _TarjetaResumenGraficoMes extends StatelessWidget {
  const _TarjetaResumenGraficoMes({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final ingresos = appState.ingresosDelMes;
    final retiros = appState.retirosDelMes;
    final total = ingresos + retiros;
    final pctIngreso = total > 0 ? (ingresos / total).clamp(0.0, 1.0) : 0.0;
    final pctRetiro = total > 0 ? (retiros / total).clamp(0.0, 1.0) : 0.0;

    final resumenHablado = total > 0
        ? 'Resumen gráfico de mi dinero este mes. '
            'Ingresé ${(pctIngreso * 100).round()} por ciento, ${money(ingresos)}. '
            'Retiré ${(pctRetiro * 100).round()} por ciento, ${money(retiros)}.'
        : 'Resumen gráfico de mi dinero: sin movimientos este mes.';

    return Semantics(
      container: true,
      label: resumenHablado,
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surfaceColor(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.pie_chart_rounded, color: _verde, size: 24),
                SizedBox(width: 8),
                Expanded(
                  child: NoSplitText(
                    'Resumen gráfico de mi dinero',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 22,
                child: Row(
                  children: [
                    if (pctIngreso > 0)
                      Expanded(
                        flex: (pctIngreso * 100).round().clamp(1, 100),
                        child: Container(color: _verde),
                      ),
                    if (pctRetiro > 0)
                      Expanded(
                        flex: (pctRetiro * 100).round().clamp(1, 100),
                        child: Container(color: _rojo),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: _verde,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: NoSplitText(
                        'Ingresé ${(pctIngreso * 100).round()}% (${money(ingresos)})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: _rojo,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: NoSplitText(
                        'Retiré ${(pctRetiro * 100).round()}% (${money(retiros)})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Tarjeta de desglose de gastos pedagógica
class _TarjetaGastosDesglosados extends StatelessWidget {
  const _TarjetaGastosDesglosados({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final esenciales = appState.gastosEsencialesDelMes;
    final microgastos = appState.microgastosDelMes;
    final total = esenciales + microgastos;
    final capacidad = appState.capacidadAhorroEstimada;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFBBF7D0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: kGreen, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: NoSplitText(
                  'Resumen de gastos del mes',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _FilaDesglose(
            icono: Icons.check_circle_rounded,
            color: kGreen,
            label: 'Gastos necesarios',
            descripcion: 'Transporte, comida, medicamentos',
            valor: esenciales,
            total: total,
          ),
          const SizedBox(height: 10),
          _FilaDesglose(
            icono: Icons.local_drink_rounded,
            color: kYellow,
            label: 'Microgastos y antojos',
            descripcion: 'Bebidas, dulces, snacks',
            valor: microgastos,
            total: total,
          ),
          if (capacidad > 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kGreen, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.savings_rounded, color: kGreen, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Podrías ahorrar',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                        ),
                        Text(
                          'Si reduces antojos, puedes guardar ${money(capacidad)} al mes 🌟',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilaDesglose extends StatelessWidget {
  const _FilaDesglose({
    required this.icono,
    required this.color,
    required this.label,
    required this.descripcion,
    required this.valor,
    required this.total,
  });
  final IconData icono;
  final Color color;
  final String label;
  final String descripcion;
  final double valor;
  final double total;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? (valor / total).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, color: color, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            Text(
              money(valor),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(descripcion, style: TextStyle(fontSize: 16, color: Theme.of(context).hintColor)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 10,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
