part of 'app_state.dart';

// ---------------------------------------------------------------- Tareas

class PlantillaTarea {
  const PlantillaTarea(this.title, this.icon, this.color, this.sprite);
  final String title;
  final IconData icon;
  final Color color;
  final String sprite; // assets/sprites/<sprite>.png
}

/// Menú de tareas para que elijan sin tener que escribir.
const taskTemplates = [
  PlantillaTarea('Despertar', Icons.wb_sunny, kYellow, 'sol'),
  PlantillaTarea('Ducharme', Icons.shower, kBlue, 'ducha'),
  PlantillaTarea('Lavarme los dientes', Icons.clean_hands, kBlue, 'dientes'),
  PlantillaTarea('Desayunar', Icons.free_breakfast, kRed, 'desayuno'),
  PlantillaTarea('Tomar mis remedios', Icons.medication, kRed, 'remedios'),
  PlantillaTarea('Ir al taller', Icons.school, kGreen, 'taller'),
  PlantillaTarea('Almorzar', Icons.restaurant, kRed, 'almuerzo'),
  PlantillaTarea('Ordenar mi pieza', Icons.cleaning_services, kGreen, 'orden'),
  PlantillaTarea('Hacer ejercicio', Icons.fitness_center, kGreen, 'ejercicio'),
  PlantillaTarea('Llamar a mi familia', Icons.phone, kBlue, 'llamada'),
  PlantillaTarea('Salir con amigos', Icons.groups, kYellow, 'amigos'),
  PlantillaTarea('Ir a dormir', Icons.bedtime, kBlue, 'dormir'),
];

class ElementoTarea {
  ElementoTarea({
    required this.title,
    required this.icon,
    required this.color,
    this.sprite,
    this.time,
    this.done = false,
    this.notificationId,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String? sprite;
  final TimeOfDay? time;
  bool done;
  int? notificationId;
}

// ---------------------------------------------------------------- Ahorro

class Deseo {
  Deseo({
    required this.name,
    required this.goal,
    required this.icon,
    this.saved = 0,
  });

  final String name;
  double goal;
  final IconData icon;
  double saved;

  double get progress => goal <= 0 ? 0 : (saved / goal).clamp(0.0, 1.0);
}

class Deposito {
  Deposito(this.wishName, this.amount, this.date);
  final String wishName;
  final double amount;
  final DateTime date;
}

enum TipoMovimiento { ingreso, retiro, aDeseo, deDeseo }

class MovimientoBilletera {
  MovimientoBilletera(
    this.tipo,
    this.amount,
    this.detalle,
    this.date, {
    this.esGastoEsencial = true,
  });

  final TipoMovimiento tipo;
  final double amount;
  final String detalle;
  final DateTime date;
  final bool esGastoEsencial;

  Map<String, dynamic> toJson() => {
    'tipo': tipo.name,
    'amount': amount,
    'detalle': detalle,
    'date': date.toIso8601String(),
    'esGastoEsencial': esGastoEsencial,
  };

  factory MovimientoBilletera.fromJson(Map<String, dynamic> json) =>
      MovimientoBilletera(
        TipoMovimiento.values.firstWhere(
          (e) => e.name == json['tipo'],
          orElse: () => TipoMovimiento.ingreso,
        ),
        (json['amount'] as num?)?.toDouble() ?? 0.0,
        json['detalle'] as String? ?? '',
        DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        esGastoEsencial: json['esGastoEsencial'] as bool? ?? true,
      );
}

class PasoRutina {
  PasoRutina({
    required this.title,
    this.time,
    this.color = kBlue,
    this.done = false,
  });

  String title;
  TimeOfDay? time;
  Color color;
  bool done;

  Map<String, dynamic> toJson() => {
    'title': title,
    'hour': time?.hour,
    'minute': time?.minute,
    'color': color.toARGB32(),
    'done': done,
  };

  factory PasoRutina.fromJson(Map<String, dynamic> json) {
    final h = json['hour'] as int?;
    final m = json['minute'] as int?;
    return PasoRutina(
      title: json['title'] as String? ?? '',
      time: h != null && m != null ? TimeOfDay(hour: h, minute: m) : null,
      color: json['color'] != null ? Color(json['color'] as int) : kBlue,
      done: json['done'] as bool? ?? false,
    );
  }
}

enum TipoRutina { diaria, semanal, diaEspecial }

int _contadorIdsRutina = 0;

/// Id estable de una rutina (sirve para su alarma, aunque cambie el nombre).
String nuevoIdRutina() =>
    'r${DateTime.now().microsecondsSinceEpoch}_${_contadorIdsRutina++}';

class Rutina {
  Rutina({
    String? id,
    required this.title,
    required this.type,
    this.color = const Color(0xFF64748B),
    List<String>? tasks,
    List<PasoRutina>? pasos,
    this.time,
    this.weekdays = const {},
    this.specialDate,
    this.diaPasos,
  }) : id = id ?? nuevoIdRutina(),
       pasos =
           pasos ??
           (tasks != null
               ? tasks.map((t) => PasoRutina(title: t, color: kBlue)).toList()
               : []);

  String id;
  String title;
  TipoRutina type;
  Color color;
  List<PasoRutina> pasos;
  List<String> get tasks => pasos.map((p) => p.title).toList();
  TimeOfDay? time;
  Set<int> weekdays;
  DateTime? specialDate;

  /// Día (`dayKey`) al que corresponde el avance de los pasos. Al empezar
  /// la rutina otro día, los pasos parten de cero.
  String? diaPasos;

  bool get exitosa => pasos.isNotEmpty && pasos.every((p) => p.done);
  int get pasosCompletados => pasos.where((p) => p.done).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'type': type.name,
    'color': color.toARGB32(),
    'pasos': [for (final p in pasos) p.toJson()],
    'hour': time?.hour,
    'minute': time?.minute,
    'weekdays': weekdays.toList(),
    'specialDate': specialDate?.toIso8601String(),
    'diaPasos': diaPasos,
  };

  static Rutina? fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    if (title is! String || title.trim().isEmpty) return null;
    final h = json['hour'];
    final m = json['minute'];
    final pasosJson = json['pasos'];
    return Rutina(
      id: json['id'] as String?,
      title: title,
      type: TipoRutina.values.asNameMap()[json['type']] ?? TipoRutina.diaria,
      color: json['color'] is num
          ? Color((json['color'] as num).toInt())
          : const Color(0xFF64748B),
      pasos: [
        if (pasosJson is List)
          for (final p in pasosJson)
            if (p is Map) PasoRutina.fromJson(Map<String, dynamic>.from(p)),
      ],
      time: h is num && m is num
          ? TimeOfDay(hour: h.toInt(), minute: m.toInt())
          : null,
      weekdays: {
        for (final d in (json['weekdays'] as List<dynamic>? ?? const []))
          if (d is num) d.toInt(),
      },
      specialDate: DateTime.tryParse(json['specialDate'] as String? ?? ''),
      diaPasos: json['diaPasos'] as String?,
    );
  }
}

