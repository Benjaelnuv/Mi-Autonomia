part of 'entretenimiento.dart';

// ============================================================================
// TARJETA DE SEGURIDAD SOS: ¿TE SIENTES PERDIDO?
// ============================================================================
class _TarjetaSOSPerdido extends StatelessWidget {
  const _TarjetaSOSPerdido();

  String get emergencyPhone {
    final phone = appState.emergencyPhone?.trim();
    if (phone == null || !RegExp(r'^[0-9]{4,15}$').hasMatch(phone)) {
      return '133';
    }
    return phone;
  }

  void _mostrarDialogoPerdido(BuildContext context) {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.shield_rounded, color: Color(0xFFD97706), size: 30),
            SizedBox(width: 8),
            Text('¡Mantén la calma!'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sigue estos pasos con tranquilidad:',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const _PasoSos(
                numero: '1',
                texto: 'Quédate en un lugar iluminado y concurrido.',
              ),
              const SizedBox(height: 8),
              const _PasoSos(
                numero: '2',
                texto: 'Busca a un guardia de Metro o Carabinero.',
              ),
              const SizedBox(height: 8),
              const _PasoSos(
                numero: '3',
                texto: 'Muestra esta pantalla con tu dirección guardada.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mi información de apoyo:',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nombre: ${appState.username ?? "Usuario"}\nCiudad: Santiago, Providencia\nContacto seguro: $emergencyPhone',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Entendido',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF59E0B), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFFD97706),
                child: Icon(Icons.help_rounded, color: Colors.white, size: 26),
              ),
              SizedBox(width: 12),
              Expanded(
                child: NoSplitText(
                  '¿Te sientes perdido o desorientado?',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const NoSplitText(
            'Estás seguro. Toca un botón para pedir ayuda o ver qué hacer.',
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF78350F),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          BotonArmonioso(
            texto: 'Mostrar "Necesito ayuda"',
            icono: Icons.sos_rounded,
            variante: VarianteBoton.peligro,
            alTocar: () {
              HapticFeedback.heavyImpact();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => const PantallaAuxilioSos(),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          BotonArmonioso(
            texto: 'Abrir pictogramas con voz',
            icono: Icons.record_voice_over,
            color: const Color(0xFF0284C7),
            variante: VarianteBoton.primario,
            alTocar: () => abrirPictograma(
              context,
              categoria: CategoriaPictograma.emocionSalud,
              pictogramaId: 'necesito_ayuda',
            ),
          ),
          const SizedBox(height: 10),
          // La llamada está en la pantalla SOS (segundo botón): aquí no se
          // llama con un solo toque (Fase F1).
          BotonArmonioso(
            texto: 'Qué hacer',
            icono: Icons.info_outline,
            color: const Color(0xFFB45309),
            variante: VarianteBoton.primario,
            compacto: true,
            alTocar: () => _mostrarDialogoPerdido(context),
          ),
          const SizedBox(height: 10),
          // Seguridad digital: "Esta pantalla me pide dinero o tarjeta".
          BotonArmonioso(
            texto: 'Una pantalla me pide dinero',
            icono: Icons.phonelink_lock_rounded,
            color: const Color(0xFF92400E),
            variante: VarianteBoton.tonal,
            compacto: true,
            alTocar: () {
              HapticFeedback.heavyImpact();
              abrirPictograma(
                context,
                categoria: CategoriaPictograma.emocionSalud,
                pictogramaId: 'seguridad_digital',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PasoSos extends StatelessWidget {
  const _PasoSos({required this.numero, required this.texto});
  final String numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: const Color(0xFFD97706),
          child: Text(
            numero,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(texto, style: const TextStyle(fontSize: 16))),
      ],
    );
  }
}

// ============================================================================
// TARJETA DE LUGAR / SALIDA
// ============================================================================
class _TarjetaLugar extends StatelessWidget {
  const _TarjetaLugar({
    required this.nombre,
    required this.comuna,
    required this.metro,
    required this.icono,
    required this.colorIcono,
    required this.descripcion,
    required this.accesibilidad,
    this.enlaces = const [],
  });

  final String nombre;
  final String comuna;
  final String metro;
  final IconData icono;
  final Color colorIcono;
  final String descripcion;
  final String accesibilidad;

  /// Atajos al comunicador de pictogramas (categoría Transporte).
  final List<_EnlacePictograma> enlaces;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: colorIcono.withValues(alpha: 0.15),
                  child: Icon(icono, color: colorIcono, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        nombre,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      NoSplitText(
                        '$comuna · $metro',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NoSplitText(descripcion, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.accessibility_new_rounded, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: NoSplitText(
                      accesibilidad,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _BotonEscuchar(texto: '$nombre. $descripcion Cómo llegar: $metro.'),
            if (enlaces.isNotEmpty) ...[
              const SizedBox(height: 10),
              const NoSplitText(
                'Cómo llegar:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final enlace in enlaces) _ChipPictograma(enlace: enlace),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// TARJETA DE ACTIVIDAD DE OCIO / VIDEOJUEGO
// ============================================================================
class _TarjetaActividadOcio extends StatelessWidget {
  const _TarjetaActividadOcio({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.tipo,
    required this.consejo,
  });

  final String titulo;
  final IconData icono;
  final Color color;
  final String tipo;
  final String consejo;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(icono, color: color, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        titulo,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      NoSplitText(
                        tipo,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NoSplitText(consejo, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 10),
            _BotonEscuchar(texto: '$titulo. $consejo'),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PUENTE TIEMPO LIBRE ➔ PICTOGRAMAS DE TRANSPORTE (Parte 3.2)
// ============================================================================
enum _EnlacePictograma {
  metroL1('Ver pictograma Metro Línea 1', '🔴', 'metro_l1', Color(0xFFD32F2F)),
  metroL6('Ver pictograma Metro Línea 6', '🟣', 'metro_l6', Color(0xFF7B1FA2)),
  micro('Ver pictograma micro Red', '🚌', 'micro_red', Color(0xFFC62828)),
  bip('Tarjeta Bip', '💳', 'tarjeta_bip', Color(0xFF1565C0));

  const _EnlacePictograma(this.texto, this.emoji, this.pictogramaId, this.color);

  final String texto;
  final String emoji;
  final String pictogramaId;
  final Color color;
}

class _ChipPictograma extends StatelessWidget {
  const _ChipPictograma({required this.enlace});

  final _EnlacePictograma enlace;

  @override
  Widget build(BuildContext context) {
    return BotonFisicoSpring(
      haptico: false,
      child: OutlinedButton(
        onPressed: () => abrirPictograma(
          context,
          categoria: CategoriaPictograma.transporte,
          pictogramaId: enlace.pictogramaId,
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          side: BorderSide(color: enlace.color, width: 2),
          backgroundColor: enlace.color.withValues(alpha: 0.08),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(enlace.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Flexible(
              child: NoSplitText(
                enlace.texto,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: enlace.color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MONEDA LÚDICA DE RECOMPENSA (Parte 5.3)
// Se desbloquea al completar una rutina o todas las tareas del día: una
// dinámica segura que reemplaza la tentación de apps de apuestas.
// ============================================================================
class _TarjetaMonedaPremio extends StatelessWidget {
  const _TarjetaMonedaPremio();

  bool get _desbloqueada =>
      appState.algunaRutinaCompletadaHoy ||
      (appState.tasksTodayCount > 0 &&
          appState.tasksDone == appState.tasksTodayCount);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final desbloqueada = _desbloqueada;
        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFD4AF37), width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: desbloqueada
                ? const Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.emoji_events_rounded,
                              color: Color(0xFFD4AF37), size: 30),
                          SizedBox(width: 10),
                          Expanded(
                            child: NoSplitText(
                              'Moneda de premio',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6),
                      NoSplitText(
                        '¡Cumpliste tu rutina! Lanza la moneda para celebrar. '
                        'Es solo un juego: aquí no se apuesta plata.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                      SizedBox(height: 10),
                      CoinFlipWidget(diametro: 150),
                    ],
                  )
                : const Row(
                    children: [
                      Opacity(
                        opacity: 0.45,
                        child: SpriteMoneda(size: 52, animate: false),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NoSplitText(
                              'Moneda de premio',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 2),
                            NoSplitText(
                              'Completa una rutina o tus tareas de hoy para lanzarla.',
                              style: TextStyle(fontSize: 15),
                            ),
                          ],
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
