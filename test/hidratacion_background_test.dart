import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/services/phone_notification_service.dart';
import 'package:itsmylife/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simula lo que hace `notificationTapBackground` (isolate de segundo plano)
/// al tocar "¡Sí, tomé agua! 💧" con la app cerrada.
Future<int> tocarBotonAgua({DateTime? ahora}) async {
  final prefs = await SharedPreferences.getInstance();
  return PhoneNotificationService.registrarVasoEnPreferencias(
    prefs,
    ahora: ahora,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  const homeWidgetChannel = MethodChannel('home_widget');
  final secureValues = <String, String>{};

  setUp(() {
    secureValues.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async {
          switch (call.method) {
            case 'read':
              return secureValues[call.arguments['key'] as String];
            case 'write':
              secureValues[call.arguments['key'] as String] =
                  call.arguments['value'] as String;
              return null;
            case 'delete':
              secureValues.remove(call.arguments['key'] as String);
              return null;
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(homeWidgetChannel, (_) async => true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(homeWidgetChannel, null);
  });

  group('Botón "¡Sí, tomé agua! 💧" en segundo plano', () {
    test('sin datos previos crea la lista y cuenta 1 vaso', () async {
      SharedPreferences.setMockInitialValues({});
      final ahora = DateTime(2026, 11, 22, 10, 30);

      final vasos = await tocarBotonAgua(ahora: ahora);

      expect(vasos, 1);
      final prefs = await SharedPreferences.getInstance();
      final lista = jsonDecode(prefs.getString('meals')!) as List<dynamic>;
      expect(lista, hasLength(1));
      final vaso = lista.single as Map<String, dynamic>;
      expect(vaso['name'], 'Vaso de agua');
      expect(vaso['sweet'], isFalse);
      expect(vaso['slot'], 0); // 10:30 → Desayuno
      expect(DateTime.parse(vaso['date'] as String), ahora);
    });

    test('suma al registro existente y solo cuenta los vasos de hoy', () async {
      final hoy = DateTime(2026, 11, 22, 15, 0);
      SharedPreferences.setMockInitialValues({
        'meals': jsonEncode([
          {
            'name': 'Vaso de agua',
            'slot': 0,
            'sweet': false,
            'date': DateTime(2026, 11, 22, 9).toIso8601String(),
          },
          {
            'name': 'Vaso de agua',
            'slot': 3,
            'sweet': false,
            'date': DateTime(2026, 11, 21, 21).toIso8601String(), // ayer
          },
          {
            'name': 'Fruta',
            'slot': 1,
            'sweet': false,
            'date': DateTime(2026, 11, 22, 13).toIso8601String(),
          },
        ]),
      });

      final vasos = await tocarBotonAgua(ahora: hoy);

      expect(vasos, 2); // el de las 9:00 + el nuevo (el de ayer no cuenta)
      final prefs = await SharedPreferences.getInstance();
      final lista = jsonDecode(prefs.getString('meals')!) as List<dynamic>;
      expect(lista, hasLength(4)); // no se pierde nada de lo anterior
      expect((lista.last as Map)['slot'], 1); // 15:00 → Almuerzo
    });

    test('tocar varias veces persiste cada vaso', () async {
      SharedPreferences.setMockInitialValues({});
      final ahora = DateTime(2026, 11, 22, 19, 0);
      for (var i = 1; i <= 3; i++) {
        expect(await tocarBotonAgua(ahora: ahora), i);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(
        PhoneNotificationService.contarVasosDeHoy(
          prefs.getString('meals'),
          ahora,
        ),
        3,
      );
    });

    test('un registro dañado no hace caer el botón', () async {
      SharedPreferences.setMockInitialValues({'meals': '{esto no es json'});
      expect(await tocarBotonAgua(ahora: DateTime(2026, 11, 22, 8)), 1);
    });
  });

  group('La app lee los vasos registrados desde la notificación', () {
    Future<EstadoAplicacion> abrirApp() async {
      final prefs = await SharedPreferences.getInstance();
      final estado = EstadoAplicacion();
      await estado.configure(
        StorageService(prefs, secureStorage: const FlutterSecureStorage()),
      );
      return estado;
    }

    test('al abrir la app el vaso ya aparece en "Mi salud"', () async {
      SharedPreferences.setMockInitialValues({
        'username': 'Ana',
        'sex': 'mujer',
      });
      await tocarBotonAgua(ahora: DateTime.now());
      await tocarBotonAgua(ahora: DateTime.now());

      final estado = await abrirApp();

      expect(estado.waterGlassesToday, 2);
      expect(estado.waterLitersToday, 0.5);
    });

    test('al volver a la app (resumed) se relee el disco', () async {
      SharedPreferences.setMockInitialValues({
        'username': 'Ana',
        'sex': 'mujer',
      });
      final estado = await abrirApp();
      expect(estado.waterGlassesToday, 0);

      // Con la app en segundo plano la persona toca el botón.
      await tocarBotonAgua(ahora: DateTime.now());
      await estado.recargarComidasDesdeDisco();

      expect(estado.waterGlassesToday, 1);
    });
  });

  group('Puente Billetera ➔ Salud ➔ Asistente', () {
    test('8 vasos y cero dulces activan el logro cruzado', () {
      final estado = EstadoAplicacion();
      var meta = false;
      for (var i = 0; i < 8; i++) {
        meta = estado.registrarVasoDeAgua();
      }
      expect(meta, isTrue, reason: 'el octavo vaso cumple la meta de 2 L');
      expect(estado.ahorroYSaludHoy, isTrue);

      estado.addMeal(Comida(name: 'Helado', slot: 4, sweet: true));
      expect(estado.dulcesToday, 1);
      expect(estado.ahorroYSaludHoy, isFalse);
    });

    test('con 7 vasos todavía no hay logro', () {
      final estado = EstadoAplicacion();
      for (var i = 0; i < 7; i++) {
        expect(estado.registrarVasoDeAgua(), isFalse);
      }
      expect(estado.ahorroYSaludHoy, isFalse);
    });
  });
}
