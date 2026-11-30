import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Estado de conexión liviano y respetuoso de batería:
/// - Estando online revisa cada 60 s (en vez de despertar el módem cada 20 s).
/// - Estando offline revisa cada 20 s para detectar la vuelta rápido.
/// - Se pausa por completo cuando la app pasa a segundo plano (`pausar()`).
class EstadoConexion extends ValueNotifier<bool> {
  EstadoConexion._() : super(true) {
    if (!kIsWeb && !_enPruebas) {
      unawaited(revisar());
      _programarSiguiente();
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

  static const _intervaloOnline = Duration(seconds: 60);
  static const _intervaloOffline = Duration(seconds: 20);

  Timer? _timer;
  int _fallosConsecutivos = 0;
  bool _pausado = false;
  bool _revisando = false;

  void _programarSiguiente() {
    _timer?.cancel();
    if (_pausado || kIsWeb || _enPruebas) return;
    final intervalo = value ? _intervaloOnline : _intervaloOffline;
    _timer = Timer(intervalo, () {
      unawaited(revisar());
    });
  }

  /// Detiene las revisiones DNS cuando la app está en segundo plano.
  void pausar() {
    _pausado = true;
    _timer?.cancel();
    _timer = null;
  }

  /// Reanuda la supervisión y valida conexión al volver a primer plano.
  void reanudar() {
    if (kIsWeb || _enPruebas) return;
    _pausado = false;
    unawaited(revisar());
  }

  Future<bool> _haySalidaRed() async {
    for (final host in _hostsPrueba) {
      try {
        final r = await InternetAddress.lookup(
          host,
        ).timeout(const Duration(seconds: 4));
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
    if (_revisando || kIsWeb || _enPruebas) return;
    _revisando = true;
    try {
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
    } finally {
      _revisando = false;
      _programarSiguiente();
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
