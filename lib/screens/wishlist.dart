import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/economia/hoja_calculadora_vuelto.dart';
import '../features/validaciones.dart';
import '../services/voz/tts_service.dart';
import '../shared/base/base.dart';
import '../shared/widgets/celebracion_logro.dart';
import '../shared/widgets/contador_animado.dart';

part 'wishlist_hojas.dart';

// ------------------------- PALETA SEMÁFORO ACCESIBLE (Mis ahorros) -------------------------
// Los colores guían intuitivamente a la persona con síndrome de Down:
//   VERDE    = entra plata / guardar / ¡meta lograda!
//   AMARILLO = atención: mover plata a un deseo / cambiar meta
//   ROJO     = sale plata / gasto / eliminar
const _verde = kGreen;
const _verdeOscuro = Color(0xFF1B7F3A);
const _amarillo = kYellow;
const _amarilloOscuro = Color(0xFF9A6200);
const _rojo = kRed;
const _rojoOscuro = Color(0xFFC62828);

/// Tono para textos/íconos con contraste garantizado en modo claro y oscuro.
Color _tono(BuildContext context, Color oscuro, Color normal) =>
    Theme.of(context).brightness == Brightness.dark ? normal : oscuro;

/// Formateador de entrada para montos en pesos chilenos: agrega puntos de
/// miles automáticamente (`1.000`, `20.000`, `1.250.000`) y mantiene el cursor
/// en su posición natural al escribir o borrar.
class FormateadorMilesMonto extends TextInputFormatter {
  const FormateadorMilesMonto();

