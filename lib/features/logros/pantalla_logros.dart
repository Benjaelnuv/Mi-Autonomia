import 'package:flutter/material.dart';
import '../../services/voz/tts_service.dart';

import '../../core/state.dart';
import '../../core/theme.dart';
import '../../screens/health.dart';
import '../../shared/base/no_split_text.dart';
import '../mi_dia/adaptivo.dart';
import 'datos_logros.dart';
import 'logica_logros.dart';
import 'servicio_logros.dart';
import 'trofeo.dart';

/// "Vitrina" de logros. Se abre desde el botón "Logros" de Mi día.
/// Todo es local y acumulativo: no hay rachas que se pierdan ni rankings.
class PantallaLogros extends StatefulWidget {
  const PantallaLogros({super.key, this.servicio, this.hablar});

  /// Inyectable para pruebas; por defecto el servicio de la app.
  final ServicioLogros? servicio;
  final Future<void> Function(String texto)? hablar;

  @override
  State<PantallaLogros> createState() => _EstadoPantallaLogros();
}

class _EstadoPantallaLogros extends State<PantallaLogros> {

  ServicioLogros? get _servicio => widget.servicio ?? ServicioLogros.instancia;

  Future<void> _hablar(String texto) async {
    try {
      final externo = widget.hablar;
      if (externo != null) return await externo(texto);
      await TtsService.instancia.hablar(texto);
    } catch (_) {
      // Sin voz, el texto sigue en pantalla.
    }
  }

  Future<void> _pararVoz() async {
    try {
      await TtsService.instancia.detener();
    } catch (_) {
      // Sin voz no hay nada que detener.
    }
  }

  @override
  void dispose() {
    _pararVoz();
    super.dispose();
  }

