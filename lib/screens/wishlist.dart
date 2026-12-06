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
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/celebracion_logro.dart';
import '../shared/widgets/contador_animado.dart';

part 'wishlist_hojas.dart';

part 'wishlist_graficos.dart';
part 'wishlist_deseos_widgets.dart';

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
