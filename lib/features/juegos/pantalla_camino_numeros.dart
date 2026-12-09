import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import 'logica_camino_numeros.dart';

/// Minijuego accesible "Camino de números" (inspirado en Zip):
/// el usuario toca las casillas en orden para unir del 1 al N pasando por
/// toda la cuadrícula, con botones grandes de Deshacer, Pista y Reiniciar.
class PantallaCaminoNumeros extends StatefulWidget {
  const PantallaCaminoNumeros({super.key});

  @override
  State<PantallaCaminoNumeros> createState() => _EstadoPantallaCaminoNumeros();
}

class _EstadoPantallaCaminoNumeros extends State<PantallaCaminoNumeros> {
  int _indiceNivel = 0;
  late EstadoCaminoNumeros _estado = EstadoCaminoNumeros(kNivelesCaminoNumeros[0]);
  int? _celdaPista;
  String? _mensajePista;
  bool _celebro = false;

  NivelCaminoNumeros get _nivel => kNivelesCaminoNumeros[_indiceNivel];

  void _cambiarNivel(int idx) {
    HapticFeedback.selectionClick();
    setState(() {
      _indiceNivel = idx;
      _estado = EstadoCaminoNumeros(kNivelesCaminoNumeros[idx]);
      _celdaPista = null;
      _mensajePista = null;
      _celebro = false;
    });
  }

  void _tocarCelda(int celda) {
    final cambio = _estado.tocarCelda(celda);
    if (!cambio) {
      if (_estado.ultimoAviso != null) {
        HapticFeedback.heavyImpact();
        setState(() => _mensajePista = _estado.ultimoAviso);
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _celdaPista = null;
      _mensajePista = null;
    });
    if (_estado.resuelto && !_celebro) {
      _celebro = true;
      HapticFeedback.mediumImpact();
      unawaited(
        TtsService.instancia.hablar(
          '¡Excelente! Completaste el camino de números.',
        ),
      );
    }
  }

  void _deshacer() {
    if (!_estado.deshacer()) return;
    HapticFeedback.selectionClick();
    setState(() {
      _celdaPista = null;
      _mensajePista = null;
      _celebro = false;
    });
  }

  void _reiniciar() {
    HapticFeedback.selectionClick();
    setState(() {
      _estado.reiniciar();
      _celdaPista = null;
      _mensajePista = null;
      _celebro = false;
    });
  }

