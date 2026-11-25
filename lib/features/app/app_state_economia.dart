part of 'app_state.dart';

/// Dominio de Economía personal (Billetera global, movimientos y deseos)
/// separado de `app_state.dart` para mantener el archivo principal acotado.
extension EstadoAplicacionEconomia on EstadoAplicacion {
  void _anotar(
    TipoMovimiento tipo,
    double amount,
    String detalle, {
    bool esGastoEsencial = true,
  }) {
    if (!amount.isFinite || amount <= 0) return;
    registro.insert(
      0,
      MovimientoBilletera(
        tipo,
        amount,
        detalle,
        DateTime.now(),
        esGastoEsencial: esGastoEsencial,
      ),
    );
    if (registro.length > 100) {
      registro.removeRange(100, registro.length);
    }
  }

  double _totalDelMes(TipoMovimiento tipo) {
    final now = DateTime.now();
    return registro
        .where(
          (m) =>
              m.tipo == tipo &&
              m.date.year == now.year &&
              m.date.month == now.month,
        )
        .fold(0.0, (sum, m) => sum + m.amount);
  }

  double get ingresosDelMes => _totalDelMes(TipoMovimiento.ingreso);
  double get retirosDelMes => _totalDelMes(TipoMovimiento.retiro);

  /// Total de gastos del mes clasificados como esenciales (pasaje, remedios, comida)
  double get gastosEsencialesDelMes {
    final now = DateTime.now();
    return registro
        .where(
          (m) =>
              m.tipo == TipoMovimiento.retiro &&
              m.esGastoEsencial &&
              m.date.year == now.year &&
              m.date.month == now.month,
        )
        .fold(0.0, (sum, m) => sum + m.amount);
  }

  /// Total de microgastos y antojos del mes (bebidas, dulces, snacks, cafés)
  double get microgastosDelMes {
    final now = DateTime.now();
    return registro
        .where(
          (m) =>
              m.tipo == TipoMovimiento.retiro &&
              !m.esGastoEsencial &&
              m.date.year == now.year &&
              m.date.month == now.month,
        )
        .fold(0.0, (sum, m) => sum + m.amount);
  }

  /// Capacidad de ahorro potencial estimada si se reducen los microgastos
  double get capacidadAhorroEstimada => microgastosDelMes;

  void agregarSueldo(double amount, [String? detalle]) {
    if (!amount.isFinite || amount <= 0) return;
    saldoBilletera += amount;
    _anotar(
      TipoMovimiento.ingreso,
      amount,
      detalle != null && detalle.trim().isNotEmpty
          ? detalle.trim()
          : 'Ingreso a mi billetera',
    );
    _guardarDatosPersonales();
    _avisar();
  }

  bool retirarDinero(
    double amount,
    String motivo, {
    bool esGastoEsencial = true,
  }) {
    if (!amount.isFinite || amount <= 0 || amount > saldoBilletera) {
      return false;
    }
    saldoBilletera -= amount;
    _anotar(
      TipoMovimiento.retiro,
      amount,
      motivo.trim().isNotEmpty
          ? motivo.trim()
          : (esGastoEsencial ? 'Gasto necesario' : 'Microgasto o antojo'),
      esGastoEsencial: esGastoEsencial,
    );
    _guardarDatosPersonales();
    _avisar();
    return true;
  }

  double get totalSaved => wishes.fold(0.0, (s, w) => s + w.saved);

  double get savedThisMonth {
    final now = DateTime.now();
    return deposits
        .where((d) => d.date.year == now.year && d.date.month == now.month)
        .fold(0.0, (s, d) => s + d.amount);
  }

  double get savedThisWeek {
    final today = DateTime.now();
    final start = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    return deposits
        .where((d) => !d.date.isBefore(start))
        .fold(0.0, (sum, d) => sum + d.amount);
  }

  double get savedThisMonthNet => deposits
      .where(
        (d) =>
            d.date.year == DateTime.now().year &&
            d.date.month == DateTime.now().month,
      )
      .fold(0.0, (sum, d) => sum + d.amount);

  void addWish(Deseo w) {
    wishes.add(w);
    _guardarDatosPersonales();
    _avisar();
  }

  void removeWish(Deseo w) {
    if (!wishes.remove(w)) return;
    if (w.saved > 0) {
      saldoBilletera += w.saved;
      _anotar(TipoMovimiento.deDeseo, w.saved, '${w.name} (cancelado)');
    }
    deposits.removeWhere((d) => d.wishName == w.name);
    _guardarDatosPersonales();
    _avisar();
  }

  void updateWishGoal(Deseo w, double goal) {
    if (!goal.isFinite || goal <= 0) return;
    w.goal = goal;
    _guardarDatosPersonales();
    _avisar();
  }

  /// Devuelve true si con este ahorro se alcanzó la meta del deseo.
  bool deposit(Deseo w, double amount) {
    if (!amount.isFinite || amount <= 0) return false;
    if (saldoBilletera < amount) return false;

    saldoBilletera -= amount;
    final before = w.saved;
    w.saved += amount;
    deposits.insert(0, Deposito(w.name, amount, DateTime.now()));
    _anotar(TipoMovimiento.aDeseo, amount, 'Para: ${w.name}');
    _guardarDatosPersonales();
    _avisar();
    return before < w.goal && w.saved >= w.goal;
  }

  bool withdraw(Deseo w, double amount) {
    if (amount <= 0 || amount > w.saved) return false;

    w.saved -= amount;
    saldoBilletera += amount;
    deposits.insert(0, Deposito(w.name, -amount, DateTime.now()));
    _anotar(TipoMovimiento.deDeseo, amount, 'De: ${w.name}');
    _guardarDatosPersonales();
    _avisar();
    return true;
  }
}
