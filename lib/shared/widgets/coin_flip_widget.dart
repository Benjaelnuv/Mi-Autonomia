import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/state.dart';

class CoinFlipWidget extends StatefulWidget {
  final double diametro;

  const CoinFlipWidget({super.key, this.diametro = 200});

  @override
  State<CoinFlipWidget> createState() => _CoinFlipWidgetState();
}

class _CoinFlipWidgetState extends State<CoinFlipWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rotacion;
  late Animation<double> _elevacion;
  late Animation<double> _escala;

  // Estado: empieza mostrando USS (true), luego pasa a APM (false)
  bool _mostrarUSS = true;
  bool _lanzando = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400), // Tiempo de vuelo
    );

    // Animación de rotación: 5 medias vueltas (180° x 5) hacia adelante
    // cambiando de cara de forma natural y siempre al derecho.
    _rotacion = Tween<double>(begin: 0, end: 5 * pi).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
    );

    // Animación de salto en el aire (parábola: sube 80px y vuelve a caer)
    _elevacion = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: -90).chain(CurveTween(curve: Curves.easeOutQuad)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: -90, end: 0).chain(CurveTween(curve: Curves.easeInQuad)),
        weight: 50,
      ),
    ]).animate(_controller);

    // Efecto de zoom en el aire
    _escala = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 1.15), weight: 50),
      TweenSequenceItem(tween: Tween<double>(begin: 1.15, end: 1.0), weight: 50),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _lanzarMoneda() async {
    if (_lanzando) return;

    // Regla de Oro 3: con "Reducir movimiento" la moneda cambia de cara sin
    // girar ni saltar (se mantiene la vibración como respuesta).
    if (appState.accessibilityReduceMotion) {
      HapticFeedback.mediumImpact();
      setState(() => _mostrarUSS = !_mostrarUSS);
      return;
    }

    setState(() => _lanzando = true);
    HapticFeedback.mediumImpact(); // Vibración al lanzar

    await _controller.forward(from: 0);
    if (!mounted) return;

    // Al terminar las 5 medias vueltas, fijamos la nueva cara y reiniciamos el
    // ángulo a 0 para que la moneda nunca quede invertida ni en espejo.
    setState(() {
      _mostrarUSS = !_mostrarUSS;
      _lanzando = false;
      _controller.value = 0;
    });

    HapticFeedback.heavyImpact(); // Vibración al caer en la mesa
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Área de lanzamiento con sombra de suelo
        GestureDetector(
          onTap: _lanzarMoneda,
          child: SizedBox(
            height: widget.diametro + 110,
            width: widget.diametro + 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 1. Sombra en el suelo (se expande al subir)
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final progresoSalto = (-_elevacion.value / 90).clamp(0.0, 1.0);
                    return Positioned(
                      bottom: 15,
                      child: Container(
                        width: widget.diametro * (0.8 + 0.3 * progresoSalto),
                        height: 24 * (0.6 + 0.4 * progresoSalto),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: Colors.black.withValues(
                            alpha: 0.35 - 0.2 * progresoSalto,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: 0.25 - 0.15 * progresoSalto,
                              ),
                              blurRadius: 10 + 16 * progresoSalto,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // 2. La Moneda girando en el aire (siempre al derecho)
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final anguloActual = _rotacion.value;
                    final fase = cos(anguloActual);
                    final viendoFrente = fase >= 0;
                    final caraEsUSS = viendoFrente ? _mostrarUSS : !_mostrarUSS;

                    return Transform.translate(
                      offset: Offset(0, _elevacion.value),
                      child: Transform.scale(
                        scale: _escala.value,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0015)
                            ..rotateY(viendoFrente ? anguloActual : (anguloActual + pi)),
                          child: _CaraMonedaAmigable(
                            diametro: widget.diametro,
                            esCaraUSS: caraEsUSS,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Botón grande y accesible para tocar
        SizedBox(
          width: 240,
          height: 60,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D2B45),
              foregroundColor: Colors.white,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            ),
            icon: const Icon(Icons.touch_app_rounded, size: 30, color: Color(0xFFFFD700)),
            label: Text(
              _lanzando
                  ? '¡Girando!'
                  : (_mostrarUSS ? 'Girar moneda' : 'Girar otra vez'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            onPressed: _lanzando ? null : _lanzarMoneda,
          ),
        ),
      ],
    );
  }
}

/// Diseño amigable y brillante de la moneda de premio (siempre legible y al derecho).
class _CaraMonedaAmigable extends StatelessWidget {
  const _CaraMonedaAmigable({
    required this.diametro,
    required this.esCaraUSS,
  });

  final double diametro;
  final bool esCaraUSS;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diametro,
      height: diametro,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3B0), Color(0xFFF59E0B), Color(0xFFB45309)],
        ),
        border: Border.all(color: const Color(0xFF92400E), width: 4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(diametro * 0.08),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: esCaraUSS
                ? const [Color(0xFF1E3A8A), Color(0xFF0F172A)]
                : const [Color(0xFF7E22CE), Color(0xFF4C1D95)],
          ),
          border: Border.all(color: const Color(0xFFFDE68A), width: 3),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  esCaraUSS ? Icons.stars_rounded : Icons.favorite_rounded,
                  size: diametro * 0.34,
                  color: const Color(0xFFFDE047),
                ),
                const SizedBox(height: 4),
                Text(
                  esCaraUSS ? '¡MUY BIEN!' : 'MI LOGRO',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: diametro * 0.105,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  esCaraUSS ? 'Mi Autonomía' : 'Apertura para el Mañana',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: diametro * 0.065,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFFDE68A),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Incrustamos los SVGs de alta definición
