part of 'app_state.dart';

/// Dominio de Salud (hidratación y comidas diarias) separado de `app_state.dart`.
extension EstadoAplicacionSalud on EstadoAplicacion {
  /// Cuenta de vasos de agua tomados hoy.
  int get waterGlassesToday => meals
      .where((m) => m.isToday && m.name.toLowerCase().contains('agua'))
      .length;

  /// Litros aproximados de agua tomados hoy (0.25 L por vaso).
  double get waterLitersToday => waterGlassesToday * 0.25;

  /// Solo las comidas de hoy: cada día parte de cero.
  List<Comida> get mealsToday => meals.where((m) => m.isToday).toList();

  List<Comida> mealsTodayIn(int slot) =>
      meals.where((m) => m.isToday && m.slot == slot).toList();

  int get sweetsToday => meals.where((m) => m.isToday && m.sweet).length;

  /// Alias usado por los puentes entre módulos (Billetera ➔ Salud ➔ Asistente).
  int get dulcesToday => sweetsToday;

  /// Logro cruzado del día: meta de agua cumplida y cero antojos dulces.
  bool get ahorroYSaludHoy =>
      metaVasos > 0 && waterGlassesToday >= metaVasos && dulcesToday == 0;

  /// Umbral a partir del cual se muestra una precaución por exceso de agua.
  bool get precaucionMuchaAgua => waterGlassesToday >= 10;

  /// `true` cuando ya se alcanzó el límite diario seguro (12 vasos = 3,0 L).
  bool get limiteAguaAlcanzado =>
      waterGlassesToday >= EstadoAplicacion.maxWaterGlasses;

  /// Registra un vaso de agua respetando el límite diario seguro (12 vasos).
  /// Devuelve `true` si con este vaso se alcanzó la meta elegida (para celebrar).
  bool registrarVasoDeAgua({DateTime? ahora}) {
    if (limiteAguaAlcanzado) return false;
    final antes = waterGlassesToday;
    addMeal(
      Comida(
        name: 'Vaso de agua',
        slot: slotComidaPorHora(ahora ?? DateTime.now()),
        sweet: false,
        date: ahora,
      ),
    );
    return metaVasos > 0 && antes < metaVasos && waterGlassesToday >= metaVasos;
  }

  /// Vuelve a leer las comidas desde el disco (un vaso pudo registrarse
  /// desde la notificación con la app cerrada).
  Future<void> recargarComidasDesdeDisco() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      await storage.reload();
    } on Object {
      return;
    }
    meals
      ..clear()
      ..addAll(
        _leerLista(storage, 'meals').map(_comidaDesdeJson).whereType<Comida>(),
      );
    _avisar();
  }

  int get slotsDone => mealSlots.indexed
      .where((e) => meals.any((m) => m.isToday && m.slot == e.$1))
      .length;

  void addMeals(Iterable<Comida> list) {
    meals.addAll(list);
    _guardarDatosPersonales();
    _avisar();
  }

  void addMeal(Comida m) {
    meals.add(m);
    _guardarDatosPersonales();
    _avisar();
  }

  void removeMeal(Comida m) {
    meals.remove(m);
    _guardarDatosPersonales();
    _avisar();
  }
}
