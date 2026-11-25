import 'dart:async';

import 'package:flutter/widgets.dart';

/// Reloj de "Mi día". Avisa en cada cambio de minuto ([minuto]) y solo
/// cuando cambia la fecha ([dia]). Se alinea al minuto exacto, se refresca
/// al volver la app a primer plano y se limpia en [dispose].
/// [ahora] es inyectable para pruebas.
class RelojMiDia with WidgetsBindingObserver {
  RelojMiDia({DateTime Function()? ahora}) : _ahora = ahora ?? DateTime.now {
    final n = _ahora();
    minuto = ValueNotifier<DateTime>(n);
    dia = ValueNotifier<DateTime>(_soloFecha(n));
    WidgetsBinding.instance.addObserver(this);
    _programar();
  }

  final DateTime Function() _ahora;
  late final ValueNotifier<DateTime> minuto;
  late final ValueNotifier<DateTime> dia;
  Timer? _timer;

  static DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

  void _programar() {
    _timer?.cancel();
    final n = _ahora();
    final espera = Duration(
      seconds: 60 - n.second,
      milliseconds: -n.millisecond,
    );
    _timer = Timer(espera, () {
      refrescar();
      _programar();
    });
  }

  /// Lee la hora otra vez y avisa si cambió.
  void refrescar() {
    final n = _ahora();
    minuto.value = n;
    final d = _soloFecha(n);
    if (d != dia.value) dia.value = d;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refrescar();
      _programar();
    }
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    minuto.dispose();
    dia.dispose();
  }
}
