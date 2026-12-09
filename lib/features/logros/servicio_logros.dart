import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart' show dayKey, showNotice;
import '../app/app_state.dart';
import '../../services/storage_service.dart';
import 'datos_logros.dart';
import 'logica_logros.dart';

/// Clave de StorageService con los hechos de logros (resetApp la borra).
const String kClaveLogros = 'logros';

/// Arma lo observable del día desde appState (solo lectura).
InstantaneaDia instantaneaDe(EstadoAplicacion estado, DateTime ahora) {
  final hoy = dayKey(ahora);
  return InstantaneaDia(
    vasos: estado.waterGlassesToday,
    metaVasos: estado.metaVasos,
    comidasCompletas: estado.slotsDone == mealSlots.length,
    tareas: [
      for (final t in estado.tareasDeHoy(ahora: ahora))
        (titulo: t.title, sprite: t.sprite, hecha: t.done),
    ],
    rutinasExitosas: [
      for (final r in estado.routines)
        if (r.exitosa && r.diaPasos == hoy) r.id,
    ],
  );
}

/// Observa appState y registra los hechos nuevos una vez por día.
/// La app no guardaba historial: todo parte de cero desde que se instala
/// esta versión.
class ServicioLogros extends ChangeNotifier {
  ServicioLogros({
    required EstadoAplicacion estado,
    required StorageService? almacen,
    DateTime Function()? ahora,
    this.alSubirTier,
  }) : _almacen = almacen,
       _ahora = ahora ?? DateTime.now,
       registro = RegistroLogros.desdeJson(
         _leer(almacen),
       ) {
    _estado = estado;
  }

  static String? _leer(StorageService? almacen) {
    try {
      return almacen?.getString(kClaveLogros);
    } catch (_) {
      return null;
    }
  }

  late final EstadoAplicacion _estado;
  final StorageService? _almacen;
  final DateTime Function() _ahora;
  final RegistroLogros registro;

  /// Se llama una vez por logro que sube (con el tier más alto).
  void Function(Logro logro, Tier tier)? alSubirTier;

  /// Servicio de la app (lo crea [asegurarIniciado]).
  static ServicioLogros? instancia;
  static Future<void>? _iniciando;

  /// Inicia el servicio una sola vez. Se puede llamar muchas veces.
  static Future<void> asegurarIniciado({
    required EstadoAplicacion estado,
    void Function(Logro logro, Tier tier)? alSubirTier,
  }) => _iniciando ??= () async {
    StorageService? almacen;
    try {
      almacen = await StorageService.create();
    } catch (_) {
      // Sin almacenamiento los logros valen mientras la app esté abierta.
    }
    final s = ServicioLogros(
      estado: estado,
      almacen: almacen,
      alSubirTier: alSubirTier,
    );
    instancia = s;
    s.iniciar();
  }();

  void iniciar() {
    _estado.addListener(observar);
    observar();
  }

  @override
  void dispose() {
    _estado.removeListener(observar);
    super.dispose();
  }

  /// Compara con lo ya registrado y guarda solo si hay algo nuevo.
  void observar() {
    final ahora = _ahora();
    if (registro.registrarDia(dayKey(ahora), instantaneaDe(_estado, ahora))) {
      _alCambiar();
    }
  }

  /// Hechos sueltos: 'frase_transporte', 'pictograma', 'llamar_familia'.
  void registrarEvento(String tipo) {
    registro.registrarEvento(tipo);
    _alCambiar();
  }

  Map<String, int> valores() => registro.valores();

  void _alCambiar() {
    final avisos = registro.tomarAvisos();
    unawaited(_guardar());
    for (final (logro, tier) in avisos) {
      alSubirTier?.call(logro, tier);
    }
    notifyListeners();
  }

  Future<void> _guardar() async {
    try {
      await _almacen?.setJson(kClaveLogros, registro.toJson());
    } catch (_) {
      // Si no se puede guardar, se reintenta con el próximo hecho.
    }
  }
}

/// Aviso quieto al subir de nivel: ícono de trofeo, texto y vibración leve.
void avisarSubidaTier(Logro logro, Tier tier) {
  HapticFeedback.lightImpact();
  showNotice(
    '${tier.numero}: ${tier.palabra}. ${fraseFelicitacion(logro, tier)}',
    icon: Icons.emoji_events,
  );
}