class TurnoLaboral {
  TurnoLaboral({
    required this.description,
    required this.weekdays,
    this.start,
    this.end,
    this.flexible = true,
  });

  String description;
  Set<int> weekdays;
  TimeOfDay? start;
  TimeOfDay? end;
  bool flexible;
}

// ----------------------------------------------------------------- Salud

const mealSlots = [
  ('Desayuno', Icons.free_breakfast),
  ('Almuerzo', Icons.restaurant),
  ('Once', Icons.bakery_dining),
  ('Cena', Icons.dinner_dining),
  ('Colación', Icons.apple),
];

/// Comida que corresponde a la hora (Desayuno, Almuerzo, Once o Cena).
int slotComidaPorHora(DateTime momento) {
  final h = momento.hour;
  if (h < 11) return 0;
  if (h < 16) return 1;
  if (h < 19) return 2;
  return 3;
}

class Alimento {
  const Alimento(this.name, this.icon, this.sweet);
  final String name;
  final IconData icon;
  final bool sweet;
}

const foodMenu = [
  Alimento('Vaso de agua', Icons.water_drop, false),
  Alimento('Fruta', Icons.apple, false),
  Alimento('Ensalada', Icons.eco, false),
  Alimento('Pan', Icons.bakery_dining, false),
  Alimento('Pollo o carne', Icons.set_meal, false),
  Alimento('Huevo', Icons.egg, false),
  Alimento('Bebida azucarada', Icons.local_drink, true),
  Alimento('Jugo en caja', Icons.emoji_food_beverage, true),
  Alimento('Papas fritas o snack', Icons.fastfood, true),
  Alimento('Completo o chatarra', Icons.lunch_dining, true),
  Alimento('Galletas o chocolates', Icons.cookie, true),
  Alimento('Helado', Icons.icecream, true),
  Alimento('Torta o pastel', Icons.cake, true),
];

class Comida {
  Comida({
    required this.name,
    required this.slot,
    required this.sweet,
    DateTime? date,
  }) : date = date ?? DateTime.now();
  final String name;
  final int slot;
  final bool sweet;
  final DateTime date;

  bool get isToday => dayKey(date) == dayKey(DateTime.now());
}