const String svgCaraUSS = r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400"><defs><linearGradient id="bordeOroUSS" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="#f5e08b"/><stop offset="50%" stop-color="#d4af37"/><stop offset="100%" stop-color="#aa820a"/></linearGradient><radialGradient id="centroOroUSS" cx="40%" cy="35%" r="65%"><stop offset="0%" stop-color="#ffeb99"/><stop offset="50%" stop-color="#dfb755"/><stop offset="100%" stop-color="#b8891d"/></radialGradient></defs><circle cx="200" cy="200" r="195" fill="url(#bordeOroUSS)" stroke="#8c6a0c" stroke-width="4"/><circle cx="200" cy="200" r="172" fill="#0d2b45" stroke="#7a5c0b" stroke-width="4"/><path id="curveTop" d="M 65 200 A 135 135 0 0 1 335 200" fill="none"/><text font-family="'Times New Roman', serif" font-weight="bold" font-size="24" fill="#ffffff" letter-spacing="4"><textPath href="#curveTop" startOffset="50%" text-anchor="middle">RAZON • VERDAD • VIRTUD</textPath></text><text x="200" y="348" font-family="'Times New Roman', serif" font-weight="bold" font-size="34" fill="#ffffff" text-anchor="middle" letter-spacing="4">1989</text><circle cx="200" cy="200" r="135" fill="url(#centroOroUSS)" stroke="#7a5c0b" stroke-width="3"/><g fill="#0d2b45"><path d="M 193 270 L 193 180 Q 185 160 170 145 L 180 140 Q 195 155 197 175 L 203 175 Q 205 155 220 140 L 230 145 Q 215 160 207 180 L 207 270 Q 220 280 240 285 L 160 285 Q 180 280 193 270 Z"/><circle cx="160" cy="150" r="12"/><circle cx="240" cy="150" r="12"/><circle cx="200" cy="130" r="14"/><circle cx="140" cy="175" r="10"/><circle cx="260" cy="175" r="10"/><circle cx="175" cy="185" r="9"/><circle cx="225" cy="185" r="9"/><circle cx="200" cy="105" r="11"/><circle cx="170" cy="115" r="10"/><circle cx="230" cy="115" r="10"/></g></svg>''';

const String svgCaraAPM = r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400"><defs><linearGradient id="bordeOroAPM" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="#f5e08b"/><stop offset="30%" stop-color="#d4af37"/><stop offset="70%" stop-color="#aa820a"/><stop offset="100%" stop-color="#ffd966"/></linearGradient><radialGradient id="centroOroAPM" cx="40%" cy="35%" r="65%"><stop offset="0%" stop-color="#ffeb99"/><stop offset="45%" stop-color="#dfb755"/><stop offset="100%" stop-color="#b8891d"/></radialGradient></defs><circle cx="200" cy="200" r="195" fill="url(#bordeOroAPM)" stroke="#8c6a0c" stroke-width="4"/><circle cx="200" cy="200" r="172" fill="#0d2b45" stroke="#7a5c0b" stroke-width="4"/><circle cx="48" cy="200" r="10" fill="url(#bordeOroAPM)"/><circle cx="352" cy="200" r="10" fill="url(#bordeOroAPM)"/><circle cx="200" cy="200" r="148" fill="url(#centroOroAPM)" stroke="#7a5c0b" stroke-width="3"/><path d="M 200 130 C 160 80, 95 120, 115 180 C 130 220, 200 265, 200 265 C 200 265, 270 220, 285 180 C 305 120, 240 80, 200 130 Z" fill="#7b1fa2"/><path d="M 255 155 C 235 145, 195 160, 175 190 C 190 185, 220 180, 250 195 C 265 185, 265 165, 255 155 Z" fill="url(#centroOroAPM)"/><path d="M 145 205 C 165 215, 205 200, 225 170 C 210 175, 180 180, 150 165 C 135 175, 135 195, 145 205 Z" fill="url(#centroOroAPM)"/><text x="200" y="305" font-family="Arial, sans-serif" font-weight="900" font-size="34" fill="#1b1c1d" text-anchor="middle" letter-spacing="3">APM</text><text x="200" y="325" font-family="Arial, sans-serif" font-weight="bold" font-size="12" fill="#1b1c1d" text-anchor="middle" letter-spacing="1">APERTURA PARA EL MAÑANA</text></svg>''';