  Future<void> _irARegistrarAgua() async {
    if (!await PantallaSalud.verificarAcceso(context)) return;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PantallaSalud()),
    );
  }

  void _abrirDetalle(Logro logro, int valor) {
    showSheet<void>(
      context,
      _DetalleLogro(logro: logro, valor: valor, onEscuchar: _hablar),
    );
  }

  @override
  Widget build(BuildContext context) {
    final servicio = _servicio;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis logros'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        top: false,
        child: servicio == null
            ? _contenido(context, const {})
            : ListenableBuilder(
                listenable: servicio,
                builder: (context, _) =>
                    _contenido(context, servicio.valores()),
              ),
      ),
    );
  }

  Widget _contenido(BuildContext context, Map<String, int> valores) {
    final puntos = puntosTotales(valores);
    final todosSinEmpezar = catalogoLogros.every(
      (l) => tierDesdeProgreso(l.umbrales, valores[l.id] ?? 0) == null,
    );
    // Primero los más cercanos al siguiente tier; los completados al final.
    final orden = [...catalogoLogros]
      ..sort((a, b) {
        double clave(Logro l) {
          final v = valores[l.id] ?? 0;
          if (siguienteTier(tierDesdeProgreso(l.umbrales, v)) == null) {
            return -1;
          }
          return fraccionProgreso(l.umbrales, v);
        }

        return clave(b).compareTo(clave(a));
      });

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EncabezadoLiga(
                  puntos: puntos,
                  onEscuchar: () => _hablar(resumenLiga(puntos)),
                ),
                const SizedBox(height: 16),
                if (todosSinEmpezar) ...[
                  NoSplitText(
                    'Aún no tienes trofeos. ¿Empezamos con un vaso de agua?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: contentColor(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _irARegistrarAgua,
                    icon: const Icon(Icons.local_drink_rounded, size: 28),
                    label: const NoSplitText(
                      'Registrar agua',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4ED8),
                      minimumSize: Size(
                        double.infinity,
                        altoMinimoTactil(context, principal: true),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverLayoutBuilder(
            builder: (context, restricciones) {
              final columnas = columnasRejilla(
                context,
                anchoMinimoCelda: 170,
                anchoDisponible: restricciones.crossAxisExtent,
              );
              final filas = (orden.length / columnas).ceil();
              return SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var fila = 0; fila < filas; fila++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: IntrinsicHeightFree(
                          children: [
                            for (var c = 0; c < columnas; c++)
                              if (fila * columnas + c < orden.length)
                                TarjetaLogro(
                                  logro: orden[fila * columnas + c],
                                  valor:
                                      valores[orden[fila * columnas + c].id] ??
                                      0,
                                  onTap: () => _abrirDetalle(
                                    orden[fila * columnas + c],
                                    valores[orden[fila * columnas + c].id] ?? 0,
                                  ),
                                )
                              else
                                const SizedBox.shrink(),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Fila de celdas de igual ancho y alto natural (sin IntrinsicHeight).
class IntrinsicHeightFree extends StatelessWidget {
  const IntrinsicHeightFree({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: 12),
        Expanded(child: children[i]),
      ],
    ],
  );
}

class _EncabezadoLiga extends StatelessWidget {
  const _EncabezadoLiga({required this.puntos, required this.onEscuchar});

  final int puntos;
  final VoidCallback onEscuchar;

  @override
  Widget build(BuildContext context) {
    final liga = ligaDesdePuntos(puntos);
    final siguiente = siguienteTier(liga);
    final texto = siguiente == null
        ? 'Completado'
        : '$puntos de ${kUmbralesLiga[siguiente.index]} puntos para ${siguiente.palabra}';
    final color = contentColor(context);
    return Semantics(
      container: true,
      label: 'Mi nivel: ${liga?.palabra ?? 'sin empezar'}. $texto',
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: appState.accessibilityHighContrast
                ? color
                : color.withValues(alpha: 0.2),
            width: 2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Trofeo(tier: liga, tamano: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: NoSplitText(
                      'Mi nivel: ${liga?.palabra ?? 'Sin empezar'}',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 12,
                  value: siguiente == null
                      ? 1
                      : (puntos / kUmbralesLiga[siguiente.index]).clamp(0.0, 1.0),
                ),
              ),
              const SizedBox(height: 8),
              NoSplitText(texto, style: TextStyle(fontSize: 16, color: color)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onEscuchar,
                icon: const Icon(Icons.volume_up_rounded, size: 26),
                label: const NoSplitText(
                  'Escuchar',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, altoMinimoTactil(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de un logro: trofeo, nombre, tier en palabras y progreso.
class TarjetaLogro extends StatelessWidget {
  const TarjetaLogro({
    super.key,
    required this.logro,
    required this.valor,
    required this.onTap,
  });

  final Logro logro;
  final int valor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tier = tierDesdeProgreso(logro.umbrales, valor);
    final progreso = textoProgreso(logro, valor);
    final color = contentColor(context);
    final reduce = appState.accessibilityReduceMotion;
    return Semantics(
      button: true,
      label: '${logro.nombre}, ${tier == null ? 'sin empezar' : 'tier ${tier.palabra}'}, $progreso',
      excludeSemantics: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: appState.accessibilityHighContrast
                ? color
                : color.withValues(alpha: 0.2),
            width: 2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnimatedScale(
                      scale: 1,
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      child: Trofeo(tier: tier, tamano: 56),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: NoSplitText(
                        logro.nombre,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                NoSplitText(
                  tier?.palabra ?? 'Sin empezar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: fraccionProgreso(logro.umbrales, valor),
                  ),
                ),
                const SizedBox(height: 6),
                NoSplitText(
                  progreso,
                  style: TextStyle(fontSize: 16, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetalleLogro extends StatelessWidget {
  const _DetalleLogro({
    required this.logro,
    required this.valor,
    required this.onEscuchar,
  });

  final Logro logro;
  final int valor;
  final Future<void> Function(String) onEscuchar;

  @override
  Widget build(BuildContext context) {
    final actual = tierDesdeProgreso(logro.umbrales, valor);
    final color = contentColor(context);
    final lectura = [
      logro.nombre,
      logro.descripcion,
      actual == null ? 'Aún sin empezar.' : 'Vas en ${actual.palabra}.',
      textoProgreso(logro, valor),
    ].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Trofeo(tier: actual, tamano: 64),
            const SizedBox(width: 12),
            Expanded(child: TituloHoja(logro.nombre)),
          ],
        ),
        const SizedBox(height: 8),
        Text(logro.descripcion, style: TextStyle(fontSize: 18, color: color)),
        const SizedBox(height: 12),
        for (final t in Tier.values)
          Semantics(
            label:
                '${t.palabra}: ${logro.umbrales[t.index]} ${logro.unidadPlural}. '
                '${actual != null && t.index <= actual.index ? 'Alcanzado' : 'Falta'}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    actual != null && t.index <= actual.index
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 26,
                    color: color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${t.palabra} · ${logro.umbrales[t.index]} ${logro.unidadPlural}'
                      '${t == actual ? ' (actual)' : ''}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: t == actual ? FontWeight.w900 : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(textoProgreso(logro, valor),
            style: TextStyle(fontSize: 16, color: color)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => onEscuchar(lectura),
          icon: const Icon(Icons.volume_up_rounded, size: 26),
          label: const Text(
            'Escuchar',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: Size(0, altoMinimoTactil(context)),
          ),
        ),
      ],
    );
  }
}
