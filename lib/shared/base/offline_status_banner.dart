import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Estado de conexión muy simple (sin paquetes extra): cada 20 s intenta
/// resolver un dominio. En web o en pruebas se asume que hay conexión.
class EstadoConexion extends ValueNotifier<bool> {
  EstadoConexion._() : super(true) {
    if (!kIsWeb && !_enPruebas) {
      unawaited(revisar());
      _timer = Timer.periodic(const Duration(seconds: 20), (_) => revisar());
    }
  }

  static final EstadoConexion instancia = EstadoConexion._();
  static bool get _enPruebas =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static const _hostsPrueba = <String>[
    'dns.google',
    'cloudflare.com',
    'google.com',
  ];

  Timer? _timer;
  int _fallosConsecutivos = 0;

  Future<bool> _haySalidaRed() async {
    for (final host in _hostsPrueba) {
      try {
        final r = await InternetAddress.lookup(
          host,
        ).timeout(const Duration(seconds: 5));
        if (r.isNotEmpty && r.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {
        // Prueba con el siguiente host antes de declarar sin conexión.
      }
    }
    return false;
  }

  Future<void> revisar() async {
    final ok = await _haySalidaRed();
    if (ok) {
      _fallosConsecutivos = 0;
      value = true;
      return;
    }
    // Exige 2 chequeos fallidos seguidos para evitar falsos "Sin internet"
    // por microcortes de DNS o al reanudar la app con Wi-Fi/datos activos.
    _fallosConsecutivos++;
    if (_fallosConsecutivos >= 2) {
      value = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Aviso fijo arriba: "Sin internet. Lo que anotes se guarda en el teléfono."
class OfflineStatusBanner extends StatelessWidget {
  const OfflineStatusBanner({super.key, this.conectado});

  /// Para pruebas: fuerza el estado. `null` = estado real.
  final bool? conectado;

  static const mensaje =
      'Sin internet. Lo que anotes se guarda en el teléfono.';

  @override
  Widget build(BuildContext context) {
    final fijo = conectado;
    if (fijo != null) return fijo ? const SizedBox.shrink() : const _Aviso();
    return ValueListenableBuilder<bool>(
      valueListenable: EstadoConexion.instancia,
      builder: (context, hay, _) =>
          hay ? const SizedBox.shrink() : const _Aviso(),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: AppTokens.tinta,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.e16,
          vertical: AppTokens.e12,
        ),
        child: const Row(
          children: [
            Icon(Icons.wifi_off_rounded, color: Colors.white, size: 28),
            SizedBox(width: AppTokens.e12),
            Expanded(
              child: Text(
                OfflineStatusBanner.mensaje,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
