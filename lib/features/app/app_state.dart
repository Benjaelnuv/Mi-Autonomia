import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../data/calendario/configuracion_bd.dart';
import '../../data/calendario/modelos_calendario.dart';
import '../../data/calendario/repositorio_calendario.dart';
import '../../data/calendario/repositorio_local.dart';
import '../../services/agenda_widget_service.dart';
import '../../services/storage_service.dart';
import '../../core/theme.dart';
import '../calendario/cumpleanos_helper.dart';
import '../ciclo/ciclo_menstrual.dart';

part 'app_state_modelos.dart';
part 'app_state_economia.dart';
part 'app_state_salud.dart';

// ----------------------------------------------------------------- Estado

/// Estado único de la app (prototipo: todo vive en memoria).
enum Sexo { mujer, hombre }

typedef AppState = EstadoAplicacion;

class EstadoAplicacion extends ChangeNotifier {
  StorageService? _storage;

  /// PIN propio de 4 números. Vacío = sin PIN (Ley 21.719: nunca un PIN
  /// por defecto conocido como 1234).
  String pin = '';
  bool pinEnabled = true;
  int failedPinAttempts = 0;
  DateTime? pinLockedUntil;
  bool darkMode = false;
  bool accessibilityLargeText = false;
  bool accessibilityHighContrast = false;
  bool accessibilityReduceMotion = false;
  bool accessibilityAutoRead = false;

  /// Tamaño de letra en 3 niveles: 1,0 (Normal), 1,35 (Grande), 1,75 (Muy grande).
  static const List<double> nivelesEscalaTexto = [1.0, 1.35, 1.75];
  double escalaTexto = 1.0;

  /// Meta diaria de vasos de agua elegida por la persona. 0 = conteo libre.
  int metaVasos = minWaterGlasses;

  /// Pasos contados hoy (sensor del teléfono o respaldo manual) y meta diaria.
  int pasosHoy = 0;
  int metaPasos = 4000;
  String? _diaPasos;
  int? _baseSensorPasos;

  /// Medición de sueño: hora en que se acostó y minutos dormidos registrados hoy.
  DateTime? inicioSueno;
  int minutosSuenoHoy = 0;
  String? _diaSueno;

  /// Velocidad de lectura de la voz (0,3 a 0,7). Por defecto 0,47.
  double velocidadVoz = 0.47;

  /// Voz elegida en Ajustes (nombre del motor). `null` = automática.
  String? vozPreferida;

  /// Consentimiento para enviar preguntas al asistente en internet
  /// (Ley 21.719). Sin él, el asistente solo responde en modo manual.
  bool asistenteConsentimiento = false;

  /// Modo manual: el asistente responde solo con datos del teléfono.
  bool asistenteModoManual = false;

  /// `true` si hay un PIN propio guardado.
  bool get tienePin => RegExp(r'^[0-9]{4}$').hasMatch(pin);

  /// Si está activo, "Mi salud" y el ciclo piden el PIN al entrar, para
  /// proteger los datos íntimos cuando se presta el teléfono.
  bool pinSaludHabilitado = false;

  /// Lo asigna `main.dart`: reprograma las alarmas cuando cambian las
  /// rutinas. Queda en `null` en los tests (sin plugins nativos).
  void Function(List<Rutina> rutinas)? alCambiarRutinas;

  Future<void> configure(StorageService storage) async {
    _storage = storage;
    username = storage.getString('username');
    profileImagePath = storage.getString('profileImagePath');
    profileAvatar = storage.getString('profileAvatar') ?? '😊';
    emergencyPhone = storage.getString('emergencyPhone');
    emergencyContactName = storage.getString('emergencyContactName');
    comunaSeleccionada = storage.getString('comunaSeleccionada') ?? 'providencia';
    final storedBirthday = storage.getString('birthday');
    birthday = storedBirthday == null
        ? null
        : DateTime.tryParse(storedBirthday);
    ultimoAnioCumpleanosCelebrado = storage.getInt(
      'ultimoAnioCumpleanosCelebrado',
    );
    final storedSex = storage.getString('sex');
    // Un valor dañado ya no impide abrir la app: se pide registrarse de nuevo.
    sex = Sexo.values.asNameMap()[storedSex];
    final securePin = await storage.getSecurePin();
    final legacyPin = storage.getString('pin');
    pin = securePin ?? legacyPin ?? '';
    // Migrate old plaintext PINs and remove them from SharedPreferences.
    if (pin.isNotEmpty) await storage.setSecurePin(pin);
    if (legacyPin != null) {
      await storage.remove('pin');
    }
    // Sin PIN propio no se bloquea: se pide crearlo desde el Inicio.
    pinEnabled = (storage.getBool('pinEnabled') ?? true) && tienePin;
    failedPinAttempts = storage.getInt('pinFailedAttempts') ?? 0;
    final lockedUntilMillis = storage.getInt('pinLockedUntil');
    pinLockedUntil = lockedUntilMillis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(lockedUntilMillis);
    if (pinLockedUntil != null && !pinLockedOut) {
      pinLockedUntil = null;
      failedPinAttempts = 0;
      await _savePinLockout();
    }
    darkMode = storage.getBool('darkMode') ?? false;
    accessibilityLargeText = storage.getBool('accessibilityLargeText') ?? false;
    accessibilityHighContrast =
        storage.getBool('accessibilityHighContrast') ?? false;
    accessibilityReduceMotion =
        storage.getBool('accessibilityReduceMotion') ?? false;
    accessibilityAutoRead = storage.getBool('accessibilityAutoRead') ?? true;
    final escala = storage.getDouble('escalaTexto');
    escalaTexto = escala != null && nivelesEscalaTexto.contains(escala)
        ? escala
        : (accessibilityLargeText ? 1.35 : 1.0);
    final meta = storage.getInt('metaVasos');
    metaVasos = meta != null && meta >= 0 && meta <= 20 ? meta : minWaterGlasses;
    _cargarPasosYSueno(storage);
    final velocidad = storage.getDouble('velocidadVoz');
    velocidadVoz = velocidad != null && velocidad >= 0.25 && velocidad <= 0.75
        ? velocidad
        : 0.50;
    vozPreferida = storage.getString('vozPreferida');
    asistenteConsentimiento =
        storage.getBool('asistenteConsentimiento') ?? false;
    asistenteModoManual = storage.getBool('asistenteModoManual') ?? false;
    pinSaludHabilitado = storage.getBool('pinSaludHabilitado') ?? false;
    _cargarCiclo(storage);
    _cargarTurnoPerfil(storage);
    _configurarCalendario(storage);
    _cargarDatosPersonales(storage);
    _cargarRutinas(storage);
    notifyListeners();
  }

