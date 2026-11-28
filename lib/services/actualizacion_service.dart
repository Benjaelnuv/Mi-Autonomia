import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Información de una versión nueva publicada en GitHub Releases.
class InfoActualizacion {
  const InfoActualizacion({
    required this.version,
    required this.urlDescargaApk,
    required this.urlPaginaRelease,
    this.nombreArchivoApk,
    this.notas = '',
  });

  /// Etiqueta de versión limpia (ej. `0.9.0-beta.4`).
  final String version;

  /// Enlace directo al archivo `.apk` del release (nunca el `.zip` de código).
  final Uri urlDescargaApk;

  /// Página del release como respaldo si el navegador necesita abrirla.
  final Uri urlPaginaRelease;

  final String? nombreArchivoApk;
  final String notas;
}

/// Revisa de forma liviana y respetuosa de batería si existe una versión más
/// nueva de Mi Autonomía en GitHub Releases con un archivo `.apk` listo para
/// descargar e instalar sin perder datos.
class ActualizacionService {
  ActualizacionService._();

  static final ActualizacionService instancia = ActualizacionService._();

  /// Debe coincidir con la versión declarada en `pubspec.yaml` (sin `+build`).
  static const String versionActual = '0.9.0-beta.5';

  /// Etiqueta amigable mostrada en Ajustes.
  static const String etiquetaVersionActual = 'Versión 0.9.0 beta 5 · Pre\u2011release';

  /// Repositorio oficial donde se publican los Releases con APK.
  static const String repoGitHub = 'Benjaelnuv/Mi-Autonomia';

  static const _claveUltimaRevision = 'actualizacion_ultima_revision_ms';
  static const _claveVersionDescartada = 'actualizacion_version_descartada';
  static const _intervaloAutomatico = Duration(hours: 12);
  static const _timeoutRed = Duration(seconds: 6);

  /// Última actualización disponible detectada (nulo si está al día o descartada).
  final ValueNotifier<InfoActualizacion?> disponible =
      ValueNotifier<InfoActualizacion?>(null);

  bool _revisando = false;

