import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../services/voz/tts_service.dart';
import 'no_split_text.dart';

/// Tarjeta con un texto y el botón "🔊 Escuchar" que lo lee en voz alta.
/// Toda información importante de la app va en una de estas.
class SpeakableCard extends StatelessWidget {
  const SpeakableCard({
    super.key,
    required this.texto,
    this.titulo,
    this.icono,
    this.textoParaVoz,
    this.hablar,
    this.color,
    this.child,
  });

  final String? titulo;
  final String texto;
  final Widget? icono;

  /// Lo que lee la voz si es distinto a lo que se ve.
  final String? textoParaVoz;

  /// Voz inyectable (pruebas). Por defecto [TtsService].
  final Hablar? hablar;
  final Color? color;
  final Widget? child;

  static const etiquetaBoton = '🔊 Escuchar';

  @override
  Widget build(BuildContext context) {
    final voz = hablar ?? TtsService.instancia.hablar;
    final paraLeer = textoParaVoz ?? [?titulo, texto].join('. ');
    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.e16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icono != null || titulo != null)
              Row(
                children: [
                  if (icono != null) ...[
                    icono!,
                    const SizedBox(width: AppTokens.e12),
                  ],
                  if (titulo != null)
                    Expanded(
                      child: NoSplitText(
                        titulo!,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            if (icono != null || titulo != null)
              const SizedBox(height: AppTokens.e8),
            NoSplitText(
              texto,
              style: const TextStyle(fontSize: AppTokens.letraCuerpo),
            ),
            if (child != null) ...[
              const SizedBox(height: AppTokens.e12),
              child!,
            ],
            const SizedBox(height: AppTokens.e12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => voz(paraLeer),
                child: Semantics(
                  label: 'Escuchar',
                  excludeSemantics: true,
                  child: const NoSplitText(etiquetaBoton),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