  void _pedirPista() {
    HapticFeedback.selectionClick();
    final sig = _estado.siguientePista();
    if (sig != null) {
      setState(() {
        _celdaPista = sig;
        _mensajePista = 'Toca la casilla dorada para continuar.';
      });
    } else if (_estado.resuelto) {
      setState(() => _mensajePista = '¡Ya terminaste este nivel!');
    } else {
      setState(() {
        _celdaPista = null;
        _mensajePista =
            'El último tramo cerró el camino. Toca «Deshacer» para volver un paso.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final azul = const Color(0xFF1D4ED8);
    final pasos = _estado.camino.length;
    final total = _nivel.totalCeldas;
    final tieneSiguiente = _indiceNivel + 1 < kNivelesCaminoNumeros.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Camino de números'),
        backgroundColor: azul,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Escuchar instrucciones',
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () => TtsService.instancia.hablar(
              'Toca las casillas vecinas en orden desde el 1 hasta el ${_nivel.numeroMaximo}, llenando todo el tablero.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            const NoSplitText(
              'Une los números en orden pasando por todas las casillas:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < kNivelesCaminoNumeros.length; i++)
                  ChoiceChip(
                    key: Key('camino_nivel_$i'),
                    label: Text(
                      '${kNivelesCaminoNumeros[i].nombre} (${kNivelesCaminoNumeros[i].dificultad})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    selected: _indiceNivel == i,
                    onSelected: (_) => _cambiarNivel(i),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: azul.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.route_rounded, color: isDark ? Colors.white : azul),
                  const SizedBox(width: 8),
                  Expanded(
                    child: NoSplitText(
                      'Casillas cubiertas: $pasos de $total · Siguiente meta: '
                      '${_estado.resuelto ? "¡Completa!" : _estado.siguienteNumeroEsperado <= _nivel.numeroMaximo ? _estado.siguienteNumeroEsperado : "Llenar tablero"}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_estado.resuelto) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('camino_ganaste_banner'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kGreen.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kGreen, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.celebration_rounded, color: kGreen, size: 28),
                        SizedBox(width: 8),
                        Expanded(
                          child: NoSplitText(
                            '¡Nivel completado! Muy bien.',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (tieneSiguiente) ...[
                      const SizedBox(height: 10),
                      BotonArmonioso(
                        key: const Key('camino_siguiente_btn'),
                        texto: 'Siguiente nivel',
                        icono: Icons.arrow_forward_rounded,
                        color: kGreen,
                        variante: VarianteBoton.primario,
                        compacto: true,
                        alTocar: () => _cambiarNivel(_indiceNivel + 1),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_mensajePista != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD97706), width: 1.5),
                ),
                child: NoSplitText(
                  _mensajePista!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF78350F),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _nivel.tamano,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: total,
                    itemBuilder: (context, idx) {
                      final ordenEnCamino = _estado.camino.indexOf(idx);
                      final visitada = ordenEnCamino >= 0;
                      final esActual = idx == _estado.ultimaCelda;
                      final esPista = idx == _celdaPista;
                      final disponible = _estado.puedeAvanzarA(idx);
                      final punto = _nivel.puntosControl[idx];

                      Color fondo;
                      if (esActual) {
                        fondo = azul;
                      } else if (visitada) {
                        fondo = const Color(0xFF0284C7);
                      } else if (esPista) {
                        fondo = const Color(0xFFF59E0B);
                      } else if (disponible) {
                        fondo = isDark
                            ? const Color(0xFF1E3A5F)
                            : const Color(0xFFDBEAFE);
                      } else {
                        fondo = surfaceColor(context);
                      }

                      final colorBorde = esPista
                          ? const Color(0xFFB45309)
                          : (disponible && !visitada)
                          ? azul
                          : (visitada ? azul : Theme.of(context).dividerColor);

                      return Semantics(
                        button: true,
                        label: punto != null
                            ? 'Número $punto'
                            : 'Casilla ${idx + 1}',
                        child: Material(
                          color: fondo,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: colorBorde,
                              width: (esActual || esPista || disponible) ? 2.5 : 1.2,
                            ),
                          ),
                          child: InkWell(
                            key: Key('camino_celda_$idx'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _tocarCelda(idx),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: punto != null
                                    ? Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: visitada
                                              ? Colors.white
                                              : azul,
                                        ),
                                        child: Text(
                                          '$punto',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                            color: visitada ? azul : Colors.white,
                                          ),
                                        ),
                                      )
                                    : Icon(
                                        esActual
                                            ? Icons.my_location_rounded
                                            : visitada
                                            ? Icons.circle
                                            : (esPista
                                                  ? Icons.lightbulb_rounded
                                                  : Icons.add_rounded),
                                        size: visitada && !esActual ? 16 : 22,
                                        color: visitada
                                            ? Colors.white
                                            : (esPista
                                                  ? Colors.white
                                                  : (disponible
                                                        ? azul
                                                        : Colors.transparent)),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                BotonArmonioso(
                  key: const Key('camino_deshacer_btn'),
                  texto: 'Deshacer',
                  icono: Icons.undo_rounded,
                  color: azul,
                  variante: VarianteBoton.tonal,
                  expandir: false,
                  compacto: true,
                  alTocar: _estado.camino.length > 1 ? _deshacer : null,
                ),
                BotonArmonioso(
                  key: const Key('camino_pista_btn'),
                  texto: 'Pista',
                  icono: Icons.lightbulb_rounded,
                  color: const Color(0xFFB45309),
                  variante: VarianteBoton.tonal,
                  expandir: false,
                  compacto: true,
                  alTocar: _pedirPista,
                ),
                BotonArmonioso(
                  key: const Key('camino_reiniciar_btn'),
                  texto: 'Reiniciar',
                  icono: Icons.refresh_rounded,
                  color: kRed,
                  variante: VarianteBoton.contorno,
                  expandir: false,
                  compacto: true,
                  alTocar: _reiniciar,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
