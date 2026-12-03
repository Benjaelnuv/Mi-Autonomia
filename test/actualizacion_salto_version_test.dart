import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:itsmylife/services/actualizacion_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ActualizacionService.instancia.reiniciarEstadoPruebas();
  });

  tearDown(() {
    ActualizacionService.instancia.reiniciarEstadoPruebas();
  });

  Map<String, Object?> releaseJson(
    String tag, {
    bool draft = false,
    bool conApk = true,
  }) {
    return {
      'tag_name': tag,
      'draft': draft,
      'html_url': 'https://github.com/Benjaelnuv/Mi-Autonomia/releases/tag/$tag',
      'body': 'Notas de $tag',
      'assets': conApk
          ? [
              {
                'name': 'Mi-Autonomia.apk',
                'browser_download_url':
                    'https://github.com/Benjaelnuv/Mi-Autonomia/releases/download/$tag/Mi-Autonomia.apk',
                'size': 22000000,
              },
            ]
          : <Object?>[],
    };
  }

  test(
    'versionActual en ActualizacionService siempre coincide con pubspec.yaml (evita bucles por desfase)',
    () {
      final contenido = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(
        r'^version:\s*([^\s#]+)',
        multiLine: true,
      ).firstMatch(contenido);
      expect(match, isNotNull);
      final pubspecLimpia = ActualizacionService.limpiarVersion(
        match!.group(1)!,
      );
      expect(ActualizacionService.versionActual, pubspecLimpia);
    },
  );

  test(
    'salta directamente de 1.0.0 a 1.0.5 contando las 5 versiones acumuladas aunque vengan desordenadas',
    () async {
      final client = MockClient((req) async {
        expect(req.url.queryParameters['per_page'], '50');
        return http.Response(
          jsonEncode([
            releaseJson('v1.0.2'),
            releaseJson('v1.0.4'),
            releaseJson('v1.0.5'),
            releaseJson('v1.0.3'),
            releaseJson('v1.0.1'),
          ]),
          200,
        );
      });

      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: client,
        versionInstalada: '1.0.0',
      );

      expect(info, isNotNull);
      expect(info!.version, '1.0.5');
      expect(info.versionesIncluidas, 5);
      expect(
        info.urlDescargaApk.toString(),
        contains('/releases/download/v1.0.5/Mi-Autonomia.apk'),
      );
    },
  );

  test(
    'ignora borradores y releases sin APK y elige la mayor versión instalable',
    () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode([
            releaseJson('v1.0.7', draft: true),
            releaseJson('v1.0.6', conApk: false),
            releaseJson('v1.0.5', conApk: true),
            releaseJson('v1.0.2', conApk: true),
          ]),
          200,
        );
      });

      final info = await ActualizacionService.instancia.buscarActualizacion(
        cliente: client,
        versionInstalada: '1.0.0',
      );

      expect(info, isNotNull);
      expect(info!.version, '1.0.5');
      expect(info.versionesIncluidas, 2);
    },
  );

  test(
    'evita bucle infinito cuando la versión instalada coincide con la última publicada',
    () async {
      final svc = ActualizacionService.instancia;
      svc.proveedorVersionInstalada = () async => '0.9.0-beta.14';

      final client = MockClient((_) async {
        return http.Response(
          jsonEncode([
            releaseJson('v0.9.0-beta.14'),
            releaseJson('v0.9.0-beta.13'),
            releaseJson('v0.9.0-beta.12'),
          ]),
          200,
        );
      });

      final instalada = await svc.resolverVersionInstalada();
      expect(instalada, '0.9.0-beta.14');
      expect(svc.versionEfectiva.value, '0.9.0-beta.14');

      final info = await svc.buscarActualizacion(
        cliente: client,
        versionInstalada: instalada,
      );
      expect(info, isNull);
    },
  );

  test(
    'respaldo inmune a rate limit (403/429 en Wi-Fi compartido) resuelve /releases/latest por 302',
    () async {
      final client = MockClient((req) async {
        if (req.url.host == 'api.github.com') {
          return http.Response('{"message":"API rate limit exceeded"}', 403);
        }
        expect(req.url.path, '/Benjaelnuv/Mi-Autonomia/releases/latest');
        return http.Response(
          '',
          302,
          headers: {
            'location':
                'https://github.com/Benjaelnuv/Mi-Autonomia/releases/tag/v0.9.0-beta.14',
          },
        );
      });

      final infoVieja = await ActualizacionService.instancia
          .buscarActualizacion(
            cliente: client,
            versionInstalada: '0.9.0-beta.5',
          );
      expect(infoVieja, isNotNull);
      expect(infoVieja!.version, '0.9.0-beta.14');
      expect(
        infoVieja.urlDescargaApk.toString(),
        'https://github.com/Benjaelnuv/Mi-Autonomia/releases/download/v0.9.0-beta.14/Mi-Autonomia.apk',
      );

      // Si ya está en beta.14, el respaldo 302 devuelve null (cero bucle).
      final alDia = await ActualizacionService.instancia.buscarActualizacion(
        cliente: client,
        versionInstalada: '0.9.0-beta.14',
      );
      expect(alDia, isNull);
    },
  );

  test(
    'posponer Más tarde silencia el popup automático 6 h para esa versión pero muestra una versión aún más nueva',
    () async {
      final svc = ActualizacionService.instancia;
      svc.versionEfectiva.value = '0.9.0-beta.10';

      expect(await svc.debeAutoAbrirPantalla('0.9.0-beta.14'), isTrue);

      svc.posponerEnEstaSesion(version: '0.9.0-beta.14');
      await Future<void>.delayed(Duration.zero);

      // Simula reapertura de la app (resetea flag en memoria, conserva SharedPreferences).
      svc.pantallaMostradaEnEstaSesion = false;

      // Misma versión dentro de 6 horas -> no molesta con popup automático.
      expect(await svc.debeAutoAbrirPantalla('0.9.0-beta.14'), isFalse);

      // Versión aún más nueva -> sí aparece de inmediato.
      expect(await svc.debeAutoAbrirPantalla('0.9.0-beta.15'), isTrue);

      // Tras 7 horas -> puede volver a recordar la 0.9.0-beta.14.
      expect(
        await svc.debeAutoAbrirPantalla(
          '0.9.0-beta.14',
          ahora: DateTime.now().add(const Duration(hours: 7)),
        ),
        isTrue,
      );
    },
  );

  test(
    'sin bucle periódico: reintenta una sola vez si abrió sin red y luego queda satisfecho',
    () async {
      final svc = ActualizacionService.instancia;
      svc.proveedorVersionInstalada = () async => '0.9.0-beta.14';

      final sinRed = MockClient((_) async => throw const SocketException('off'));
      await svc.revisarAlAbrir(cliente: sinRed);
      expect(svc.necesitaReintentoRevision, isTrue);

      final conRed = MockClient(
        (_) async => http.Response(jsonEncode([releaseJson('v0.9.0-beta.14')]), 200),
      );
      await svc.revisarAlAbrir(cliente: conRed);
      expect(svc.necesitaReintentoRevision, isFalse);
      expect(svc.disponible.value, isNull);
    },
  );
}