  void setPinSaludHabilitado(bool enabled) {
    if (pinSaludHabilitado == enabled) return;
    pinSaludHabilitado = enabled;
    _storage?.setBool('pinSaludHabilitado', enabled);
    notifyListeners();
  }

  /// `true` cuando entrar a "Mi salud" debe pedir el PIN.
  bool get saludProtegidaConPin => pinEnabled && pinSaludHabilitado;

  void setDarkMode(bool enabled) {
    if (darkMode == enabled) return;
    darkMode = enabled;
    _storage?.setBool('darkMode', enabled);
    notifyListeners();
  }

  void setAccessibilityLargeText(bool enabled) {
    if (accessibilityLargeText == enabled) return;
    accessibilityLargeText = enabled;
    _storage?.setBool('accessibilityLargeText', enabled);
    notifyListeners();
  }

  void setEscalaTexto(double escala) {
    if (!nivelesEscalaTexto.contains(escala) || escalaTexto == escala) return;
    escalaTexto = escala;
    accessibilityLargeText = escala > 1.0;
    _storage
      ?..setDouble('escalaTexto', escala)
      ..setBool('accessibilityLargeText', accessibilityLargeText);
    notifyListeners();
  }

  void setMetaVasos(int vasos) {
    final valor = vasos.clamp(0, maxWaterGlasses);
    if (metaVasos == valor) return;
    metaVasos = valor;
    _storage?.setInt('metaVasos', valor);
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void _cargarPasosYSueno(StorageService storage) {
    final hoy = dayKey(DateTime.now());
    final metaP = storage.getInt('metaPasos');
    metaPasos = metaP != null && metaP >= 1000 && metaP <= 20000 ? metaP : 4000;
    _diaPasos = storage.getString('diaPasos');
    if (_diaPasos == hoy) {
      pasosHoy = storage.getInt('pasosHoy') ?? 0;
      _baseSensorPasos = storage.getInt('baseSensorPasos');
    } else {
      pasosHoy = 0;
      _baseSensorPasos = null;
      _diaPasos = hoy;
    }

    final inicioIso = storage.getString('inicioSueno');
    inicioSueno = inicioIso != null ? DateTime.tryParse(inicioIso) : null;
    _diaSueno = storage.getString('diaSueno');
    if (_diaSueno == hoy) {
      minutosSuenoHoy = storage.getInt('minutosSuenoHoy') ?? 0;
    } else {
      minutosSuenoHoy = 0;
      _diaSueno = hoy;
    }
  }

  /// Actualiza los pasos de hoy a partir del contador acumulado del sensor.
  void actualizarPasosDesdeSensor(int totalSensor, {DateTime? ahora}) {
    final hoy = dayKey(ahora ?? DateTime.now());
    if (_diaPasos != hoy) {
      _diaPasos = hoy;
      _baseSensorPasos = totalSensor;
      pasosHoy = 0;
    }
    if (_baseSensorPasos == null || totalSensor < _baseSensorPasos!) {
      // Primer dato del día o el teléfono se reinició.
      _baseSensorPasos = totalSensor;
    }
    final calculados = (totalSensor - _baseSensorPasos!).clamp(0, 100000);
    if (calculados <= pasosHoy) return;
    pasosHoy = calculados;
    _storage?.setString('diaPasos', hoy);
    _storage?.setInt('pasosHoy', pasosHoy);
    _storage?.setInt('baseSensorPasos', _baseSensorPasos!);
    notifyListeners();
  }

  /// Suma pasos manualmente (respaldo en equipos/emuladores sin sensor).
  void sumarPasosManual(int cantidad, {DateTime? ahora}) {
    if (cantidad <= 0) return;
    final hoy = dayKey(ahora ?? DateTime.now());
    if (_diaPasos != hoy) {
      _diaPasos = hoy;
      pasosHoy = 0;
      _baseSensorPasos = null;
    }
    pasosHoy = (pasosHoy + cantidad).clamp(0, 100000);
    _storage?.setString('diaPasos', hoy);
    _storage?.setInt('pasosHoy', pasosHoy);
    notifyListeners();
  }

  /// Marca el inicio del descanso nocturno (persiste aunque se cierre la app).
  void iniciarSueno({DateTime? ahora}) {
    final t = ahora ?? DateTime.now();
    inicioSueno = t;
    _storage?.setString('inicioSueno', t.toIso8601String());
    notifyListeners();
  }

  /// Finaliza el descanso y calcula los minutos reales dormidos.
  int finalizarSueno({DateTime? ahora}) {
    final inicio = inicioSueno;
    if (inicio == null) return 0;
    final fin = ahora ?? DateTime.now();
    final mins = fin.difference(inicio).inMinutes.clamp(1, 960);
    final hoy = dayKey(fin);
    inicioSueno = null;
    _diaSueno = hoy;
    minutosSuenoHoy = mins;
    _storage?.remove('inicioSueno');
    _storage?.setString('diaSueno', hoy);
    _storage?.setInt('minutosSuenoHoy', mins);
    notifyListeners();
    return mins;
  }

  /// Registra manualmente las horas/minutos de sueño de hoy.
  void registrarSuenoManual(int minutos, {DateTime? ahora}) {
    final hoy = dayKey(ahora ?? DateTime.now());
    inicioSueno = null;
    _diaSueno = hoy;
    minutosSuenoHoy = minutos.clamp(0, 960);
    _storage?.remove('inicioSueno');
    _storage?.setString('diaSueno', hoy);
    _storage?.setInt('minutosSuenoHoy', minutosSuenoHoy);
    notifyListeners();
  }

  void setVelocidadVoz(double velocidad) {
    final valor = velocidad.clamp(0.25, 0.75).toDouble();
    if (velocidadVoz == valor) return;
    velocidadVoz = valor;
    _storage?.setDouble('velocidadVoz', valor);
    notifyListeners();
  }

  void setAsistenteConsentimiento(bool acepta) {
    if (asistenteConsentimiento == acepta) return;
    asistenteConsentimiento = acepta;
    _storage?.setBool('asistenteConsentimiento', acepta);
    notifyListeners();
  }

  void setAsistenteModoManual(bool manual) {
    if (asistenteModoManual == manual) return;
    asistenteModoManual = manual;
    _storage?.setBool('asistenteModoManual', manual);
    notifyListeners();
  }

  void setVozPreferida(String? voz) {
    if (vozPreferida == voz) return;
    vozPreferida = voz;
    if (voz == null) {
      _storage?.remove('vozPreferida');
    } else {
      _storage?.setString('vozPreferida', voz);
    }
    notifyListeners();
  }

  void setAccessibilityHighContrast(bool enabled) {
    if (accessibilityHighContrast == enabled) return;
    accessibilityHighContrast = enabled;
    _storage?.setBool('accessibilityHighContrast', enabled);
    notifyListeners();
  }

  void setAccessibilityReduceMotion(bool enabled) {
    if (accessibilityReduceMotion == enabled) return;
    accessibilityReduceMotion = enabled;
    _storage?.setBool('accessibilityReduceMotion', enabled);
    notifyListeners();
  }

  void setAccessibilityAutoRead(bool enabled) {
    if (accessibilityAutoRead == enabled) return;
    accessibilityAutoRead = enabled;
    _storage?.setBool('accessibilityAutoRead', enabled);
    notifyListeners();
  }

  // Perfil (registro)
  String? username;
  Sexo? sex;
  DateTime? birthday;
  int? ultimoAnioCumpleanosCelebrado;
  String? profileImagePath;
  String profileAvatar = '😊';
  String? emergencyPhone;
  String? emergencyContactName;
  String comunaSeleccionada = 'providencia';
  String get comuna => comunaSeleccionada;
  TurnoLaboral? workShift;

  bool esCumpleanosHoy([DateTime? ahora]) =>
      esCumpleanosEnFecha(birthday, ahora ?? DateTime.now());

  bool debeMostrarCelebracionCumpleanosHoy([DateTime? ahora]) {
    final hoy = ahora ?? DateTime.now();
    return esCumpleanosEnFecha(birthday, hoy) &&
        ultimoAnioCumpleanosCelebrado != hoy.year;
  }

  void marcarCumpleanosCelebrado([DateTime? ahora]) {
    final anio = (ahora ?? DateTime.now()).year;
    ultimoAnioCumpleanosCelebrado = anio;
    _storage?.setInt('ultimoAnioCumpleanosCelebrado', anio);
    notifyListeners();
  }

  void setEmergencyContact({String? name, String? phone}) {
    final limpioTel = phone?.replaceAll(RegExp(r'[^0-9+]'), '').trim();
    final limpioNom = name?.trim();
    emergencyPhone = (limpioTel == null || limpioTel.isEmpty) ? null : limpioTel;
    emergencyContactName =
        (limpioNom == null || limpioNom.isEmpty) ? null : limpioNom;
    if (emergencyPhone == null) {
      _storage?.remove('emergencyPhone');
    } else {
      _storage?.setString('emergencyPhone', emergencyPhone!);
    }
    if (emergencyContactName == null) {
      _storage?.remove('emergencyContactName');
    } else {
      _storage?.setString('emergencyContactName', emergencyContactName!);
    }
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void setComuna(String comunaId) {
    comunaSeleccionada = comunaId.toLowerCase().trim();
    _storage?.setString('comunaSeleccionada', comunaSeleccionada);
    notifyListeners();
  }

  bool get registered => username != null && sex != null;

  /// El módulo "Mi regla" solo se muestra a mujeres.
  bool get showCycle => sex == Sexo.mujer;

  void updateProfile({
    required String name,
    DateTime? birthday,
    String? imagePath,
    required String avatar,
    String? emergencyPhone,
  }) {
    final cambioCumpleanos = this.birthday != birthday;
    username = name;
    this.birthday = birthday;
    if (cambioCumpleanos &&
        birthday != null &&
        esCumpleanosEnFecha(birthday, DateTime.now())) {
      ultimoAnioCumpleanosCelebrado = null;
      _storage?.remove('ultimoAnioCumpleanosCelebrado');
    }
    profileImagePath = imagePath;
    profileAvatar = avatar;
    this.emergencyPhone = emergencyPhone?.trim();
    _storage
      ?..setString('username', name)
      ..setString('profileAvatar', avatar);
    if (birthday == null) {
      _storage?.remove('birthday');
    } else {
      _storage?.setString('birthday', birthday.toIso8601String());
    }
    if (imagePath == null) {
      _storage?.remove('profileImagePath');
    } else {
      _storage?.setString('profileImagePath', imagePath);
    }
    if (this.emergencyPhone == null || this.emergencyPhone!.isEmpty) {
      _storage?.remove('emergencyPhone');
    } else {
      _storage?.setString('emergencyPhone', this.emergencyPhone!);
    }
    notifyListeners();
    // El widget SOS del escritorio llama al teléfono de apoyo guardado.
    actualizarWidgetAndroid();
  }

  void register(
    String name,
    Sexo s, {
    String pin = '',
    bool pinEnabled = true,
  }) {
    username = name;
    sex = s;
    this.pin = pin;
    this.pinEnabled = pinEnabled && tienePin;
    if (tienePin) unawaited(_storage?.setSecurePin(pin));
    _storage
      ?..setString('username', name)
      ..setString('sex', s.name)
      ..setBool('pinEnabled', this.pinEnabled);
    notifyListeners();
  }

  Future<void> resetApp() async {
    await _storage?.clear();
    await _storage?.removeSecurePin();
    username = null;
    sex = null;
    birthday = null;
    ultimoAnioCumpleanosCelebrado = null;
    profileImagePath = null;
    profileAvatar = '😊';
    emergencyPhone = null;
    emergencyContactName = null;
    workShift = null;
    pin = '';
    pinEnabled = false;
    escalaTexto = 1.0;
    metaVasos = minWaterGlasses;
    pasosHoy = 0;
    metaPasos = 4000;
    _diaPasos = null;
    _baseSensorPasos = null;
    inicioSueno = null;
    minutosSuenoHoy = 0;
    _diaSueno = null;
    velocidadVoz = 0.47;
    vozPreferida = null;
    asistenteConsentimiento = false;
    asistenteModoManual = false;
    failedPinAttempts = 0;
    pinLockedUntil = null;
    darkMode = false;
    accessibilityLargeText = false;
    accessibilityHighContrast = false;
    accessibilityReduceMotion = false;
    accessibilityAutoRead = true;
    pinSaludHabilitado = false;
    // Antes estos datos quedaban en memoria y los veía la siguiente persona
    // que se registraba (BUG-08).
    _eventosRemotos.clear();
    _turnosRemotos.clear();
    _eventosRutina.clear();
    final storage = _storage;
    if (storage != null) {
      _configurarCalendario(storage);
    } else {
      _repoLocal = RepositorioCalendarioLocal.enMemoria();
    }
    routines.clear();
    alCambiarRutinas?.call(const []);
    tasks.clear();
    wishes.clear();
    deposits.clear();
    saldoBilletera = 0;
    meals.clear();
    periodStarts.clear();
    periodLength = CicloMenstrual.duracionReglaPorDefecto;
    notifyListeners();
  }

  bool changePin(String currentPin, String newPin) {
    if (!tienePin ||
        currentPin != pin ||
        !RegExp(r'^[0-9]{4}$').hasMatch(newPin)) {
      return false;
    }
    pin = newPin;
    unawaited(_storage?.setSecurePin(newPin));
    notifyListeners();
    return true;
  }

  /// Permite crear un nuevo PIN cuando el usuario no tenía uno configurado.
  bool crearPin(String newPin) {
    if (!RegExp(r'^[0-9]{4}$').hasMatch(newPin)) return false;
    pin = newPin;
    pinEnabled = true;
    unawaited(_storage?.setSecurePin(newPin));
    _storage?.setBool('pinEnabled', true);
    notifyListeners();
    return true;
  }

  /// Activa o desactiva la protección por PIN.
  void setPinHabilitado(bool habilitado) {
    // Sin PIN propio no se puede activar el bloqueo: primero hay que crearlo.
    if (habilitado && !tienePin) return;
    pinEnabled = habilitado;
    _storage?.setBool('pinEnabled', habilitado);
    notifyListeners();
  }

  bool get pinLockedOut {
    final until = pinLockedUntil;
    return until != null && until.isAfter(DateTime.now());
  }

  int get pinLockoutSecondsRemaining {
    final until = pinLockedUntil;
    if (until == null) return 0;
    final remaining = until.difference(DateTime.now()).inSeconds;
    return remaining < 0 ? 0 : remaining + 1;
  }

  void recordPinFailure() {
    if (pinLockedOut) return;
    failedPinAttempts++;
    if (failedPinAttempts >= 5) {
      pinLockedUntil = DateTime.now().add(const Duration(seconds: 60));
    }
    unawaited(_savePinLockout());
    notifyListeners();
  }

  void resetPinFailures() {
    if (failedPinAttempts == 0 && pinLockedUntil == null) return;
    failedPinAttempts = 0;
    pinLockedUntil = null;
    unawaited(_savePinLockout());
    notifyListeners();
  }

  Future<void> _savePinLockout() async {
    final storage = _storage;
    if (storage == null) return;
    await storage.setInt('pinFailedAttempts', failedPinAttempts);
    if (pinLockedUntil == null) {
      await storage.remove('pinLockedUntil');
    } else {
      await storage.setInt(
        'pinLockedUntil',
        pinLockedUntil!.millisecondsSinceEpoch,
      );
    }
  }

  // ------------------------------------------------------------- Calendario
  // Turnos y eventos. Lo que se crea en la app se guarda en el teléfono. Si
  // hay base de datos configurada (data/calendario/configuracion_bd.dart),
  // también se leen y guardan allá.

  RepositorioCalendarioLocal _repoLocal =
      RepositorioCalendarioLocal.enMemoria();
  RepositorioCalendario? _repoRemoto;
  final List<EventoCalendario> _eventosRemotos = [];
  final List<TurnoCalendario> _turnosRemotos = [];
  final List<EventoCalendario> _eventosRutina = [];

  bool calendarSyncing = false;
  String? calendarSyncError;
  DateTime? calendarLastSync;

  bool get databaseConnected => _repoRemoto != null;

  void _configurarCalendario(StorageService storage) {
    _repoLocal = RepositorioCalendarioLocal(storage);
    _repoRemoto = crearRepositorioRemoto(
      ConfiguracionBaseDatos.desdeEntorno(usuarioPorDefecto: username),
    );
  }

  /// Permite cambiar los repositorios (tests o conexión en tiempo real).
  void useCalendarRepositories({
    RepositorioCalendarioLocal? local,
    RepositorioCalendario? remote,
  }) {
    if (local != null) _repoLocal = local;
    _repoRemoto = remote;
    _eventosRemotos.clear();
    _turnosRemotos.clear();
    notifyListeners();
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Todos los eventos: teléfono + base de datos + rutinas.
  List<EventoCalendario> get calendarEvents => [
    ..._repoLocal.todosLosEventos,
    ..._eventosRemotos,
    ..._eventosRutina,
  ];

  /// Turnos con fecha: teléfono + base de datos (sin el turno fijo del perfil).
  List<TurnoCalendario> get calendarShifts => [
    ..._repoLocal.todosLosTurnos,
    ..._turnosRemotos,
  ];

  List<EventoCalendario> eventsFor(DateTime date) =>
      calendarEvents.where((e) => _mismoDia(e.date, date)).toList()
        ..sort((a, b) => minutosDelDia(a.time) - minutosDelDia(b.time));

  /// Eventos únicos del usuario en [date] (excluye clones repetitivos de rutinas).
  List<EventoCalendario> personalEventsFor(DateTime date) => calendarEvents
      .where((e) => e.origen != OrigenDato.rutina && _mismoDia(e.date, date))
      .toList()
    ..sort((a, b) => minutosDelDia(a.time) - minutosDelDia(b.time));

  /// Turnos puntuales (evento único en esa fecha), sin el horario fijo semanal.
  List<TurnoCalendario> punctualShiftsFor(DateTime date) =>
      calendarShifts.where((t) => _mismoDia(t.date, date)).toList()
        ..sort((a, b) => minutosDelDia(a.start) - minutosDelDia(b.start));

  /// Indica si en [date] aplica el horario fijo semanal configurado en Mi perfil.
  bool hasFixedShiftOn(DateTime date) {
    final fixed = workShift;
    return fixed != null && fixed.weekdays.contains(date.weekday);
  }

  /// Turnos de un día. Si existe un turno puntual o turno cubierto anotado
  /// específicamente para [date], reemplaza al turno fijo semanal solo por ese
  /// día para evitar duplicados y falsos avisos de superposición.
  List<TurnoCalendario> shiftsFor(DateTime date) {
    final list = punctualShiftsFor(date);
    if (list.isNotEmpty) return list;
    final fixed = workShift;
    if (fixed != null && fixed.weekdays.contains(date.weekday)) {
      list.add(
        TurnoCalendario(
          id: 'perfil-${dayKey(date)}',
          title: fixed.description,
          date: date,
          start: fixed.inicioParaDia(date.weekday),
          end: fixed.finParaDia(date.weekday),
          origen: OrigenDato.perfil,
        ),
      );
    }
    return list
      ..sort((a, b) => minutosDelDia(a.start) - minutosDelDia(b.start));
  }

  /// Cuántos turnos y eventos reales hay entre dos fechas (ambas incluidas).
  ({int shifts, int events}) calendarCount(DateTime from, DateTime to) {
    var shifts = 0;
    var events = 0;
    for (
      var d = DateTime(from.year, from.month, from.day);
      !d.isAfter(to);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      shifts += shiftsFor(d).length;
      events += personalEventsFor(d).length;
    }
    return (shifts: shifts, events: events);
  }

  /// Trae desde la base de datos los turnos y eventos del mes (con una
  /// semana de margen). Sin base de datos configurada no hace nada.
  Future<void> syncCalendar(DateTime month) async {
    final remote = _repoRemoto;
    if (remote == null || calendarSyncing) return;
    final from = DateTime(month.year, month.month, 1 - 7);
    final to = DateTime(month.year, month.month + 1, 7);
    calendarSyncing = true;
    calendarSyncError = null;
    notifyListeners();
    try {
      final events = await remote.obtenerEventos(from, to);
      final shifts = await remote.obtenerTurnos(from, to);
      _eventosRemotos
        ..removeWhere((e) => fechaEnRango(e.date, from, to))
        ..addAll(events);
      _turnosRemotos
        ..removeWhere((t) => fechaEnRango(t.date, from, to))
        ..addAll(shifts);
      calendarLastSync = DateTime.now();
    } on ErrorBaseDatos catch (e) {
      calendarSyncError = e.mensaje;
    } finally {
      calendarSyncing = false;
      notifyListeners();
    }
  }

  /// Guarda un evento y lo devuelve (para programar su notificación).
  /// Queda en la base de datos si hay conexión (`origen == remoto`); si no,
  /// en el teléfono.
  Future<EventoCalendario> addCalendarEvent(
    String title,
    DateTime date, {
    TimeOfDay? time,
    Duration? duration,
  }) async {
    final event = EventoCalendario(
      title: title,
      date: date,
      time: time,
      duration: duration,
    );
    final remote = _repoRemoto;
    if (remote != null) {
      try {
        final saved = await remote.guardarEvento(event);
        _eventosRemotos.add(saved);
        notifyListeners();
        return saved;
      } on ErrorBaseDatos catch (e) {
        calendarSyncError = e.mensaje;
      }
    }
    await _repoLocal.guardarEvento(event);
    notifyListeners();
    return event;
  }

  /// Vuelve a guardar un evento del teléfono (p. ej. tras asignarle su
  /// notificación), para no perder el id del recordatorio al reiniciar.
  Future<void> saveLocalEvent(EventoCalendario event) async {
    if (event.origen == OrigenDato.local) await _repoLocal.guardarEvento(event);
  }

  /// Borra un evento. Devuelve `false` si la base de datos no respondió.
  Future<bool> removeCalendarEvent(EventoCalendario event) async {
    switch (event.origen) {
      case OrigenDato.local:
        await _repoLocal.eliminarEvento(event.id);
      case OrigenDato.remoto:
        final remote = _repoRemoto;
        if (remote != null) {
          try {
            await remote.eliminarEvento(event.id);
          } on ErrorBaseDatos catch (e) {
            calendarSyncError = e.mensaje;
            notifyListeners();
            return false;
          }
        }
        _eventosRemotos.removeWhere((e) => e.id == event.id);
      case OrigenDato.rutina:
      case OrigenDato.perfil:
        _eventosRutina.remove(event);
    }
    notifyListeners();
    return true;
  }

  /// Guarda un turno con fecha. Igual que [addCalendarEvent].
  Future<bool> addCalendarShift(TurnoCalendario shift) async {
    final remote = _repoRemoto;
    if (remote != null) {
      try {
        _turnosRemotos.add(await remote.guardarTurno(shift));
        notifyListeners();
        return true;
      } on ErrorBaseDatos catch (e) {
        calendarSyncError = e.mensaje;
      }
    }
    await _repoLocal.guardarTurno(shift);
    notifyListeners();
    return false;
  }

  Future<bool> removeCalendarShift(TurnoCalendario shift) async {
    switch (shift.origen) {
      case OrigenDato.local:
        await _repoLocal.eliminarTurno(shift.id);
      case OrigenDato.remoto:
        final remote = _repoRemoto;
        if (remote != null) {
          try {
            await remote.eliminarTurno(shift.id);
          } on ErrorBaseDatos catch (e) {
            calendarSyncError = e.mensaje;
            notifyListeners();
            return false;
          }
        }
        _turnosRemotos.removeWhere((t) => t.id == shift.id);
      case OrigenDato.rutina:
      case OrigenDato.perfil:
        return false; // El turno fijo se cambia en "Mi perfil".
    }
    notifyListeners();
    return true;
  }

  // Turno fijo del perfil (se repite los días elegidos).
  void setWorkShift(TurnoLaboral? shift) {
    workShift = shift;
    if (shift == null) {
      _storage?.remove('workShift');
    } else {
      _storage?.setJson('workShift', {
        'description': shift.description,
        'weekdays': shift.weekdays.toList(),
        'start': horaAJson(shift.start),
        'end': horaAJson(shift.end),
        'flexible': shift.flexible,
        if (shift.horariosPorDia.isNotEmpty)
          'horariosPorDia': {
            for (final entry in shift.horariosPorDia.entries)
              '${entry.key}': {
                'start': horaAJson(entry.value.inicio),
                'end': horaAJson(entry.value.fin),
              },
          },
      });
    }
    notifyListeners();
  }

  void _cargarTurnoPerfil(StorageService storage) {
    try {
      final json = storage.getJson('workShift');
      if (json == null) return;
      final porDia = <int, HorarioDiaTurno>{};
      final rawPorDia = json['horariosPorDia'];
      if (rawPorDia is Map) {
        for (final entry in rawPorDia.entries) {
          final dia = int.tryParse(entry.key.toString());
          if (dia == null || dia < 1 || dia > 7) continue;
          if (entry.value is! Map) continue;
          final mapa = Map<String, dynamic>.from(entry.value as Map);
          final inicio = horaDesdeJson(mapa['start']);
          final fin = horaDesdeJson(mapa['end']);
          if (inicio != null && fin != null) {
            porDia[dia] = HorarioDiaTurno(inicio: inicio, fin: fin);
          }
        }
      }
      workShift = TurnoLaboral(
        description: (json['description'] ?? 'Mi turno').toString(),
        weekdays: {
          for (final d in (json['weekdays'] as List<dynamic>? ?? const []))
            (d as num).toInt(),
        },
        start: horaDesdeJson(json['start']),
        end: horaDesdeJson(json['end']),
        flexible: json['flexible'] as bool? ?? true,
        horariosPorDia: porDia,
      );
    } on Object {
      workShift = null;
    }
  }

  // Rutinas
  final List<Rutina> routines = [];

  void addRoutine(Rutina routine) {
    routines.add(routine);
    _addRoutineCalendarEvents(routine);
    _rutinasCambiaron();
  }

  void updateRoutine(Rutina oldRoutine, Rutina updatedRoutine) {
    final index = routines.indexOf(oldRoutine);
    if (index < 0) return;
    _eventosRutina.removeWhere(
      (event) => event.title == 'Rutina: ${oldRoutine.title}',
    );
    // Conserva el id: la alarma y su historial siguen siendo de esta rutina.
    updatedRoutine.id = oldRoutine.id;
    routines[index] = updatedRoutine;
    _addRoutineCalendarEvents(updatedRoutine);
    _rutinasCambiaron();
  }

  void removeRoutine(Rutina routine) {
    routines.remove(routine);
    _eventosRutina.removeWhere(
      (event) => event.title == 'Rutina: ${routine.title}',
    );
    _rutinasCambiaron();
  }

  /// Marca o desmarca un paso. Devuelve `true` si con este toque la rutina
  /// quedó completa (para celebrar el logro).
  bool togglePasoRutina(Rutina routine, PasoRutina paso) {
    final antes = routine.exitosa;
    paso.done = !paso.done;
    routine.diaPasos = dayKey(DateTime.now());
    _guardarRutinas();
    notifyListeners();
    return !antes && routine.exitosa;
  }

  /// Si el avance de los pasos es de otro día, la rutina parte de cero.
  void prepararRutinaParaHoy(Rutina routine) {
    final hoy = dayKey(DateTime.now());
    if (routine.diaPasos == hoy) return;
    for (final paso in routine.pasos) {
      paso.done = false;
    }
    routine.diaPasos = hoy;
    _guardarRutinas();
    notifyListeners();
  }

  Rutina? rutinaPorId(String? id) {
    if (id == null) return null;
    for (final r in routines) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// `true` si hoy se completó al menos una rutina (premio de la moneda).
  bool get algunaRutinaCompletadaHoy {
    final hoy = dayKey(DateTime.now());
    return routines.any((r) => r.exitosa && r.diaPasos == hoy);
  }

  void _rutinasCambiaron() {
    _guardarRutinas();
    notifyListeners();
    alCambiarRutinas?.call(List.unmodifiable(routines));
  }

  void _guardarRutinas() {
    _storage?.setString(
      'routines',
      jsonEncode([for (final r in routines) r.toJson()]),
    );
  }

  void _cargarRutinas(StorageService storage) {
    routines
      ..clear()
      ..addAll(
        _leerLista(storage, 'routines').map(Rutina.fromJson).whereType<Rutina>(),
      );
    _eventosRutina.clear();
    for (final r in routines) {
      _addRoutineCalendarEvents(r);
    }
  }

  void _addRoutineCalendarEvents(Rutina routine) {
    final dates = <DateTime>[];
    final today = DateTime.now();
    switch (routine.type) {
      case TipoRutina.diaria:
        for (var i = 0; i < 30; i++) {
          dates.add(DateTime(today.year, today.month, today.day + i));
        }
      case TipoRutina.semanal:
        for (var i = 0; i < 84; i++) {
          final date = DateTime(today.year, today.month, today.day + i);
          if (routine.weekdays.contains(date.weekday)) dates.add(date);
        }
      case TipoRutina.diaEspecial:
        if (routine.specialDate != null) dates.add(routine.specialDate!);
    }
    for (final date in dates) {
      _eventosRutina.add(
        EventoCalendario(
          title: 'Rutina: ${routine.title}',
          date: date,
          time: routine.time,
          origen: OrigenDato.rutina,
        ),
      );
    }
  }

  // Tareas
  final List<ElementoTarea> tasks = [];

  List<ElementoTarea> tareasDelDia(
    DateTime dia, {
    DateTime? referenciaHoy,
  }) {
    final ref = referenciaHoy ?? DateTime.now();
    return [
      for (final t in tasks)
        if (t.correspondeADia(dia, referenciaHoy: ref)) t,
    ];
  }

  List<ElementoTarea> tareasDeHoy({DateTime? ahora}) {
    final ref = ahora ?? DateTime.now();
    return tareasDelDia(
      DateTime(ref.year, ref.month, ref.day),
      referenciaHoy: ref,
    );
  }

  List<ElementoTarea> tareasNoCompletadasAnteriores({
    DateTime? ahora,
    bool soloSinDescartar = true,
    int maxDiasAtras = 1,
  }) {
    final ref = ahora ?? DateTime.now();
    final hoyUtc = DateTime.utc(ref.year, ref.month, ref.day);
    final lista = <ElementoTarea>[];
    for (final t in tasks) {
      final f = t.fecha;
      if (f == null || t.done) continue;
      if (soloSinDescartar && t.avisoDescartado) continue;
      final diffDias = hoyUtc
          .difference(DateTime.utc(f.year, f.month, f.day))
          .inDays;
      if (diffDias >= 1 && diffDias <= maxDiasAtras) {
        lista.add(t);
      }
    }
    lista.sort((a, b) => b.fecha!.compareTo(a.fecha!));
    return lista;
  }

  int get tasksTodayCount => tareasDeHoy().length;

  int get tasksDone => tareasDeHoy().where((t) => t.done).length;

  void moverTareaAHoy(ElementoTarea t, {DateTime? ahora}) {
    final ref = ahora ?? DateTime.now();
    t.fecha = DateTime(ref.year, ref.month, ref.day);
    t.avisoDescartado = false;
    _guardarDatosPersonales();
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void completarTareaAnterior(ElementoTarea t) {
    t.done = true;
    t.avisoDescartado = true;
    _guardarDatosPersonales();
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void descartarAvisoTareaNoCompletada(ElementoTarea t) {
    t.avisoDescartado = true;
    _guardarDatosPersonales();
    notifyListeners();
  }

  void descartarTodasNoCompletadasAnteriores({DateTime? ahora}) {
    for (final t in tareasNoCompletadasAnteriores(ahora: ahora)) {
      t.avisoDescartado = true;
    }
    _guardarDatosPersonales();
    notifyListeners();
  }

  void toggleTask(ElementoTarea t) {
    t.done = !t.done;
    _guardarDatosPersonales();
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void addTask(ElementoTarea t) {
    tasks.add(t);
    _guardarDatosPersonales();
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void removeTask(ElementoTarea t) {
    tasks.remove(t);
    _guardarDatosPersonales();
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void notify() {
    notifyListeners();
    actualizarWidgetAndroid();
  }

  void actualizarWidgetAndroid() {
    try {
      AgendaWidgetService.instance.actualizarWidget(this);
    } catch (_) {
      // Sin efecto: el dato se reintenta en la próxima actualización.
    }
  }

  void _avisar() => notifyListeners();

  // ------------------------- AHORRO Y BILLETERA -------------------------
  // Lógica de dominio movida a `app_state_economia.dart`.
  double saldoBilletera = 0.0;

  /// Registro de movimientos de la billetera (más nuevo primero)
  final List<MovimientoBilletera> registro = [];

  final List<Deseo> wishes = [];

  final List<Deposito> deposits = [];

  // Salud (lógica de dominio movida a `app_state_salud.dart`).
  final List<Comida> meals = [];

  static const sweetLimit = 2;

  /// Meta inicial de vasos de agua al día (la persona la cambia en Ajustes;
  /// no es una recomendación médica). [maxWaterGlasses] solo limita la barra.
  static const int minWaterGlasses = 8;
  static const int maxWaterGlasses = 12;

  void _cargarDatosPersonales(StorageService storage) {
    tasks
      ..clear()
      ..addAll(
        _leerLista(
          storage,
          'tasks',
        ).map(_tareaDesdeJson).whereType<ElementoTarea>(),
      );
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final limite = ahora.subtract(const Duration(days: 30));
    final limiteDia = DateTime(limite.year, limite.month, limite.day);
    var huboCambioTareas = false;
    for (final t in tasks) {
      if (t.fecha == null) {
        t.fecha = hoy;
        huboCambioTareas = true;
      }
    }
    final antesTareas = tasks.length;
    tasks.removeWhere(
      (t) => t.fecha != null && t.fecha!.isBefore(limiteDia),
    );
    if (tasks.length != antesTareas) huboCambioTareas = true;
    wishes
      ..clear()
      ..addAll(
        _leerLista(storage, 'wishes').map(_deseoDesdeJson).whereType<Deseo>(),
      );
    deposits
      ..clear()
      ..addAll(
        _leerLista(
          storage,
          'deposits',
        ).map(_depositoDesdeJson).whereType<Deposito>(),
      );
    meals
      ..clear()
      ..addAll(
        _leerLista(storage, 'meals').map(_comidaDesdeJson).whereType<Comida>(),
      );
    // Conserva como máximo el último mes de registro para no crecer sin límite.
    meals.removeWhere((comida) => comida.date.isBefore(limite));
    if (storage.getString('meals') != null ||
        (huboCambioTareas && storage.getString('tasks') != null)) {
      _guardarDatosPersonales();
    }
    saldoBilletera = storage.getDouble('walletBalance') ?? 0;
    registro
      ..clear()
      ..addAll(
        _leerLista(
          storage,
          'walletHistory',
        ).map(MovimientoBilletera.fromJson).whereType<MovimientoBilletera>(),
      );
  }

  List<Map<String, dynamic>> _leerLista(StorageService storage, String key) {
    final raw = storage.getString(key);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    } on FormatException {
      return const [];
    }
  }

  void _guardarDatosPersonales() {
    final storage = _storage;
    if (storage == null) return;
    storage
      ..setString(
        'tasks',
        jsonEncode([
          for (final task in tasks)
            {
              'title': task.title,
              'icon': task.icon.codePoint,
              'color': task.color.toARGB32(),
              'sprite': task.sprite,
              'hour': task.time?.hour,
              'minute': task.time?.minute,
              'fecha': task.fecha?.toIso8601String(),
              'done': task.done,
              'avisoDescartado': task.avisoDescartado,
              'notificationId': task.notificationId,
            },
        ]),
      )
      ..setString(
        'wishes',
        jsonEncode([
          for (final wish in wishes)
            {
              'name': wish.name,
              'goal': wish.goal,
              'icon': wish.icon.codePoint,
              'saved': wish.saved,
            },
        ]),
      )
      ..setString(
        'deposits',
        jsonEncode([
          for (final deposit in deposits)
            {
              'wishName': deposit.wishName,
              'amount': deposit.amount,
              'date': deposit.date.toIso8601String(),
            },
        ]),
      )
      ..setString(
        'meals',
        jsonEncode([
          for (final meal in meals)
            {
              'name': meal.name,
              'slot': meal.slot,
              'sweet': meal.sweet,
              'date': meal.date.toIso8601String(),
            },
        ]),
      )
      ..setString(
        'walletHistory',
        jsonEncode([for (final m in registro) m.toJson()]),
      )
      ..setDouble('walletBalance', saldoBilletera);
  }

  static const List<IconData> _iconosGuardables = [
    Icons.star,
    Icons.bed,
    Icons.wb_sunny,
    Icons.shower,
    Icons.clean_hands,
    Icons.free_breakfast,
    Icons.medication,
    Icons.school,
    Icons.restaurant,
    Icons.cleaning_services,
    Icons.fitness_center,
    Icons.phone,
    Icons.groups,
    Icons.bedtime,
    Icons.headphones_rounded,
    Icons.videogame_asset_rounded,
    Icons.checkroom_rounded,
    Icons.smartphone_rounded,
    Icons.watch_rounded,
    Icons.sports_soccer_rounded,
    Icons.directions_bus_rounded,
    Icons.local_pizza_rounded,
    Icons.flight_rounded,
    Icons.headphones,
    Icons.sports_esports,
    Icons.checkroom,
    Icons.smartphone,
    Icons.savings,
  ];

  static IconData _iconoPorCodigo(int codePoint, {required IconData fallback}) {
    for (final icon in _iconosGuardables) {
      if (icon.codePoint == codePoint) return icon;
    }
    return fallback;
  }

  ElementoTarea? _tareaDesdeJson(Map<String, dynamic> data) {
    final title = data['title'];
    final icon = data['icon'];
    final color = data['color'];
    if (title is! String || icon is! num || color is! num) return null;
    final hour = data['hour'];
    final minute = data['minute'];
    final fechaRaw = data['fecha'];
    final fecha = fechaRaw is String ? DateTime.tryParse(fechaRaw) : null;
    return ElementoTarea(
      title: title,
      icon: _iconoPorCodigo(icon.toInt(), fallback: Icons.star),
      color: Color(color.toInt()),
      sprite: data['sprite'] as String?,
      time: hour is num && minute is num
          ? TimeOfDay(hour: hour.toInt(), minute: minute.toInt())
          : null,
      fecha: fecha,
      done: data['done'] as bool? ?? false,
      avisoDescartado: data['avisoDescartado'] as bool? ?? false,
      notificationId: (data['notificationId'] as num?)?.toInt(),
    );
  }

  Deseo? _deseoDesdeJson(Map<String, dynamic> data) {
    final name = data['name'];
    final goal = data['goal'];
    final icon = data['icon'];
    if (name is! String || goal is! num || icon is! num) return null;
    return Deseo(
      name: name,
      goal: goal.toDouble(),
      icon: _iconoPorCodigo(icon.toInt(), fallback: Icons.headphones_rounded),
      saved: (data['saved'] as num?)?.toDouble() ?? 0,
    );
  }

  Deposito? _depositoDesdeJson(Map<String, dynamic> data) {
    final name = data['wishName'];
    final amount = data['amount'];
    final date = data['date'];
    final parsedDate = date is String ? DateTime.tryParse(date) : null;
    if (name is! String || amount is! num || parsedDate == null) return null;
    return Deposito(name, amount.toDouble(), parsedDate);
  }

  Comida? _comidaDesdeJson(Map<String, dynamic> data) {
    final name = data['name'];
    final slot = data['slot'];
    final sweet = data['sweet'];
    final date = data['date'];
    final parsedDate = date is String ? DateTime.tryParse(date) : null;
    if (name is! String ||
        slot is! num ||
        sweet is! bool ||
        parsedDate == null) {
      return null;
    }
    final slotValido = slot.toInt();
    if (slotValido < 0 || slotValido >= mealSlots.length) return null;
    return Comida(name: name, slot: slotValido, sweet: sweet, date: parsedDate);
  }

  // ------------------------------------------------------------- Mi regla
  // Solo se anota el día en que llega la regla; el resto se calcula
  // (ver features/ciclo/ciclo_menstrual.dart). Se guarda en el teléfono.

  final List<DateTime> periodStarts = [];
  int periodLength = CicloMenstrual.duracionReglaPorDefecto;

  /// Si una fecha nueva queda a menos de estos días de otra ya anotada, se
  /// entiende que la persona está corrigiendo esa regla.
  static const _margenCorreccion = 14;

  CicloMenstrual get cycle =>
      CicloMenstrual(inicios: periodStarts, duracionRegla: periodLength);

  void _cargarCiclo(StorageService storage) {
    periodStarts
      ..clear()
      ..addAll(
        storage
            .getStringList('periodStarts')
            .map(DateTime.tryParse)
            .whereType<DateTime>(),
      );
    periodLength =
        storage.getInt('periodLength') ??
        CicloMenstrual.duracionReglaPorDefecto;
  }

  void _guardarCiclo() {
    _storage
      ?..setStringList('periodStarts', [
        for (final d in periodStarts) fechaAJson(d),
      ])
      ..setInt('periodLength', periodLength);
  }

  /// Regla ya anotada tan cerca de [date] que la nueva la reemplazaría.
  DateTime? periodStartNear(DateTime date) {
    for (final d in periodStarts) {
      if (CicloMenstrual.diasEntre(d, date).abs() < _margenCorreccion) {
        return d;
      }
    }
    return null;
  }

  /// Anota que la regla empezó en [date]. Devuelve `false` si es un día
  /// futuro. Si había otra anotada muy cerca, la reemplaza.
  bool registerPeriodStart(DateTime date) {
    final day = CicloMenstrual.soloFecha(date);
    if (day.isAfter(CicloMenstrual.soloFecha(DateTime.now()))) return false;
    periodStarts
      ..removeWhere(
        (d) => CicloMenstrual.diasEntre(d, day).abs() < _margenCorreccion,
      )
      ..add(DateTime(day.year, day.month, day.day))
      ..sort();
    _guardarCiclo();
    notifyListeners();
    return true;
  }

  void removePeriodStart(DateTime start) {
    final day = CicloMenstrual.soloFecha(start);
    periodStarts.removeWhere((d) => CicloMenstrual.soloFecha(d) == day);
    _guardarCiclo();
    notifyListeners();
  }

  void setPeriodLength(int days) {
    final value = days.clamp(2, 10);
    if (value == periodLength) return;
    periodLength = value;
    _guardarCiclo();
    notifyListeners();
  }
}

final appState = EstadoAplicacion();
