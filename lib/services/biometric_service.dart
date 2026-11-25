import 'package:local_auth/local_auth.dart';

enum BiometricAccess { none, face, fingerprint, other }

/// Detecta y solicita la biometría configurada en el dispositivo.
class BiometricService {
  BiometricService({LocalAuthentication? authentication})
    : _authentication = authentication ?? LocalAuthentication();

  final LocalAuthentication _authentication;

  Future<List<BiometricAccess>> availableAccess() async {
    final types = await _authentication.getAvailableBiometrics();
    return [
      if (types.contains(BiometricType.face)) BiometricAccess.face,
      if (types.contains(BiometricType.fingerprint))
        BiometricAccess.fingerprint,
      if (types.contains(BiometricType.strong) ||
          types.contains(BiometricType.weak))
        BiometricAccess.other,
    ];
  }

  Future<bool> canAuthenticate() async {
    return (await _authentication.isDeviceSupported()) == true &&
        (await availableAccess()).isNotEmpty;
  }

  Future<bool> authenticate() {
    return _authentication.authenticate(
      localizedReason: 'Confirma tu identidad para entrar a It’s my life',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
  }
}
