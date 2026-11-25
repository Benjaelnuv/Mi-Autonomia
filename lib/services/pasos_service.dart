import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

/// Estado de conexión con el sensor integrado de pasos del teléfono.
enum EstadoSensorPasos {
  verificando,
  conectado,
  requierePermiso,
  bloqueadoPermanente,
  noDisponible,
}

/// Conecta la app con el módulo integrado de pasos del teléfono
/// (`ACTIVITY_RECOGNITION` + `TYPE_STEP_COUNTER`). Nunca lanza excepciones.
class PasosService {
  /// Solicita el permiso de actividad física del teléfono.
  /// Si aún no se concede, devuelve [EstadoSensorPasos.requierePermiso] o
  /// [EstadoSensorPasos.bloqueadoPermanente] para volver a preguntar.
  static Future<EstadoSensorPasos> solicitarPermiso() async {
    if (kIsWeb) return EstadoSensorPasos.noDisponible;
    try {
      var estado = await Permission.activityRecognition.status;
      if (!estado.isGranted && !estado.isLimited) {
        estado = await Permission.activityRecognition.request();
      }
      if (estado.isGranted || estado.isLimited) {
        return EstadoSensorPasos.conectado;
      }
      if (estado.isPermanentlyDenied || estado.isRestricted) {
        return EstadoSensorPasos.bloqueadoPermanente;
      }
      return EstadoSensorPasos.requierePermiso;
    } catch (_) {
      return EstadoSensorPasos.noDisponible;
    }
  }

  /// Abre los ajustes de permisos de la app en el teléfono.
  static Future<bool> abrirAjustes() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// Inicia la escucha del podómetro integrado del dispositivo.
  static StreamSubscription<StepCount>? escuchar({
    required ValueChanged<int> onPasos,
    VoidCallback? onError,
  }) {
    if (kIsWeb) {
      onError?.call();
      return null;
    }
    try {
      return Pedometer.stepCountStream.listen(
        (evento) => onPasos(evento.steps),
        onError: (_) => onError?.call(),
        cancelOnError: false,
      );
    } catch (_) {
      onError?.call();
      return null;
    }
  }
}
