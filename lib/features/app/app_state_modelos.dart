part of 'app_state.dart';

// ---------------------------------------------------------------- Tareas

enum CategoriaPlantillaTarea {
  manana('Mañana', Icons.wb_sunny_rounded, kYellow),
  comida('Comida', Icons.restaurant_rounded, kRed),
  salud('Salud', Icons.favorite_rounded, kBlue),
  actividades('Actividades', Icons.directions_walk_rounded, kGreen);

  const CategoriaPlantillaTarea(this.titulo, this.icono, this.color);

  final String titulo;
  final IconData icono;
  final Color color;
}

class PlantillaTarea {
  const PlantillaTarea(
    this.title,
    this.icon,
    this.color,
    this.sprite, {
    this.categoria = CategoriaPlantillaTarea.actividades,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String sprite; // assets/sprites/<sprite>.png
  final CategoriaPlantillaTarea categoria;
}

/// Menú visual de tareas por categorías para crear tareas sin escribir ni hablar.
const taskTemplates = [
  PlantillaTarea('Despertar', Icons.wb_sunny, kYellow, 'sol',
      categoria: CategoriaPlantillaTarea.manana),
  PlantillaTarea('Ducharme', Icons.shower, kBlue, 'ducha',
      categoria: CategoriaPlantillaTarea.manana),
  PlantillaTarea('Lavarme los dientes', Icons.clean_hands, kBlue, 'dientes',
      categoria: CategoriaPlantillaTarea.salud),
  PlantillaTarea('Desayunar', Icons.free_breakfast, kRed, 'desayuno',
      categoria: CategoriaPlantillaTarea.comida),
  PlantillaTarea('Colación', Icons.bakery_dining, kYellow, 'colacion',
      categoria: CategoriaPlantillaTarea.comida),
  PlantillaTarea('Tomar mis remedios', Icons.medication, kRed, 'remedios',
      categoria: CategoriaPlantillaTarea.salud),
  PlantillaTarea('Ir al taller', Icons.school, kGreen, 'taller',
      categoria: CategoriaPlantillaTarea.actividades),
  PlantillaTarea('Almorzar', Icons.restaurant, kRed, 'almuerzo',
      categoria: CategoriaPlantillaTarea.comida),
  PlantillaTarea('Once', Icons.coffee, kYellow, 'once',
      categoria: CategoriaPlantillaTarea.comida),
  PlantillaTarea('Ordenar mi pieza', Icons.cleaning_services, kGreen, 'orden',
      categoria: CategoriaPlantillaTarea.manana),
  PlantillaTarea('Hacer ejercicio', Icons.fitness_center, kGreen, 'ejercicio',
      categoria: CategoriaPlantillaTarea.salud),
  PlantillaTarea('Comprar en el negocio', Icons.storefront, kGreen, 'alcancia',
      categoria: CategoriaPlantillaTarea.actividades),
  PlantillaTarea('Llamar a mi familia', Icons.phone, kBlue, 'llamada',
      categoria: CategoriaPlantillaTarea.actividades),
  PlantillaTarea('Salir con amigos', Icons.groups, kYellow, 'amigos',
      categoria: CategoriaPlantillaTarea.actividades),
  PlantillaTarea('Cenar', Icons.dinner_dining, kRed, 'cena',
      categoria: CategoriaPlantillaTarea.comida),
  PlantillaTarea('Ir a dormir', Icons.bedtime, kBlue, 'dormir',
      categoria: CategoriaPlantillaTarea.manana),
];

class ElementoTarea {
  ElementoTarea({
    required this.title,
    required this.icon,
    required this.color,
    this.sprite,
    this.time,
    DateTime? fecha,
    this.done = false,
    this.avisoDescartado = false,
    this.notificationId,
  }) : fecha = fecha == null
           ? null
           : DateTime(fecha.year, fecha.month, fecha.day);

  final String title;
  final IconData icon;
  final Color color;
  final String? sprite;
  final TimeOfDay? time;
  DateTime? fecha;
  bool done;
  bool avisoDescartado;
  int? notificationId;

  /// `true` si la tarea corresponde al calendario [dia]. Si la tarea no tiene
  /// fecha explícita (legado o pruebas), corresponde únicamente a [referenciaHoy].
  bool correspondeADia(DateTime dia, {required DateTime referenciaHoy}) {
    final objetivo =
        fecha ??
        DateTime(referenciaHoy.year, referenciaHoy.month, referenciaHoy.day);
    return objetivo.year == dia.year &&
        objetivo.month == dia.month &&
        objetivo.day == dia.day;
  }

  /// `true` si la tarea tiene fecha estrictamente anterior al día de [ahora].
  bool esDeDiaPasado(DateTime ahora) {
    final f = fecha;
    if (f == null) return false;
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    return DateTime(f.year, f.month, f.day).isBefore(hoy);
  }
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

class HorarioDiaTurno {
  const HorarioDiaTurno({required this.inicio, required this.fin});

  final TimeOfDay inicio;
  final TimeOfDay fin;

  HorarioDiaTurno copiar() => HorarioDiaTurno(inicio: inicio, fin: fin);
}

class TurnoLaboral {
  TurnoLaboral({
    required this.description,
    required this.weekdays,
    this.start,
    this.end,
    this.flexible = true,
    Map<int, HorarioDiaTurno>? horariosPorDia,
  }) : horariosPorDia = horariosPorDia == null
           ? {}
           : {
               for (final e in horariosPorDia.entries) e.key: e.value.copiar(),
             };

  String description;
  Set<int> weekdays;
  TimeOfDay? start;
  TimeOfDay? end;
  bool flexible;

  /// Horarios específicos opcionales por día de la semana (`1` = lunes .. `7` = domingo).
  /// Si un día no está en este mapa, usa [start] y [end].
  Map<int, HorarioDiaTurno> horariosPorDia;

  TimeOfDay? inicioParaDia(int weekday) =>
      horariosPorDia[weekday]?.inicio ?? start;

  TimeOfDay? finParaDia(int weekday) =>
      horariosPorDia[weekday]?.fin ?? end;

  HorarioDiaTurno? horarioParaDia(int weekday) {
    final i = inicioParaDia(weekday);
    final f = finParaDia(weekday);
    if (i == null || f == null) return null;
    return HorarioDiaTurno(inicio: i, fin: f);
  }

  bool get tieneHorariosDistintos {
    if (weekdays.isEmpty) return false;
    final pares = <(int?, int?)>{};
    for (final d in weekdays) {
      final i = inicioParaDia(d);
      final f = finParaDia(d);
      pares.add((
        i == null ? null : i.hour * 60 + i.minute,
        f == null ? null : f.hour * 60 + f.minute,
      ));
    }
    return pares.length > 1;
  }

  bool todosLosHorariosValidos() {
    for (final d in weekdays) {
      final i = inicioParaDia(d);
      final f = finParaDia(d);
      if (i != null && f != null) {
        if ((f.hour * 60 + f.minute) <= (i.hour * 60 + i.minute)) {
          return false;
        }
      }
    }
    if (weekdays.isEmpty && start != null && end != null) {
      return (end!.hour * 60 + end!.minute) >
          (start!.hour * 60 + start!.minute);
    }
    return true;
  }

  TurnoLaboral copiar() => TurnoLaboral(
    description: description,
    weekdays: {...weekdays},
    start: start,
    end: end,
    flexible: flexible,
    horariosPorDia: horariosPorDia,
  );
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

enum CategoriaAlimento { bebestible, comida }

class Alimento {
  const Alimento(
    this.name,
    this.icon,
    this.sweet, {
    this.categoria = CategoriaAlimento.comida,
  });
  final String name;
  final IconData icon;
  final bool sweet;
  final CategoriaAlimento categoria;
}

/// Menú diario de Mi salud pensado para la rutina real (incluyendo Café
/// Bienestar de Corporación Apertura para el Mañana), separado en Bebestibles
/// y Comidas (saludables y chatarra/dulces).
const foodMenu = [
  // --- Bebestibles ---
  Alimento(
    'Vaso de agua',
    Icons.water_drop_rounded,
    false,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Té o infusión',
    Icons.emoji_food_beverage_rounded,
    false,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Café o café con leche',
    Icons.coffee_rounded,
    false,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Leche o yogur',
    Icons.local_cafe_rounded,
    false,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Jugo natural',
    Icons.local_bar_rounded,
    false,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Bebida cola',
    Icons.local_drink_rounded,
    true,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Jugo en caja',
    Icons.local_drink_outlined,
    true,
    categoria: CategoriaAlimento.bebestible,
  ),
  Alimento(
    'Bebida azucarada',
    Icons.sports_bar_rounded,
    true,
    categoria: CategoriaAlimento.bebestible,
  ),

  // --- Comidas saludables ---
  Alimento('Pan con palta', Icons.bakery_dining_rounded, false),
  Alimento('Pan con queso o huevo', Icons.egg_rounded, false),
  Alimento('Sándwich saludable', Icons.breakfast_dining_rounded, false),
  Alimento('Ensalada', Icons.eco_rounded, false),
  Alimento('Fruta', Icons.apple, false),
  Alimento('Yogur con avena', Icons.rice_bowl_rounded, false),
  Alimento('Pollo con arroz', Icons.set_meal_rounded, false),
  Alimento('Plato del día', Icons.restaurant_rounded, false),
  Alimento('Fideos o legumbres', Icons.ramen_dining_rounded, false),

  // --- Comidas chatarra / dulces ---
  Alimento('Completo', Icons.lunch_dining_rounded, true),
  Alimento('Hamburguesa', Icons.fastfood_rounded, true),
  Alimento('Pizza', Icons.local_pizza_rounded, true),
  Alimento('Papas fritas o snack', Icons.fastfood_outlined, true),
  Alimento('Empanada', Icons.bakery_dining_outlined, true),
  Alimento('Queque o kuchen', Icons.cake_rounded, true),
  Alimento('Galletas o chocolates', Icons.cookie_rounded, true),
  Alimento('Helado', Icons.icecream_rounded, true),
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

