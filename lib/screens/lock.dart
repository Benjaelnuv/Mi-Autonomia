import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/biometric_service.dart';
import '../services/phone_notification_service.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../shared/base/base.dart';

/// Pantalla de entrada: PIN o biometría configurada en el dispositivo.
/// PIN de prueba: 1234

class PantallaBloqueo extends StatefulWidget {
  const PantallaBloqueo({
    super.key,
    required this.onUnlock,
    required this.onReset,
  });
  final VoidCallback onUnlock;
  final VoidCallback onReset;

  @override
  State<PantallaBloqueo> createState() => _EstadoPantallaBloqueo();
}

class _EstadoPantallaBloqueo extends State<PantallaBloqueo> {
  String _entered = '';
  String? _msg;
  Timer? _lockoutTimer;
  final _biometricService = BiometricService();
  List<BiometricAccess> _biometricAccess = const [];

  @override
  void initState() {
    super.initState();
    _loadBiometrics();
    if (appState.pinLockedOut) {
      _msg =
          'Demasiados intentos. Espera ${appState.pinLockoutSecondsRemaining} segundos.';
      _startLockoutTimer();
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  void _startLockoutTimer() {
    _lockoutTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!appState.pinLockedOut) {
        _lockoutTimer?.cancel();
        _lockoutTimer = null;
        if (appState.failedPinAttempts >= 5) {
          appState.resetPinFailures();
        }
      }
      setState(() {});
    });
  }

  Future<void> _loadBiometrics() async {
    try {
      final available = await _biometricService.availableAccess();
      if (!mounted) return;
      setState(() => _biometricAccess = available);
    } on PlatformException {
      // Sin biometría disponible: solo se muestra el PIN.
    }
  }

  void _tap(String digit) {
    if (appState.pinLockedOut) {
      _startLockoutTimer();
      setState(
        () => _msg =
            'Demasiados intentos. Espera ${appState.pinLockoutSecondsRemaining} segundos.',
      );
      return;
    }
    if (_entered.length >= 4) return;
    setState(() {
      _entered += digit;
      _msg = null;
    });
    if (_entered.length == 4) {
      if (_entered == appState.pin) {
        appState.resetPinFailures();
        widget.onUnlock();
      } else {
        appState.recordPinFailure();
        if (appState.pinLockedOut) _startLockoutTimer();
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          setState(() {
            _entered = '';
            _msg = appState.pinLockedOut
                ? 'Demasiados intentos. Espera ${appState.pinLockoutSecondsRemaining} segundos.'
                : 'Casi... ¡prueba otra vez! 💪';
          });
        });
      }
    }
  }

  void _back() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  Future<void> _authenticate() async {
    try {
      if (!await _biometricService.canAuthenticate()) {
        if (!mounted) return;
        setState(() {
          _msg = 'Configura tu cara o huella en el dispositivo.';
        });
        return;
      }

      final authenticated = await _biometricService.authenticate();
      if (!mounted) return;
      if (authenticated) {
        appState.resetPinFailures();
        widget.onUnlock();
      } else {
        setState(() => _msg = 'No se pudo confirmar tu identidad.');
      }
    } on PlatformException {
      if (!mounted) return;
      setState(() => _msg = 'La biometría no está disponible ahora.');
    }
  }

  Future<void> _resetApp() async {
    final reset = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Reiniciar la app?'),
        content: const Text(
          'Se borrarán tus datos y podrás configurarla desde cero. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (reset != true) return;
    await PhoneNotificationService.instance.cancelAll();
    await appState.resetApp();
    if (mounted) widget.onReset();
  }

  IconData get _biometricIcon => _biometricAccess.contains(BiometricAccess.face)
      ? Icons.face
      : Icons.fingerprint;

  String get _biometricLabel =>
      _biometricAccess.contains(BiometricAccess.face) &&
          _biometricAccess.contains(BiometricAccess.fingerprint)
      ? 'cara o huella'
      : _biometricAccess.contains(BiometricAccess.face)
      ? 'cara'
      : 'huella';

  Widget _key(String d, double tecla) => _TeclaCircular(
    tamano: tecla,
    onTap: () => _tap(d),
    child: Text(
      d,
      style: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: kInk,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LogoAplicacion(size: 130),
                const SizedBox(height: 6),
                const NoSplitText(
                  "It's my life",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    color: kBlue,
                  ),
                ),
                const SizedBox(height: 6),
                const NoSplitText(
                  'Escribe tu PIN para entrar',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 4; i++)
                      AnimatedContainer(
                        duration: appState.accessibilityReduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _entered.length ? kBlue : Colors.white,
                          border: Border.all(color: kBlue, width: 3),
                        ),
                      ),
                  ],
                ),
                TextButton.icon(
                  onPressed: _resetApp,
                  icon: const Icon(Icons.restart_alt),
                  label: const NoSplitText(
                    'Olvidé mi PIN: reiniciar desde cero',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Center(
                    child: Semantics(
                      liveRegion: true,
                      child: NoSplitText(
                        _msg ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, color: kRed),
                      ),
                    ),
                  ),
                ),
                // Teclado que se achica en pantallas angostas (320 dp) y no
                // crece más de 1,3x con letra grande: nunca se desborda.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final tecla = ((c.maxWidth / 3) - 20)
                          .clamp(56.0, 78.0)
                          .toDouble();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      for (final row in const [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [for (final d in row) _key(d, tecla)],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_biometricAccess.isNotEmpty)
                              _TeclaCircular(
                                tamano: tecla,
                                onTap: _authenticate,
                                color: kBlue,
                                child: Icon(
                                  _biometricIcon,
                                  size: 38,
                                  color: Colors.white,
                                ),
                              )
                            else
                              SizedBox(width: tecla + 20),
                            _key('0', tecla),
                            _TeclaCircular(
                              tamano: tecla,
                              onTap: _back,
                              child: const Icon(
                                Icons.backspace_outlined,
                                size: 32,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                if (_biometricAccess.isNotEmpty)
                  NoSplitText(
                    'Toca para entrar con tu $_biometricLabel',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeclaCircular extends StatelessWidget {
  const _TeclaCircular({
    required this.child,
    required this.onTap,
    this.color,
    this.tamano = 78,
  });
  final Widget child;
  final VoidCallback onTap;
  final Color? color;
  final double tamano;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Material(
      color: color ?? Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: tamano,
          height: tamano,
          child: Center(child: child),
        ),
      ),
    ),
  );
}
