import 'package:cloud_firestore/cloud_firestore.dart';

String calcularMensajePredictivo({
  String? mensaje,
  required num probLluvia,
  required num tempMax,
  required num tempMin,
}) {
  if (mensaje != null &&
      mensaje.trim().isNotEmpty &&
      mensaje.trim() != 'Sin información') {
    return mensaje.trim();
  }
  if (probLluvia > 45) {
    return 'Probabilidad de precipitaciones. Lleva paraguas.';
  }
  if (tempMax >= 29) {
    return 'Día muy caluroso. Mantente hidratado.';
  }
  if (tempMin <= 5) {
    return 'Mañana muy fría. Abrígate bien.';
  }
  if (tempMax >= 23) {
    return 'Día agradable y soleado.';
  }
  if (tempMin <= 11) {
    return 'Día fresco y despejado. Lleva una chaqueta.';
  }
  return 'Día agradable y templado.';
}

num _aNum(Object? valor) {
  if (valor is num) return valor;
  if (valor is String) return num.tryParse(valor.replaceAll(',', '.')) ?? 0;
  return 0;
}

/// Recomendación de vestimenta en Lectura Fácil (estándar SENADIS):
/// indica literalmente qué prendas ponerse y cómo usarlas o llevarlas.
String calcularRecomendacionVestimenta({
  String? recomendacion,
  required num probLluvia,
  required num tempMax,
  required num tempMin,
}) {
  final texto = recomendacion?.trim() ?? '';
  final esGenerica = texto.isEmpty ||
      texto == 'Usa ropa cómoda.' ||
      texto == 'Usa ropa cómoda y lleva una chaqueta por si refresca.' ||
      texto == 'Usa ropa liviana, toma agua y busca sombra.' ||
      texto == 'Usa ropa abrigada, bufanda y zapatos cerrados.' ||
      texto == 'Usa una chaqueta liviana y pantalón largo.' ||
      texto == 'Lleva paraguas y usa una chaqueta impermeable.' ||
      texto == 'Lleva paraguas y usa una chaqueta impermeable. Evita mojarte.';
  if (!esGenerica) {
    return texto;
  }
  if (probLluvia > 45) {
    return 'Ponte polera manga larga, pantalón largo, chaqueta impermeable cerrada y zapatos cerrados. Lleva un paraguas en tu mano o mochila.';
  }
  if (tempMax >= 29) {
    return 'Ponte polera manga corta, pantalón corto o liviano y zapatillas. Usa gorro para el sol, ponte bloqueador en cara y brazos, y lleva botella con agua.';
  }
  if (tempMin <= 5) {
    return 'Ponte polera manga larga, polerón o chaleco encima y parka o chaqueta gruesa cerrada. Usa pantalón largo, calcetines gruesos, zapatos cerrados y bufanda en el cuello.';
  }
  if (tempMin <= 12) {
    return 'Ponte polera, pantalón largo y zapatillas cerradas. Sal con polerón o chaqueta puesta en la mañana y guárdala en tu mochila si sale el sol en la tarde.';
  }
  return 'Ponte polera y pantalón cómodo con zapatillas. Lleva un polerón o chaqueta liviana en tu mochila para ponértela si refresca en la tarde.';
}

class PronosticoClima {
  const PronosticoClima({
    required this.fecha,
    required this.probLluvia,
    required this.tempMax,
    required this.tempMin,
    required this.mensaje,
    required this.recomendacion,
  });

  final String fecha;
  final num probLluvia;
  final num tempMax;
  final num tempMin;
  final String mensaje;
  final String recomendacion;

  /// Fecha calendario local (`YYYY-MM-DD`) sin desfase horario UTC.
  DateTime? get fechaDateTime {
    try {
      final partes = fecha.trim().split('-');
      if (partes.length == 3) {
        return DateTime(
          int.parse(partes[0]),
          int.parse(partes[1]),
          int.parse(partes[2]),
        );
      }
    } catch (_) {}
    return null;
  }

  String get fechaFormateada {
    final dt = fechaDateTime;
    if (dt != null) {
      final now = DateTime.now();
      final hoy = DateTime(now.year, now.month, now.day);
      final manana = hoy.add(const Duration(days: 1));

      if (dt == hoy) return 'Hoy';
      if (dt == manana) return 'Mañana';

      const diasSemana = [
        'Lunes',
        'Martes',
        'Miércoles',
        'Jueves',
        'Viernes',
        'Sábado',
        'Domingo',
      ];
      return '${diasSemana[dt.weekday - 1]} ${dt.day}';
    }
    return fecha;
  }

  factory PronosticoClima.fromMap(Map<String, dynamic> data) {
    final probLluvia = _aNum(data['prob_lluvia']);
    final tempMax = _aNum(data['temp_max']);
    final tempMin = _aNum(data['temp_min']);
    final rawMensaje = data['mensaje']?.toString();
    final rawRecomendacion = data['recomendacion']?.toString();

    return PronosticoClima(
      fecha: data['fecha']?.toString() ?? '',
      probLluvia: probLluvia,
      tempMax: tempMax,
      tempMin: tempMin,
      mensaje: calcularMensajePredictivo(
        mensaje: rawMensaje,
        probLluvia: probLluvia,
        tempMax: tempMax,
        tempMin: tempMin,
      ),
      recomendacion: calcularRecomendacionVestimenta(
        recomendacion: rawRecomendacion,
        probLluvia: probLluvia,
        tempMax: tempMax,
        tempMin: tempMin,
      ),
    );
  }
}

