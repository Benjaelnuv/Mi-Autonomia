import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import 'logica_rompecabezas.dart';

/// Minijuego de rompecabezas visual por 2 toques (sin arrastre obligatorio):
/// toca dos piezas para intercambiarlas de lugar hasta ordenarlas del 1 al N.
class PantallaRompecabezas extends StatefulWidget {
  const PantallaRompecabezas({super.key});

  @override
  State<PantallaRompecabezas> createState() => _EstadoPantallaRompecabezas();
}

class _EstadoPantallaRompecabezas extends State<PantallaRompecabezas> {
  int _indiceEscena = 0;
  int _semilla = 1;
  late EstadoRompecabezas _estado = EstadoRompecabezas(
    kEscenasRompecabezas[0],
    semilla: _semilla,
  );
  ({int origen, int destino})? _pista;
  bool _verModelo = false;
  bool _celebro = false;

  EscenaRompecabezas get _escena => kEscenasRompecabezas[_indiceEscena];

  void _cambiarEscena(int idx) {
    HapticFeedback.selectionClick();
    setState(() {
      _indiceEscena = idx;
      _semilla = 1;
      _estado = EstadoRompecabezas(
        kEscenasRompecabezas[idx],
        semilla: _semilla,
      );
      _pista = null;
      _celebro = false;
    });
  }

  void _mezclar() {
    HapticFeedback.selectionClick();
    setState(() {
      _semilla++;
      _estado.mezclar(semilla: _semilla);
      _pista = null;
      _celebro = false;
    });
  }

  void _tocarPieza(int pos) {
    HapticFeedback.selectionClick();
    setState(() {
      _estado.tocarPosicion(pos);
      _pista = null;
    });
    if (_estado.resuelto && !_celebro) {
      _celebro = true;
      HapticFeedback.mediumImpact();
      unawaited(
        TtsService.instancia.hablar(
          '¡Felicitaciones! Ordenaste todo el rompecabezas.',
        ),
      );
    }
  }

  void _mostrarPista() {
    HapticFeedback.selectionClick();
    setState(() => _pista = _estado.obtenerPista());
  }

  @override
  Widget build(BuildContext context) {
    final verde = const Color(0xFF047857);
    final orden = _estado.orden;
    final total = orden.length;
    final enSuLugar = _estado.piezasEnSuLugar;
    final listaObjetivo = _escena.piezas;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rompecabezas'),
        backgroundColor: verde,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Escuchar instrucciones',
            icon: const Icon(Icons.volume_up_rounded),
            onPressed: () => TtsService.instancia.hablar(
              'Toca una pieza y luego otra para cambiarlas de lugar y ordenarlas del 1 al $total.',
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
              'Toca dos piezas para cambiarlas de lugar hasta ordenarlas del 1 al N:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < kEscenasRompecabezas.length; i++)
                  ChoiceChip(
                    key: Key('puzzle_escena_$i'),
                    label: Text(
                      '${kEscenasRompecabezas[i].titulo} (${kEscenasRompecabezas[i].dificultad})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    selected: _indiceEscena == i,
                    onSelected: (_) => _cambiarEscena(i),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: verde.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: verde.withValues(alpha: 0.4)),
              ),
              child: NoSplitText(
                'Piezas en su lugar: $enSuLugar de $total · Toques: ${_estado.movimientos}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (_estado.resuelto) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('puzzle_ganaste_banner'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kGreen.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kGreen, width: 2),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.celebration_rounded, color: kGreen, size: 28),
                    SizedBox(width: 8),
                    Expanded(
                      child: NoSplitText(
                        '¡Rompecabezas completo! Excelente trabajo.',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_pista != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD97706), width: 1.5),
                ),
                child: NoSplitText(
                  'Pista: intercambia las dos piezas doradas (va en el lugar ${_pista!.destino + 1}).',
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
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _escena.columnas,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.95,
                  ),
                  itemCount: total,
                  itemBuilder: (context, pos) {
                    final pieza = orden[pos];
                    final esPista =
                        _pista != null &&
                        (_pista!.origen == pos || _pista!.destino == pos);
                    final seleccionada = _estado.posicionSeleccionada == pos;
                    final enSitio = pieza.id == pos;

                    final bordeColor = seleccionada
                        ? kBlue
                        : esPista
                        ? const Color(0xFFD97706)
                        : enSitio
                        ? kGreen
                        : Theme.of(context).dividerColor;

                    return Material(
                      color: esPista
                          ? const Color(0xFFFEF3C7)
                          : pieza.color.withValues(alpha: 0.14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: bordeColor,
                          width: (seleccionada || esPista || enSitio) ? 3 : 1.5,
                        ),
                      ),
                      child: InkWell(
                        key: Key('puzzle_pieza_$pos'),
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _tocarPieza(pos),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: pieza.color,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${pieza.id + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (enSitio)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: kGreen,
                                      size: 20,
                                    ),
                                ],
                              ),
                              const Spacer(),
                              Icon(pieza.icono, size: 34, color: pieza.color),
                              const SizedBox(height: 4),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    pieza.etiqueta,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: contentColor(context),
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                BotonArmonioso(
                  key: const Key('puzzle_pista_btn'),
                  texto: 'Pista',
                  icono: Icons.lightbulb_rounded,
                  color: const Color(0xFFB45309),
                  variante: VarianteBoton.tonal,
                  expandir: false,
                  compacto: true,
                  alTocar: _mostrarPista,
                ),
                BotonArmonioso(
                  key: const Key('puzzle_modelo_btn'),
                  texto: _verModelo ? 'Ocultar modelo' : 'Ver modelo',
                  icono: Icons.visibility_rounded,
                  color: kBlue,
                  variante: VarianteBoton.tonal,
                  expandir: false,
                  compacto: true,
                  alTocar: () => setState(() => _verModelo = !_verModelo),
                ),
                BotonArmonioso(
                  key: const Key('puzzle_mezclar_btn'),
                  texto: 'Mezclar',
                  icono: Icons.shuffle_rounded,
                  color: verde,
                  variante: VarianteBoton.contorno,
                  expandir: false,
                  compacto: true,
                  alTocar: _mezclar,
                ),
              ],
            ),
            if (_verModelo) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const NoSplitText(
                        'Orden correcto:',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final p in listaObjetivo)
                            Chip(
                              avatar: CircleAvatar(
                                backgroundColor: p.color,
                                child: Text(
                                  '${p.id + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              label: Text(p.etiqueta),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