  static int _contarDigitos(String s, int hasta) {
    final limite = hasta.clamp(0, s.length);
    var count = 0;
    for (var i = 0; i < limite; i++) {
      final code = s.codeUnitAt(i);
      if (code >= 48 && code <= 57) count++;
    }
    return count;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digitos = Validaciones.limpiarNumero(newValue.text);
    final digitosAntesCursor = _contarDigitos(
      newValue.text,
      newValue.selection.baseOffset,
    );

    // Si la persona borró justo un punto separador, borra el dígito anterior
    // para que la tecla Retroceso nunca quede atrapada en un punto.
    final digitosViejos = Validaciones.limpiarNumero(oldValue.text);
    var objetivoDigitos = digitosAntesCursor;
    if (digitos == digitosViejos &&
        newValue.text.length < oldValue.text.length &&
        objetivoDigitos > 0 &&
        objetivoDigitos <= digitos.length) {
      digitos = digitos.substring(0, objetivoDigitos - 1) +
          digitos.substring(objetivoDigitos);
      objetivoDigitos--;
    }

    final formateado = formatearMontoMiles(digitos);
    if (formateado.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Ubica el cursor justo después de la misma cantidad de dígitos.
    var vistos = 0;
    var offset = formateado.length;
    if (objetivoDigitos <= 0) {
      offset = 0;
    } else {
      for (var i = 0; i < formateado.length; i++) {
        final code = formateado.codeUnitAt(i);
        if (code >= 48 && code <= 57) {
          vistos++;
          if (vistos == objetivoDigitos) {
            offset = i + 1;
            break;
          }
        }
      }
    }

    return TextEditingValue(
      text: formateado,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Mis ahorros en dos pestañas claras:
///   1. Mi billetera = plata libre para el día a día.
///   2. Mis deseos   = plata guardada para metas específicas.
class PantallaDeseos extends StatelessWidget {
  const PantallaDeseos({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final escalador = MediaQuery.textScalerOf(context);
    final altoPestanas = math.max(86.0, 48.0 + escalador.scale(48.0));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const NoSplitText('Mis ahorros'),
          backgroundColor: isDark ? const Color(0xFF15202B) : _verdeOscuro,
          foregroundColor: Colors.white,
          elevation: 2,
          actions: [
            IconButton(
              key: const Key('ahorros_calculadora_vuelto_btn'),
              tooltip: 'Calcular mi vuelto',
              icon: const Icon(Icons.calculate_rounded, size: 28),
              onPressed: () {
                HapticFeedback.selectionClick();
                showSheet<void>(context, const HojaCalculadoraVuelto());
              },
            ),
            IconButton(
              key: const Key('ahorros_escuchar_resumen'),
              tooltip: 'Escuchar resumen de mis ahorros',
              icon: const Icon(Icons.volume_up_rounded, size: 28),
              onPressed: () {
                HapticFeedback.selectionClick();
                TtsService.instancia.hablar(
                  'Tienes ${money(appState.saldoBilletera)} en tu billetera '
                  'y ${money(appState.totalSaved)} guardados en tus deseos. '
                  'Este mes ingresaste ${money(appState.ingresosDelMes)} '
                  'y gastaste ${money(appState.retirosDelMes)}.',
                );
              },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(altoPestanas),
            child: TabBar(
              onTap: (_) {
                HapticFeedback.selectionClick();
                SystemSound.play(SystemSoundType.click);
              },
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: _amarillo,
              indicatorWeight: 5,
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              tabs: [
                Tab(
                  height: altoPestanas,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.account_balance_wallet_rounded, size: 26),
                      SizedBox(height: 4),
                      Flexible(
                        child: NoSplitText(
                          'Mi billetera',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                ),
                Tab(
                  height: altoPestanas,
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.star_rounded, size: 26),
                      SizedBox(height: 4),
                      Flexible(
                        child: NoSplitText(
                          'Mis deseos',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: const TabBarView(
          children: [
            _PestanaBilletera(),
            _PestanaDeseos(),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PESTAÑA 1: MI BILLETERA (Plata libre)
// ============================================================================
class _PestanaBilletera extends StatelessWidget {
  const _PestanaBilletera();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = appState.accessibilityReduceMotion;

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // Tarjeta principal con saldo libre
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              decoration: BoxDecoration(
                // Alto contraste: color sólido (los degradados se pierden
                // con el reflejo del sol, Parte 4.2).
                color: appState.accessibilityHighContrast
                    ? (isDark ? Colors.black : _verdeOscuro)
                    : null,
                gradient: appState.accessibilityHighContrast
                    ? null
                    : LinearGradient(
                        colors: isDark
                            ? [const Color(0xFF15202B), const Color(0xFF1E293B)]
                            : [_verdeOscuro, _verde],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const NoSplitText(
                    'Dinero libre para usar',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SpriteMoneda(
                        size: 64,
                        animate: !reduceMotion,
                        loop: false,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          // Odómetro: el saldo "corre" al subir o bajar.
                          child: ContadorAnimado(
                            valor: appState.saldoBilletera,
                            formato: money,
                            estilo: const TextStyle(
                              fontSize: 50,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Resumen del mes en estilo Semáforo
                  ResponsiveButtonPair(
                    secundario: _ResumenPill(
                      icon: Icons.arrow_downward_rounded,
                      label: 'Ingresé este mes',
                      value: money(appState.ingresosDelMes),
                      color: _verde,
                      textColor: _tono(context, _verdeOscuro, _verde),
                    ),
                    principal: _ResumenPill(
                      icon: Icons.arrow_upward_rounded,
                      label: 'Retiré este mes',
                      value: money(appState.retirosDelMes),
                      color: _rojo,
                      textColor: _tono(context, _rojoOscuro, _rojo),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Botones grandes de acción táctil (se apilan en angosto/letra grande)
                  ResponsiveButtonPair(
                    principal: _BotonAccionSemaforo(
                      icon: Icons.add_rounded,
                      label: 'Ingresar dinero',
                      color: _verde,
                      textColor: Colors.white,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaIngreso());
                      },
                    ),
                    secundario: _BotonAccionSemaforo(
                      icon: Icons.remove_rounded,
                      label: 'Retirar dinero',
                      color: _rojo,
                      textColor: Colors.white,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaRetiro());
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Resumen gráfico del mes (Ingresos vs Retiros)
            if (appState.ingresosDelMes > 0 || appState.retirosDelMes > 0)
              _TarjetaResumenGraficoMes(isDark: isDark),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: NoSplitText(
                'Registro de mi billetera',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),

            // Tarjeta pedagógica: gastos esenciales vs microgastos
            if (appState.registro.any((m) => m.tipo == TipoMovimiento.retiro))
              _TarjetaGastosDesglosados(isDark: isDark),

            // Lista de movimientos
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              decoration: BoxDecoration(
                color: surfaceColor(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
                  width: 1.5,
                ),
              ),
              child: appState.registro.isEmpty
                  ? const _AvisoVacio(
                      mensaje: 'Aún no hay movimientos.\nToca el botón verde "Ingresar dinero" para comenzar.',
                      icon: Icons.account_balance_wallet_outlined,
                    )
                  : Column(
                      children: [
                        for (final m in appState.registro.take(20))
                          _FilaRegistro(movimiento: m),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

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

enum _AccionDeseo { deposito, sacar, aumentarMeta, eliminar }

class _PestanaDeseos extends StatelessWidget {
  const _PestanaDeseos();

  Future<void> _showWishActions(BuildContext context, Deseo wish) async {
    Widget opcion(
      IconData icon,
      Color color,
      String label,
      _AccionDeseo value, {
      Color fg = Colors.white,
    }) => ListTile(
      leading: CircleAvatar(
        backgroundColor: color,
        child: Icon(icon, color: fg),
      ),
      title: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.pop(context, value);
      },
    );

    final action = await showModalBottomSheet<_AccionDeseo>(
      context: context,
      backgroundColor: surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            opcion(Icons.savings_rounded, _verde, 'Ahorrar más dinero', _AccionDeseo.deposito),
            opcion(
              Icons.remove_circle_outline_rounded,
              _rojo,
              'Sacar dinero (vuelve a mi billetera)',
              _AccionDeseo.sacar,
            ),
            opcion(
              Icons.edit_rounded,
              _amarillo,
              'Cambiar precio / meta',
              _AccionDeseo.aumentarMeta,
              fg: kInk,
            ),
            opcion(
              Icons.delete_outline_rounded,
              _rojo,
              'Eliminar deseo',
              _AccionDeseo.eliminar,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (!context.mounted || action == null) return;
    switch (action) {
      case _AccionDeseo.deposito:
        await showSheet<void>(context, _HojaDeposito(initial: wish));
      case _AccionDeseo.sacar:
        await showSheet<void>(context, _HojaSacarDeDeseo(wish: wish));
      case _AccionDeseo.aumentarMeta:
        await showSheet<void>(context, _HojaAumentarMeta(wish: wish));
      case _AccionDeseo.eliminar:
        await _removeWish(context, wish);
    }
  }

  Future<void> _removeWish(BuildContext context, Deseo wish) async {
    final cumplido = wish.progress >= 1;
    final pregunta = cumplido
        ? '¿Eliminar "${wish.name}"? Ya lo cumpliste y compraste tu meta.'
        : wish.saved > 0
        ? '¿Eliminar "${wish.name}"?\nSus ${money(wish.saved)} volverán a tu billetera.'
        : '¿Eliminar "${wish.name}"?';

    final accepted = await confirm(context, pregunta);
    if (!accepted || !context.mounted) return;

    final devuelto = wish.saved;
    appState.removeWish(wish);
    HapticFeedback.heavyImpact();

    showNotice(
      devuelto > 0 && !cumplido
          ? 'Se eliminó "${wish.name}". Volvieron ${money(devuelto)} a tu billetera.'
          : 'Se eliminó el deseo "${wish.name}".',
      icon: Icons.delete_rounded,
      color: _rojoOscuro,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            // Tarjeta de total ahorrado en deseos
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: surfaceColor(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _amarillo, width: 3.5),
                boxShadow: [
                  BoxShadow(
                    color: _amarillo.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SpriteDecorativo('alcancia', size: 54),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const NoSplitText(
                              'Total guardado en deseos',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: ContadorAnimado(
                                valor: appState.totalSaved,
                                formato: money,
                                estilo: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  color: _tono(context, _verdeOscuro, _verde),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ResponsiveButtonPair(
                    principal: _BotonAccionSemaforo(
                      icon: Icons.savings_rounded,
                      label: 'Ahorrar',
                      color: _verde,
                      textColor: Colors.white,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaDeposito());
                      },
                    ),
                    secundario: _BotonAccionSemaforo(
                      icon: Icons.star_rounded,
                      label: 'Nuevo deseo',
                      color: _amarillo,
                      textColor: kInk,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        SystemSound.play(SystemSoundType.click);
                        showSheet<void>(context, const _HojaNuevoDeseo());
                      },
                    ),
                  ),
                ],
              ),
            ),

            if (appState.wishes.isEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                decoration: BoxDecoration(
                  color: surfaceColor(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: const _AvisoVacio(
                  mensaje: 'Aún no tienes deseos guardados.\nToca la estrella amarilla "Nuevo deseo" para crear tu primera meta.',
                  icon: Icons.star_border_rounded,
                ),
              ),

            // Lista de deseos
            for (final w in appState.wishes)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _TarjetaDeseoAnimada(
                  wish: w,
                  onTap: () => _showWishActions(context, w),
                ),
              ),

            // Historial de depósitos
            if (appState.deposits.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Text(
                  'Mis aportes a deseos',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
              ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                decoration: BoxDecoration(
                  color: surfaceColor(context),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  children: [
                    for (final d in appState.deposits.take(8))
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: (d.amount >= 0 ? _verde : _rojo)
                              .withValues(alpha: 0.15),
                          child: Icon(
                            d.amount >= 0
                                ? Icons.savings_rounded
                                : Icons.remove_circle_outline_rounded,
                            color: d.amount >= 0 ? _verde : _rojo,
                          ),
                        ),
                        title: Text(
                          d.wishName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${d.date.day}/${d.date.month}/${d.date.year}',
                          style: const TextStyle(fontSize: 16),
                        ),
                        trailing: Text(
                          '${d.amount >= 0 ? '+' : ''}${money(d.amount)}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: d.amount >= 0
                                ? _tono(context, _verdeOscuro, _verde)
                                : _tono(context, _rojoOscuro, _rojo),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ============================================================================
// COMPONENTES VISUALES ACCESIBLES
// ============================================================================

class _BotonAccionSemaforo extends StatefulWidget {
  const _BotonAccionSemaforo({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  @override
  State<_BotonAccionSemaforo> createState() => _BotonAccionSemaforoState();
}

class _BotonAccionSemaforoState extends State<_BotonAccionSemaforo> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = appState.accessibilityReduceMotion;

    return AnimatedScale(
      scale: reduceMotion || !_pressed ? 1.0 : 0.94,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: widget.color,
        borderRadius: BorderRadius.circular(20),
        elevation: _pressed ? 1 : 3,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: 26, color: widget.textColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: NoSplitText(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: widget.textColor,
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

class _ResumenPill extends StatelessWidget {
  const _ResumenPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: NoSplitText(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaRegistro extends StatelessWidget {
  const _FilaRegistro({required this.movimiento});
  final MovimientoBilletera movimiento;

  @override
  Widget build(BuildContext context) {
    final (icon, color, prefijo, detalle) = switch (movimiento.tipo) {
      TipoMovimiento.ingreso => (
        Icons.arrow_downward_rounded,
        _verde,
        '+',
        movimiento.detalle.isEmpty ? 'Ingreso a billetera' : movimiento.detalle,
      ),
      TipoMovimiento.retiro => (
        Icons.arrow_upward_rounded,
        _rojo,
        '-',
        movimiento.detalle.isEmpty ? 'Retiro o gasto' : movimiento.detalle,
      ),
      TipoMovimiento.aDeseo => (
        Icons.star_rounded,
        _amarilloOscuro,
        '-',
        'Guardado para ${movimiento.detalle}',
      ),
      TipoMovimiento.deDeseo => (
        Icons.savings_rounded,
        _verde,
        '+',
        'Volvió de ${movimiento.detalle}',
      ),
    };

    final fechaStr = '${movimiento.date.day}/${movimiento.date.month}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(
        detalle,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(fechaStr, style: const TextStyle(fontSize: 16)),
      trailing: Text(
        '$prefijo${money(movimiento.amount)}',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: movimiento.tipo == TipoMovimiento.retiro
              ? _tono(context, _rojoOscuro, _rojo)
              : movimiento.tipo == TipoMovimiento.ingreso ||
                    movimiento.tipo == TipoMovimiento.deDeseo
              ? _tono(context, _verdeOscuro, _verde)
              : _tono(context, _amarilloOscuro, _amarillo),
        ),
      ),
    );
  }
}

class _TarjetaDeseoAnimada extends StatefulWidget {
  const _TarjetaDeseoAnimada({required this.wish, required this.onTap});
  final Deseo wish;
  final VoidCallback onTap;

  @override
  State<_TarjetaDeseoAnimada> createState() => _TarjetaDeseoAnimadaState();
}

class _TarjetaDeseoAnimadaState extends State<_TarjetaDeseoAnimada> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final wish = widget.wish;
    final cumplido = wish.progress >= 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = appState.accessibilityReduceMotion;

    final colorBorde = cumplido
        ? _verde
        : (isDark ? Colors.white12 : const Color(0xFFE2E8F0));

    return AnimatedScale(
      scale: reduceMotion || !_pressed ? 1.0 : 0.96,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Material(
        color: surfaceColor(context),
        borderRadius: BorderRadius.circular(24),
        elevation: cumplido ? 3 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colorBorde, width: cumplido ? 3 : 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: wish.progress.clamp(0.0, 1.0),
                      ),
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (context, progreso, _) {
                        final pct = (progreso * 100).round();
                        return Semantics(
                          label: '$pct por ciento ahorrado',
                          child: SizedBox(
                            width: 66,
                            height: 66,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 66,
                                  height: 66,
                                  child: CircularProgressIndicator(
                                    value: progreso,
                                    strokeWidth: 6,
                                    backgroundColor: isDark
                                        ? Colors.white12
                                        : const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      cumplido ? _verde : _amarilloOscuro,
                                    ),
                                  ),
                                ),
                                CircleAvatar(
                                  radius: 25,
                                  backgroundColor: cumplido
                                      ? _verde.withValues(alpha: 0.2)
                                      : _amarillo.withValues(alpha: 0.2),
                                  child: Icon(
                                    wish.icon,
                                    color: cumplido ? _verde : _amarilloOscuro,
                                    size: 28,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NoSplitText(
                            wish.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          NoSplitText(
                            '${money(wish.saved)} de ${money(wish.goal)} · ${(wish.progress * 100).clamp(0, 100).round()}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: cumplido
                                  ? _tono(context, _verdeOscuro, _verde)
                                  : contentColor(context).withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (cumplido)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _verde,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '¡Logrado! 🎉',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Icon(Icons.more_vert_rounded, color: Color(0xFF475569)),
                  ],
                ),
                const SizedBox(height: 14),

                // Barra de progreso animada sin saltos bruscos
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: wish.progress),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 14,
                        backgroundColor: isDark
                            ? Colors.white12
                            : const Color(0xFFE2E8F0),
                        color: cumplido ? _verde : _amarillo,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvisoVacio extends StatelessWidget {
  const _AvisoVacio({required this.mensaje, required this.icon});
  final String mensaje;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, size: 48, color: const Color(0xFF64748B)),
          const SizedBox(height: 12),
          NoSplitText(
            mensaje,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.35),
          ),
        ],
      ),
    );
  }
}