  /// Revisión automática y silenciosa al abrir el Inicio.
  ///
  /// Corre como máximo una vez cada 12 horas, usa ~3 KB y jamás lanza errores
  /// visibles si el teléfono está sin internet.
  Future<void> revisarEnSegundoPlano({http.Client? cliente}) async {
    if (kIsWeb || _revisando) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ultimaMs = prefs.getInt(_claveUltimaRevision) ?? 0;
      final ahoraMs = DateTime.now().millisecondsSinceEpoch;
      if (ahoraMs - ultimaMs < _intervaloAutomatico.inMilliseconds) {
        return;
      }
      final info = await buscarActualizacion(
        cliente: cliente,
        versionInstalada: versionActual,
      );
      await prefs.setInt(_claveUltimaRevision, ahoraMs);
      if (info == null) {
        disponible.value = null;
        return;
      }
      final descartada = prefs.getString(_claveVersionDescartada);
      if (descartada == info.version) {
        return;
      }
      disponible.value = info;
    } catch (e) {
      debugPrint('ActualizacionService.revisarEnSegundoPlano: $e');
    }
  }

  /// Revisión manual iniciada por la persona desde Ajustes.
  ///
  /// Devuelve:
  /// - [InfoActualizacion] si hay una versión más nueva con `.apk`.
  /// - `null` si ya está en la última versión.
  /// Lanza excepción si no hay conexión o GitHub no respondió.
  Future<InfoActualizacion?> revisarManual({http.Client? cliente}) async {
    final info = await buscarActualizacion(
      cliente: cliente,
      versionInstalada: versionActual,
      lanzarEnError: true,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _claveUltimaRevision,
        DateTime.now().millisecondsSinceEpoch,
      );
      if (info != null) {
        await prefs.remove(_claveVersionDescartada);
      }
    } catch (_) {
      // No es crítico si las preferencias no están disponibles en pruebas.
    }
    disponible.value = info;
    return info;
  }

  /// Oculta el aviso en Inicio para la versión indicada (sigue disponible en Ajustes).
  Future<void> descartarAviso(String version) async {
    disponible.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_claveVersionDescartada, version);
    } catch (_) {}
  }

  /// Abre directamente la descarga del `.apk` en el navegador/gestor del sistema.
  Future<bool> abrirDescarga(InfoActualizacion info) async {
    try {
      final ok = await launchUrl(
        info.urlDescargaApk,
        mode: LaunchMode.externalApplication,
      );
      if (ok) return true;
      return await launchUrl(
        info.urlPaginaRelease,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('ActualizacionService.abrirDescarga: $e');
      return false;
    }
  }

  /// Consulta GitHub Releases (incluye pre-releases beta publicados, excluye borradores)
  /// y elige únicamente el primer asset `.apk` si la versión remota es superior.
  Future<InfoActualizacion?> buscarActualizacion({
    http.Client? cliente,
    String versionInstalada = versionActual,
    String repo = repoGitHub,
    bool lanzarEnError = false,
  }) async {
    if (_revisando) return disponible.value;
    _revisando = true;
    final propio = cliente == null;
    final httpClient = cliente ?? http.Client();
    try {
      final uri = Uri.https(
        'api.github.com',
        '/repos/$repo/releases',
        const {'per_page': '5'},
      );
      final resp = await httpClient
          .get(
            uri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Mi-Autonomia-App',
            },
          )
          .timeout(_timeoutRed);

      if (resp.statusCode != 200) {
        if (lanzarEnError) {
          throw Exception('HTTP ${resp.statusCode}');
        }
        return null;
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! List) return null;

      for (final item in decoded) {
        if (item is! Map) continue;
        if (item['draft'] == true) continue;

        final tag = (item['tag_name'] ?? '').toString().trim();
        if (tag.isEmpty) continue;
        final versionRemota = limpiarVersion(tag);
        if (!esVersionMasNueva(versionInstalada, versionRemota)) {
          continue;
        }

        // Busca estrictamente un asset .apk (ignora Source code .zip / .tar.gz).
        final assets = item['assets'];
        Uri? urlApk;
        String? nombreApk;
        if (assets is List) {
          for (final asset in assets) {
            if (asset is! Map) continue;
            final nombre = (asset['name'] ?? '').toString();
            final descarga = (asset['browser_download_url'] ?? '').toString();
            if (nombre.toLowerCase().endsWith('.apk') &&
                descarga.startsWith('https://')) {
              urlApk = Uri.tryParse(descarga);
              nombreApk = nombre;
              break;
            }
          }
        }
        if (urlApk == null) continue;

        final htmlUrl =
            Uri.tryParse((item['html_url'] ?? '').toString()) ?? urlApk;
        final notas = (item['body'] ?? '').toString().trim();

        return InfoActualizacion(
          version: versionRemota,
          urlDescargaApk: urlApk,
          urlPaginaRelease: htmlUrl,
          nombreArchivoApk: nombreApk,
          notas: notas,
        );
      }

      return null;
    } catch (e) {
      if (lanzarEnError) rethrow;
      debugPrint('ActualizacionService.buscarActualizacion: $e');
      return null;
    } finally {
      _revisando = false;
      if (propio) httpClient.close();
    }
  }

  /// Quita prefijo `v`/`V` y sufijo de build `+N`.
  static String limpiarVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plus = v.indexOf('+');
    if (plus != -1) {
      v = v.substring(0, plus);
    }
    return v.trim();
  }

  /// Devuelve `true` si [remota] es estrictamente mayor que [instalada].
  ///
  /// Soporta SemVer y pre-releases como `0.9.0-beta.3` vs `0.9.0-beta.10` vs `0.9.0`.
  static bool esVersionMasNueva(String instalada, String remota) {
    final a = _parsearSemVer(limpiarVersion(instalada));
    final b = _parsearSemVer(limpiarVersion(remota));
    if (a == null || b == null) return false;

    for (var i = 0; i < 3; i++) {
      if (b.core[i] != a.core[i]) {
        return b.core[i] > a.core[i];
      }
    }

    // Mismo major.minor.patch: estable > pre-release.
    if (a.pre.isEmpty && b.pre.isEmpty) return false;
    if (a.pre.isEmpty && b.pre.isNotEmpty) return false;
    if (a.pre.isNotEmpty && b.pre.isEmpty) return true;

    final maxLen = a.pre.length > b.pre.length ? a.pre.length : b.pre.length;
    for (var i = 0; i < maxLen; i++) {
      if (i >= a.pre.length) return true;
      if (i >= b.pre.length) return false;
      final pa = a.pre[i];
      final pb = b.pre[i];
      if (pa == pb) continue;
      final na = int.tryParse(pa);
      final nb = int.tryParse(pb);
      if (na != null && nb != null) {
        return nb > na;
      }
      return pb.compareTo(pa) > 0;
    }
    return false;
  }

  static _SemVer? _parsearSemVer(String v) {
    final partes = v.split('-');
    final nums = partes[0].split('.');
    if (nums.isEmpty) return null;
    final core = <int>[0, 0, 0];
    for (var i = 0; i < 3 && i < nums.length; i++) {
      final parsed = int.tryParse(nums[i]);
      if (parsed == null) return null;
      core[i] = parsed;
    }
    final pre = partes.length > 1
        ? partes.sublist(1).join('-').split('.')
        : const <String>[];
    return _SemVer(core, pre);
  }
}

class _SemVer {
  const _SemVer(this.core, this.pre);
  final List<int> core;
  final List<String> pre;
}
