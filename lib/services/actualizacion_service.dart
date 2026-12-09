import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
    this.tamanoBytes,
    this.notas = '',
    this.versionesIncluidas = 1,
  });

  /// Etiqueta de versión limpia (ej. `0.9.0-beta.14`).
  final String version;

  /// Enlace directo al archivo `.apk` del release (nunca el `.zip` de código).
  final Uri urlDescargaApk;

  /// Página del release como respaldo si el navegador necesita abrirla.
  final Uri urlPaginaRelease;

  final String? nombreArchivoApk;
  final int? tamanoBytes;
  final String notas;

  /// Cantidad de versiones nuevas acumuladas que se saltan/juntan en esta
  /// descarga única (ej. de `beta.8` a `beta.14` → `6`).
  final int versionesIncluidas;

  /// Tamaño aproximado en MB en lenguaje claro (ej. `21.2 MB`).
  String? get tamanoLegible {
    final b = tamanoBytes;
    if (b == null || b <= 0) return null;
    final mb = b / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

/// Fases del flujo guiado de actualización nativa (sin abrir navegador).
enum FaseActualizacion {
  disponible,
  descargando,
  requierePermiso,
  listoParaInstalar,
  cancelado,
  error,
}

/// Evento de progreso en tiempo real emitido durante la descarga nativa del APK.
class ProgresoActualizacion {
  const ProgresoActualizacion({
    required this.fase,
    this.porcentaje = 0.0,
    this.descargados = 0,
    this.total = -1,
    this.rutaApk,
    this.mensajeError,
  });

  final FaseActualizacion fase;

  /// Entre `0.0` y `1.0`, o negativo si el servidor no envió `Content-Length`.
  final double porcentaje;
  final int descargados;
  final int total;
  final String? rutaApk;
  final String? mensajeError;

  int get porcentajeEntero =>
      porcentaje < 0 ? 0 : (porcentaje * 100).round().clamp(0, 100);

  String get resumenMb {
    final descMb = descargados / (1024 * 1024);
    if (total > 0) {
      final totalMb = total / (1024 * 1024);
      return '${descMb.toStringAsFixed(1)} MB de ${totalMb.toStringAsFixed(1)} MB';
    }
    if (descargados > 0) {
      return '${descMb.toStringAsFixed(1)} MB descargados';
    }
    return 'Preparando descarga...';
  }

  factory ProgresoActualizacion.desdeEvento(dynamic evento) {
    if (evento is! Map) {
      return const ProgresoActualizacion(fase: FaseActualizacion.descargando);
    }
    final estado = (evento['estado'] ?? '').toString();
    final porcentaje = (evento['porcentaje'] as num?)?.toDouble() ?? 0.0;
    final descargados = (evento['descargados'] as num?)?.toInt() ?? 0;
    final total = (evento['total'] as num?)?.toInt() ?? -1;
    final ruta = evento['ruta']?.toString();
    final error = evento['error']?.toString();

    return switch (estado) {
      'descargando' => ProgresoActualizacion(
        fase: FaseActualizacion.descargando,
        porcentaje: porcentaje,
        descargados: descargados,
        total: total,
      ),
      'descargado' => ProgresoActualizacion(
        fase: FaseActualizacion.listoParaInstalar,
        porcentaje: 1.0,
        descargados: descargados,
        total: total,
        rutaApk: ruta,
      ),
      'cancelado' => const ProgresoActualizacion(
        fase: FaseActualizacion.cancelado,
      ),
      'error' => ProgresoActualizacion(
        fase: FaseActualizacion.error,
        mensajeError: error,
      ),
      _ => ProgresoActualizacion(
        fase: FaseActualizacion.descargando,
        porcentaje: porcentaje,
        descargados: descargados,
        total: total,
      ),
    };
  }
}

/// Puente abstracto para descargar e instalar el APK de forma nativa en Android
/// (permite pruebas unitarias y de widgets sin teléfono real).
abstract class InstaladorNativoApk {
  bool get disponibleEnPlataforma;
  Stream<ProgresoActualizacion> get flujoProgreso;
  Future<bool> puedeInstalarPaquetes();
  Future<bool> abrirPermisoInstalar();
  Future<bool> iniciarDescarga(InfoActualizacion info);
  Future<void> cancelarDescarga();
  Future<bool> instalarApk(String ruta);
  Future<void> limpiarCacheApk();
}

class _InstaladorNativoAndroid implements InstaladorNativoApk {
  static const _canal = MethodChannel('itsmylife/actualizacion');
  static const _canalProgreso = EventChannel('itsmylife/actualizacion_progreso');

  @override
  bool get disponibleEnPlataforma =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<ProgresoActualizacion> get flujoProgreso => _canalProgreso
      .receiveBroadcastStream()
      .map(ProgresoActualizacion.desdeEvento);

  @override
  Future<bool> puedeInstalarPaquetes() async {
    if (!disponibleEnPlataforma) return false;
    try {
      return await _canal.invokeMethod<bool>('puedeInstalarPaquetes') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> abrirPermisoInstalar() async {
    if (!disponibleEnPlataforma) return false;
    try {
      return await _canal.invokeMethod<bool>('abrirPermisoInstalar') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> iniciarDescarga(InfoActualizacion info) async {
    if (!disponibleEnPlataforma) return false;
    try {
      return await _canal.invokeMethod<bool>('descargarApk', {
            'url': info.urlDescargaApk.toString(),
            'tamanoEsperado': info.tamanoBytes ?? -1,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> cancelarDescarga() async {
    if (!disponibleEnPlataforma) return;
    try {
      await _canal.invokeMethod<bool>('cancelarDescarga');
    } catch (_) {}
  }

  @override
  Future<bool> instalarApk(String ruta) async {
    if (!disponibleEnPlataforma) return false;
    try {
      return await _canal.invokeMethod<bool>('instalarApk', {'ruta': ruta}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> limpiarCacheApk() async {
    if (!disponibleEnPlataforma) return;
    try {
      await _canal.invokeMethod<bool>('limpiarCacheApk');
    } catch (_) {}
  }

  /// Lee `versionName` real del paquete instalado en Android (generado desde `pubspec.yaml`).
  Future<String?> obtenerVersionInstalada() async {
    if (!disponibleEnPlataforma) return null;
    try {
      return await _canal.invokeMethod<String>('obtenerVersionInstalada');
    } catch (_) {
      return null;
    }
  }
}

/// Revisa al abrir la aplicación si existe una versión más nueva de Mi Autonomía
/// en GitHub Releases y gestiona su descarga e instalación nativa dentro de la
/// app (sin abrir Chrome), siguiendo el estándar SENADIS.
class ActualizacionService {
  ActualizacionService._();

  static final ActualizacionService instancia = ActualizacionService._();

  /// Respaldo sincronizado con `pubspec.yaml` (sin `+build`).
  /// En Android real se prioriza `PackageManager.versionName` vía
  /// [resolverVersionInstalada] para impedir bucles por desfase de constantes.
  static const String versionActual = '0.9.0-beta.20';

  /// Etiqueta amigable mostrada en Ajustes como respaldo.
  static const String etiquetaVersionActual =
      'Versión 0.9.0 beta 15 · Pre\u2011release';

  /// Versión efectiva detectada en el dispositivo (actualizada desde Android).
  final ValueNotifier<String> versionEfectiva = ValueNotifier<String>(
    versionActual,
  );

  /// Gancho opcional para pruebas unitarias sin canal nativo.
  Future<String?> Function()? proveedorVersionInstalada;

  /// Formatea una versión SemVer (ej. `0.9.0-beta.13` o `1.0.5`) en texto claro.
  static String formatearEtiquetaVersion(String raw) {
    final limpia = limpiarVersion(raw);
    final matchBeta = RegExp(r'^(\d+\.\d+\.\d+)-beta\.(\d+)$').firstMatch(limpia);
    if (matchBeta != null) {
      return 'Versión ${matchBeta.group(1)} beta ${matchBeta.group(2)} · Pre\u2011release';
    }
    return 'Versión $limpia';
  }

  /// Obtiene la versión real instalada en Android (`PackageManager.versionName`)
  /// y cae a [versionActual] fuera de Android o en pruebas.
  Future<String> resolverVersionInstalada() async {
    try {
      String? nativa;
      if (proveedorVersionInstalada != null) {
        nativa = await proveedorVersionInstalada!();
      } else {
        final inst = instalador;
        if (inst is _InstaladorNativoAndroid && inst.disponibleEnPlataforma) {
          nativa = await inst.obtenerVersionInstalada();
        }
      }
      if (nativa != null && nativa.trim().isNotEmpty) {
        final limpia = limpiarVersion(nativa);
        if (limpia.isNotEmpty) {
          versionEfectiva.value = limpia;
          return limpia;
        }
      }
    } catch (e) {
      debugPrint('ActualizacionService.resolverVersionInstalada: $e');
    }
    return versionEfectiva.value;
  }

  /// Repositorio oficial donde se publican los Releases con APK.
  static const String repoGitHub = 'Benjaelnuv/Mi-Autonomia';

  static const _claveUltimaRevision = 'actualizacion_ultima_revision_ms';
  static const _claveVersionPospuesta = 'actualizacion_pospuesta_version';
  static const _clavePospuestaMs = 'actualizacion_pospuesta_ms';
  static const _ventanaPosponer = Duration(hours: 6);
  static const _timeoutRed = Duration(seconds: 6);

  /// Última actualización disponible detectada (nulo si está al día).
  final ValueNotifier<InfoActualizacion?> disponible =
      ValueNotifier<InfoActualizacion?>(null);

  /// Evita mostrar la pantalla guiada automática más de una vez por apertura.
  bool pantallaMostradaEnEstaSesion = false;

  /// Indica si ya hubo una revisión con red exitosa en esta ejecución.
  /// Evita verificaciones periódicas innecesarias, pero permite reintentar
  /// una sola vez si la app se abrió sin internet y luego recuperó señal.
  bool _revisionExitosaEnSesion = false;

  bool get necesitaReintentoRevision => !_revisionExitosaEnSesion && !_revisando;

  /// Puente nativo (reemplazable en pruebas).
  InstaladorNativoApk instalador = _InstaladorNativoAndroid();

  bool _revisando = false;

  /// Revisión liviana cada vez que se abre la aplicación (~3 KB, sin bloqueo).
  ///
  /// También limpia instaladores `.apk` antiguos del caché tras actualizar.
  Future<void> revisarAlAbrir({http.Client? cliente}) async {
    if (kIsWeb || _revisando) return;
    unawaited(instalador.limpiarCacheApk());
    try {
      final versionInstalada = await resolverVersionInstalada();
      final info = await buscarActualizacion(
        cliente: cliente,
        versionInstalada: versionInstalada,
        lanzarEnError: true,
      );
      _revisionExitosaEnSesion = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(
          _claveUltimaRevision,
          DateTime.now().millisecondsSinceEpoch,
        );
      } catch (_) {}
      disponible.value = info;
    } catch (e) {
      debugPrint('ActualizacionService.revisarAlAbrir: $e');
    }
  }

  /// Revisión manual iniciada por la persona desde Ajustes.
  ///
  /// Devuelve [InfoActualizacion] si hay una versión más nueva con `.apk`,
  /// `null` si ya está al día, o lanza excepción si no hay red.
  Future<InfoActualizacion?> revisarManual({http.Client? cliente}) async {
    final versionInstalada = await resolverVersionInstalada();
    final info = await buscarActualizacion(
      cliente: cliente,
      versionInstalada: versionInstalada,
      lanzarEnError: true,
    );
    _revisionExitosaEnSesion = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _claveUltimaRevision,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
    disponible.value = info;
    return info;
  }

  /// Marca que la persona eligió "Más tarde" en esta sesión (y pospone el popup
  /// automático durante 6 h para esa misma versión; el banner en Inicio y el
  /// botón en Ajustes siguen disponibles si quiere actualizar antes, y una
  /// versión más nueva siempre se muestra de inmediato).
  void posponerEnEstaSesion({String? version}) {
    pantallaMostradaEnEstaSesion = true;
    final v = version ?? disponible.value?.version;
    if (v != null && v.trim().isNotEmpty) {
      unawaited(_guardarPosposicion(limpiarVersion(v)));
    }
  }

  Future<void> _guardarPosposicion(String versionLimpia) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_claveVersionPospuesta, versionLimpia);
      await prefs.setInt(
        _clavePospuestaMs,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }

  /// Decide si corresponde abrir automáticamente la pantalla guiada para
  /// [versionRemota]. Nunca abre más de una vez por sesión ni interrumpe si la
  /// persona pospuso exactamente esa misma versión hace menos de 6 horas.
  Future<bool> debeAutoAbrirPantalla(
    String versionRemota, {
    DateTime? ahora,
  }) async {
    if (pantallaMostradaEnEstaSesion) return false;
    final instalada = versionEfectiva.value;
    if (!esVersionMasNueva(instalada, versionRemota)) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pospuesta = prefs.getString(_claveVersionPospuesta);
      final ms = prefs.getInt(_clavePospuestaMs);
      if (pospuesta != null &&
          ms != null &&
          limpiarVersion(pospuesta) == limpiarVersion(versionRemota)) {
        final transcurrido = (ahora ?? DateTime.now()).difference(
          DateTime.fromMillisecondsSinceEpoch(ms),
        );
        if (transcurrido >= Duration.zero && transcurrido < _ventanaPosponer) {
          return false;
        }
      }
    } catch (_) {}
    return true;
  }

  /// Reinicia los estados internos de sesión (útil para pruebas).
  @visibleForTesting
  void reiniciarEstadoPruebas() {
    pantallaMostradaEnEstaSesion = false;
    _revisionExitosaEnSesion = false;
    _revisando = false;
    proveedorVersionInstalada = null;
    versionEfectiva.value = versionActual;
    disponible.value = null;
  }

  /// Respaldo externo: abre la descarga del `.apk` en el navegador del sistema
  /// solo si la instalación nativa no está disponible o el usuario elige respaldo.
  Future<bool> abrirDescargaNavegador(InfoActualizacion info) async {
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
      debugPrint('ActualizacionService.abrirDescargaNavegador: $e');
      return false;
    }
  }

  /// Consulta GitHub Releases (incluye pre-releases beta publicados, excluye borradores)
  /// y elige siempre la versión SemVer más alta disponible con asset `.apk`
  /// (salto directo de `1.0.0` a `1.0.5`, nunca paso a paso).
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
        const {'per_page': '50'},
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

      if (resp.statusCode == 403 || resp.statusCode == 429) {
        // Respaldo inmune al límite de 60 req/h por IP de api.github.com
        // (clave cuando decenas de teléfonos se conectan en un mismo Wi-Fi).
        final viaRedirect = await _buscarViaLatestRedirect(
          httpClient,
          versionInstalada: versionInstalada,
          repo: repo,
        );
        if (viaRedirect != null) return viaRedirect.$1;
        if (viaRedirect == null && lanzarEnError) {
          throw Exception('HTTP ${resp.statusCode}');
        }
        return null;
      }

      if (resp.statusCode != 200) {
        if (lanzarEnError) {
          throw Exception('HTTP ${resp.statusCode}');
        }
        return null;
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! List) return null;

      InfoActualizacion? mejor;
      final versionesNuevasConApk = <String>{};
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
        int? tamanoBytes;
        if (assets is List) {
          for (final asset in assets) {
            if (asset is! Map) continue;
            final nombre = (asset['name'] ?? '').toString();
            final descarga = (asset['browser_download_url'] ?? '').toString();
            if (nombre.toLowerCase().endsWith('.apk') &&
                descarga.startsWith('https://')) {
              urlApk = Uri.tryParse(descarga);
              nombreApk = nombre;
              tamanoBytes = (asset['size'] as num?)?.toInt();
              break;
            }
          }
        }
        if (urlApk == null) continue;

        versionesNuevasConApk.add(versionRemota);
        if (mejor != null && !esVersionMasNueva(mejor.version, versionRemota)) {
          continue;
        }

        final htmlUrl =
            Uri.tryParse((item['html_url'] ?? '').toString()) ?? urlApk;
        final notas = (item['body'] ?? '').toString().trim();

        mejor = InfoActualizacion(
          version: versionRemota,
          urlDescargaApk: urlApk,
          urlPaginaRelease: htmlUrl,
          nombreArchivoApk: nombreApk,
          tamanoBytes: tamanoBytes,
          notas: notas,
        );
      }

      if (mejor == null) return null;
      return InfoActualizacion(
        version: mejor.version,
        urlDescargaApk: mejor.urlDescargaApk,
        urlPaginaRelease: mejor.urlPaginaRelease,
        nombreArchivoApk: mejor.nombreArchivoApk,
        tamanoBytes: mejor.tamanoBytes,
        notas: mejor.notas,
        versionesIncluidas: versionesNuevasConApk.length,
      );
    } catch (e) {
      if (lanzarEnError) rethrow;
      debugPrint('ActualizacionService.buscarActualizacion: $e');
      return null;
    } finally {
      _revisando = false;
      if (propio) httpClient.close();
    }
  }

  /// Respaldo directo sin límite de API: sigue solo el 302 de `/releases/latest`
  /// para obtener el tag publicado más reciente y construir la URL del `.apk`.
  /// Devuelve `(info,)` si la consulta respondió (con `info == null` si ya está
  /// al día), o `null` si tampoco pudo contactar GitHub.
  Future<(InfoActualizacion?,)?> _buscarViaLatestRedirect(
    http.Client httpClient, {
    required String versionInstalada,
    required String repo,
  }) async {
    try {
      final latestUri = Uri.https('github.com', '/$repo/releases/latest');
      final req = http.Request('HEAD', latestUri)
        ..followRedirects = false
        ..headers['User-Agent'] = 'Mi-Autonomia-App';
      final streamed = await httpClient.send(req).timeout(_timeoutRed);
      final location = streamed.headers['location'] ?? '';
      await streamed.stream.drain<void>();
      if (streamed.statusCode < 300 || streamed.statusCode >= 400) {
        return null;
      }
      final match = RegExp(r'/releases/tag/([^/?#]+)').firstMatch(location);
      if (match == null) return null;
      final tag = Uri.decodeComponent(match.group(1)!).trim();
      final versionRemota = limpiarVersion(tag);
      if (!esVersionMasNueva(versionInstalada, versionRemota)) {
        return (null,);
      }
      final urlApk = Uri.https(
        'github.com',
        '/$repo/releases/download/$tag/Mi-Autonomia.apk',
      );
      final urlPagina = Uri.https('github.com', '/$repo/releases/tag/$tag');
      return (
        InfoActualizacion(
          version: versionRemota,
          urlDescargaApk: urlApk,
          urlPaginaRelease: urlPagina,
          nombreArchivoApk: 'Mi-Autonomia.apk',
        ),
      );
    } catch (_) {
      return null;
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
