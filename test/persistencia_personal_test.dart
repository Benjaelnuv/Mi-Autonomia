import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itsmylife/core/state.dart';
import 'package:itsmylife/services/storage_service.dart';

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

  test('tareas, ahorros y comidas se cargan desde el teléfono', () async {
    SharedPreferences.setMockInitialValues({
      'username': 'Ana',
      'sex': 'mujer',
      'walletBalance': 25000.0,
      'tasks': '[{"title":"Ducharme","icon":57922,"color":4280391411,"sprite":"ducha","done":false}]',
      'meals': '[{"name":"Fruta","slot":0,"sweet":false,"date":"2026-11-18T08:00:00.000"}]',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(
      prefs,
      secureStorage: const FlutterSecureStorage(),
    );
    final estado = EstadoAplicacion();
    await estado.configure(storage);

    expect(estado.username, 'Ana');
    expect(estado.tasks.map((t) => t.title), contains('Ducharme'));
    expect(estado.meals.map((m) => m.name), contains('Fruta'));
  });
}
