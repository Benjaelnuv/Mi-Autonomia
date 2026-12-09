import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../core/theme.dart';
import '../features/app/app_state.dart';

class AgendaWidgetService {
  AgendaWidgetService._();
  static final AgendaWidgetService instance = AgendaWidgetService._();

  /// Canal nativo (MainActivity.kt) para pedir el permiso de llamada directa
  /// que usa el botón rojo del widget SOS.
  static const _canalSos = MethodChannel('itsmylife/sos');
  static const _canalAccesos = MethodChannel('itsmylife/accesos');

  /// Teléfono que marca el botón rojo del widget SOS ('' = no configurado).
  static String telefonoSos(String? emergencyPhone) {
    final phone = emergencyPhone?.trim() ?? '';
    return RegExp(r'^[0-9]{3,15}$').hasMatch(phone) ? phone : '';
  }

  /// Pide a Android el permiso CALL_PHONE para que el widget SOS llame con un
  /// solo toque. Si se rechaza, el widget abre el marcador con el número.
  Future<void> solicitarPermisoLlamadaSos() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _canalSos.invokeMethod<bool>('solicitarPermisoLlamada');
    } catch (e) {
      debugPrint('AgendaWidgetService.solicitarPermisoLlamadaSos: $e');
    }
  }

  /// Datos del widget SOS 2×2 (botón rojo de llamada y botón azul de auxilio).
  Future<void> actualizarWidgetSos(EstadoAplicacion state) async {
    try {
      await HomeWidget.saveWidgetData<String>(
        'sos_phone',
        telefonoSos(state.emergencyPhone),
      );
      await HomeWidget.updateWidget(androidName: 'SosWidgetProvider');
    } catch (e) {
      debugPrint('AgendaWidgetService.actualizarWidgetSos: $e');
    }
  }

  /// Actualiza el widget 2×2 de Pictogramas del escritorio Android.
  Future<void> actualizarWidgetPictogramas() async {
    try {
      await HomeWidget.updateWidget(androidName: 'PictogramasWidgetProvider');
    } catch (e) {
      debugPrint('AgendaWidgetService.actualizarWidgetPictogramas: $e');
    }
  }

  /// Solicita a Android fijar un acceso directo a "Mis pictogramas" en la
  /// pantalla de inicio. Devuelve `true` si el sistema aceptó la solicitud.
  Future<bool> fijarAccesoDirectoPictogramas() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _canalAccesos.invokeMethod<bool>(
            'fijarAccesoPictogramas',
          ) ??
          false;
    } catch (e) {
      debugPrint('AgendaWidgetService.fijarAccesoDirectoPictogramas: $e');
      return false;
    }
  }

  /// Solicita a Android fijar el widget 2×2 de Pictogramas en el escritorio.
  Future<bool> fijarWidgetPictogramas() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _canalAccesos.invokeMethod<bool>(
            'fijarWidgetPictogramas',
          ) ??
          false;
    } catch (e) {
      debugPrint('AgendaWidgetService.fijarWidgetPictogramas: $e');
      return false;
    }
  }

  Future<void> actualizarWidget(EstadoAplicacion state) async {
    try {
      final hoy = DateTime.now();
      final pendientes = state
          .tareasDeHoy(ahora: hoy)
          .where((t) => !t.done)
          .toList();
      final titulosPendientes = pendientes.map((t) => t.title).toList();
      final textosMostrar = pendientes.map((t) {
        if (t.time != null) {
          final hora = t.time!.hour.toString().padLeft(2, '0');
          final min = t.time!.minute.toString().padLeft(2, '0');
          return '${t.title} ($hora:$min)';
        }
        return t.title;
      }).toList();

      final eventosHoy = state.eventsFor(hoy);
      final eventoTexto = eventosHoy.isNotEmpty
          ? '📅 ${eventosHoy.first.title}'
          : '📅 Sin eventos hoy';

      await HomeWidget.saveWidgetData<int>(
        'widget_pending_count',
        pendientes.length,
      );
      await HomeWidget.saveWidgetData<String>('widget_evento', eventoTexto);
      await HomeWidget.saveWidgetData<int>(
        'widget_water_glasses',
        state.waterGlassesToday,
      );
      await HomeWidget.saveWidgetData<int>(
        'widget_water_goal',
        state.metaVasos,
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_wallet_summary',
        '💰 ${money(state.saldoBilletera)}',
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_pending_titles',
        jsonEncode(titulosPendientes),
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_pending_displays',
        jsonEncode(textosMostrar),
      );

      await HomeWidget.saveWidgetData<String>(
        'widget_task_0',
        textosMostrar.isNotEmpty ? textosMostrar[0] : '',
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_task_1',
        textosMostrar.length > 1 ? textosMostrar[1] : '',
      );
      await HomeWidget.saveWidgetData<String>(
        'widget_task_2',
        textosMostrar.length > 2 ? textosMostrar[2] : '',
      );

      await HomeWidget.updateWidget(androidName: 'AgendaWidgetProvider');
    } catch (e) {
      debugPrint('AgendaWidgetService.actualizarWidget: $e');
    }
    await actualizarWidgetSos(state);
    await actualizarWidgetPictogramas();
  }

  /// Sincroniza desde el widget nativo las tareas completadas y los vasos
  /// de agua sumados desde el escritorio sin abrir la app.
  Future<void> sincronizarDesdeWidget(EstadoAplicacion state) async {
    try {
      bool huboCambios = false;

      final rawCompleted =
          await HomeWidget.getWidgetData<String>('widget_completed_titles');
      if (rawCompleted != null && rawCompleted.isNotEmpty) {
        final List<dynamic> completados = jsonDecode(rawCompleted);
        final tareasHoy = state.tareasDeHoy();
        for (final title in completados) {
          final idx = tareasHoy.indexWhere((t) => t.title == title && !t.done);
          if (idx != -1) {
            tareasHoy[idx].done = true;
            huboCambios = true;
          }
        }
        await HomeWidget.saveWidgetData<String>('widget_completed_titles', '[]');
      }

      final vasosSumados =
          await HomeWidget.getWidgetData<int>('widget_water_added') ?? 0;
      if (vasosSumados > 0) {
        for (var i = 0; i < vasosSumados; i++) {
          state.registrarVasoDeAgua();
        }
        await HomeWidget.saveWidgetData<int>('widget_water_added', 0);
        huboCambios = true;
      }

      if (huboCambios) {
        state.notify();
        await actualizarWidget(state);
      }
    } catch (e) {
      debugPrint('AgendaWidgetService.sincronizarDesdeWidget: $e');
    }
  }
}
