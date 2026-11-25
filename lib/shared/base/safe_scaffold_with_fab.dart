import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'offline_status_banner.dart';

/// Scaffold base de todas las pantallas.
///
/// - El contenido siempre se puede desplazar (nada se corta con letra 2,0x).
/// - Deja 120 dp + zona segura abajo para que el botón flotante no tape nada.
/// - Muestra el aviso "Sin internet" arriba cuando corresponde.
class SafeScaffoldWithFab extends StatelessWidget {
  const SafeScaffoldWithFab({
    super.key,
    required this.titulo,
    required this.children,
    this.fab,
    this.acciones,
    this.colorBarra,
    this.relleno = const EdgeInsets.fromLTRB(16, 16, 16, 0),
    this.mostrarAvisoSinInternet = true,
    this.alVolver,
  });

  final String titulo;
  final List<Widget> children;
  final Widget? fab;
  final List<Widget>? acciones;
  final Color? colorBarra;
  final EdgeInsets relleno;
  final bool mostrarAvisoSinInternet;
  final VoidCallback? alVolver;

  @override
  Widget build(BuildContext context) {
    final abajo = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        title: Text(titulo, maxLines: 2, textAlign: TextAlign.center),
        backgroundColor: colorBarra,
        foregroundColor: Colors.white,
        actions: acciones,
        leading: alVolver == null
            ? null
            : IconButton(
                tooltip: 'Volver',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: alVolver,
              ),
      ),
      floatingActionButton: fab,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (mostrarAvisoSinInternet) const OfflineStatusBanner(),
            Expanded(
              child: ListView(
                padding: relleno.copyWith(
                  bottom: relleno.bottom +
                      (fab == null ? AppTokens.e24 : AppTokens.espacioBajoFab) +
                      abajo,
                ),
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