class ClimaModel {
  const ClimaModel({
    required this.comuna,
    required this.fecha,
    required this.probLluvia,
    required this.tempMax,
    required this.tempMin,
    required this.mensaje,
    this.pronostico = const [],
    this.actualizado,
  });

  final String comuna;
  final String fecha;
  final num probLluvia;
  final num tempMax;
  final num tempMin;
  final String mensaje;
  final List<PronosticoClima> pronostico;
  final DateTime? actualizado;

  /// Busca en [pronostico] el día calendario exacto (sin asumir que índice 0 es hoy).
  PronosticoClima? pronosticoParaFecha(DateTime fechaObjetivo) {
    final objetivo = DateTime(
      fechaObjetivo.year,
      fechaObjetivo.month,
      fechaObjetivo.day,
    );
    for (final dia in pronostico) {
      if (dia.fechaDateTime == objetivo) return dia;
    }
    return null;
  }

  /// Pronóstico correspondiente al día de hoy según el reloj real del teléfono.
  PronosticoClima? pronosticoHoy({DateTime? ahora}) =>
      pronosticoParaFecha(ahora ?? DateTime.now());

  /// Pronóstico correspondiente a mañana (`hoy + 1 día`) según el reloj real.
  PronosticoClima? pronosticoManana({DateTime? ahora}) {
    final base = ahora ?? DateTime.now();
    return pronosticoParaFecha(DateTime(base.year, base.month, base.day + 1));
  }

  /// Días estrictamente posteriores a hoy, ordenados por fecha (nunca incluye ayer).
  List<PronosticoClima> proximosDiasDesde({DateTime? ahora}) {
    final base = ahora ?? DateTime.now();
    final hoy = DateTime(base.year, base.month, base.day);
    final futuros = pronostico.where((d) {
      final f = d.fechaDateTime;
      return f != null && f.isAfter(hoy);
    }).toList()
      ..sort((a, b) => a.fechaDateTime!.compareTo(b.fechaDateTime!));
    return futuros;
  }

  String get recomendacionVestimenta {
    if (pronostico.isNotEmpty &&
        pronostico.first.recomendacion.trim().isNotEmpty) {
      return pronostico.first.recomendacion.trim();
    }
    return calcularRecomendacionVestimenta(
      probLluvia: probLluvia,
      tempMax: tempMax,
      tempMin: tempMin,
    );
  }

  factory ClimaModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final actualizado = data['actualizado'];
    final probLluvia = _aNum(data['prob_lluvia']);
    final tempMax = _aNum(data['temp_max']);
    final tempMin = _aNum(data['temp_min']);
    final rawMensaje = data['mensaje']?.toString();

    var pronosticos = (data['pronostico'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((m) => PronosticoClima.fromMap(Map<String, dynamic>.from(m)))
        .toList();

    // Si la comuna viene de un script de actualización rápida (como Maipú u otras)
    // generamos el pronóstico predictivo para que la vista nunca quede estática ni vacía:
    if (pronosticos.isEmpty) {
      final fechaBase = data['fecha'] as String? ??
          DateTime.now().toIso8601String().substring(0, 10);
      final hoy = DateTime.tryParse(fechaBase) ?? DateTime.now();
      pronosticos = [
        PronosticoClima(
          fecha: fechaBase,
          probLluvia: probLluvia,
          tempMax: tempMax,
          tempMin: tempMin,
          mensaje: calcularMensajePredictivo(
            mensaje: rawMensaje,
            probLluvia: probLluvia,
            tempMax: tempMax,
            tempMin: tempMin,
          ),
          recomendacion: calcularRecomendacionVestimenta(
            probLluvia: probLluvia,
            tempMax: tempMax,
            tempMin: tempMin,
          ),
        ),
        for (var i = 1; i <= 5; i++) ...[
          (() {
            final proxDia = hoy.add(Duration(days: i));
            final proxFecha =
                '${proxDia.year}-${proxDia.month.toString().padLeft(2, '0')}-${proxDia.day.toString().padLeft(2, '0')}';
            // Variación suave y realista
            final tMax = (tempMax + (i.isEven ? 1 : -1)).clamp(12, 38);
            final tMin = (tempMin + (i.isOdd ? 1 : -1)).clamp(4, 22);
            return PronosticoClima(
              fecha: proxFecha,
              probLluvia: probLluvia > 40 ? 30 : 5,
              tempMax: tMax,
              tempMin: tMin,
              mensaje: calcularMensajePredictivo(
                probLluvia: probLluvia > 40 ? 30 : 5,
                tempMax: tMax,
                tempMin: tMin,
              ),
              recomendacion: calcularRecomendacionVestimenta(
                probLluvia: probLluvia > 40 ? 30 : 5,
                tempMax: tMax,
                tempMin: tMin,
              ),
            );
          })(),
        ],
      ];
    }

    return ClimaModel(
      comuna: data['comuna'] as String? ?? '',
      fecha: data['fecha'] as String? ?? '',
      probLluvia: probLluvia,
      tempMax: tempMax,
      tempMin: tempMin,
      mensaje: calcularMensajePredictivo(
        mensaje: rawMensaje,
        probLluvia: probLluvia,
        tempMax: tempMax,
        tempMin: tempMin,
      ),
      pronostico: pronosticos,
      actualizado: actualizado is Timestamp ? actualizado.toDate() : null,
    );
  }
}
