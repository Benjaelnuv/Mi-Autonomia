import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class ResultadoFoto {
  const ResultadoFoto({
    this.path,
    this.mensajeError,
    this.permisoDenegadoPermanente = false,
  });

  final String? path;
  final String? mensajeError;
  final bool permisoDenegadoPermanente;

  bool get ok => path != null && path!.isNotEmpty;
}

/// Envoltorio seguro para [ImagePicker] diseñado para evitar cierres por
/// memoria baja (OOM), permisos o recreación de Activity al abrir la cámara
/// en dispositivos como el Moto G35 5G.
class CamaraSeguraService {
  CamaraSeguraService._();
  static final CamaraSeguraService instance = CamaraSeguraService._();

  bool _enCurso = false;

  Future<ResultadoFoto> elegirFoto(ImageSource fuente) async {
    if (_enCurso) {
      return const ResultadoFoto(
        mensajeError: 'Espera un momento mientras se abre la foto.',
      );
    }
    _enCurso = true;
    try {
      if (!kIsWeb &&
          fuente == ImageSource.camera &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        try {
          final estado = await Permission.camera.status;
          if (!estado.isGranted) {
            final pedido = await Permission.camera.request();
            if (pedido.isPermanentlyDenied) {
              return const ResultadoFoto(
                mensajeError:
                    'Activa el permiso de cámara en los Ajustes del teléfono para sacar la foto.',
                permisoDenegadoPermanente: true,
              );
            }
            if (!pedido.isGranted) {
              return const ResultadoFoto(
                mensajeError:
                    'Necesitamos permiso de cámara para sacar la foto.',
              );
            }
          }
        } catch (_) {
          // En entornos de prueba sin plugin de permisos, continúa al picker.
        }
      }

      // Libera caché de imágenes en RAM antes de ceder primer plano a la cámara externa.
      try {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      } catch (_) {}

      final archivo = await ImagePicker().pickImage(
        source: fuente,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 72,
        requestFullMetadata: false,
      );
      if (archivo == null) return const ResultadoFoto();
      return ResultadoFoto(path: archivo.path);
    } on PlatformException catch (e) {
      if (e.code == 'already_active') {
        return const ResultadoFoto(
          mensajeError: 'La cámara ya se está abriendo.',
        );
      }
      if (e.code.contains('denied') || e.code.contains('permission')) {
        return const ResultadoFoto(
          mensajeError: 'Revisa el permiso de cámara o fotos en los Ajustes.',
        );
      }
      return const ResultadoFoto(
        mensajeError: 'No se pudo abrir la cámara o galería.',
      );
    } catch (_) {
      return const ResultadoFoto(
        mensajeError: 'No se pudo abrir la cámara o galería.',
      );
    } finally {
      _enCurso = false;
    }
  }

  /// Recupera en Android la foto capturada si el sistema cerró/recreó la
  /// Activity por falta de memoria mientras el usuario usaba la cámara.
  Future<String?> recuperarFotoPerdida() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final lost = await ImagePicker().retrieveLostData();
      if (lost.isEmpty) return null;
      return lost.file?.path;
    } catch (_) {
      return null;
    }
  }
}
