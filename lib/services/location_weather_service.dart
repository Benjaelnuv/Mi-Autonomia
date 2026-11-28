import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocalWeather {
  const LocalWeather({
    required this.location,
    required this.minimum,
    required this.maximum,
    required this.message,
  });

  final String location;
  final num minimum;
  final num maximum;
  final String message;

  String get summary => 'Clima cerca de ti: $message $minimum° a $maximum°';
}

class LocationWeatherService {
  static LocalWeather? _cache;
  static DateTime? _cacheAt;
  static const Duration _ttlCache = Duration(minutes: 30);

  /// Obtiene el clima local usando primero caché en memoria (30 min) y la
  /// última ubicación conocida del sistema (0 consumo de GPS). Solo consulta
  /// el receptor en baja precisión y con límite de 6 s si no existe dato previo.
  Future<LocalWeather?> loadWeather() async {
    final ahora = DateTime.now();
    if (_cache != null &&
        _cacheAt != null &&
        ahora.difference(_cacheAt!) < _ttlCache) {
      return _cache;
    }

    final position = await _requestPosition();
    if (position == null) return _cache;

    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': position.latitude.toString(),
      'longitude': position.longitude.toString(),
      'current': 'temperature_2m,precipitation',
      'daily':
          'temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '1',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw Exception(
        'El servicio del clima respondió ${response.statusCode}.',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;
    final maximum = (daily['temperature_2m_max'] as List<dynamic>).first as num;
    final minimum = (daily['temperature_2m_min'] as List<dynamic>).first as num;
    final rain =
        (daily['precipitation_probability_max'] as List<dynamic>).first as num;

    final weather = LocalWeather(
      location: _locationName(position),
      minimum: minimum,
      maximum: maximum,
      message: _message(rain, maximum, minimum),
    );
    _cache = weather;
    _cacheAt = ahora;
    return weather;
  }

  Future<Position?> _requestPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      // No abre diálogo invasivo ni enciende el GPS si el permiso no fue
      // concedido previamente (Firestore ya entrega el clima por comuna).
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final ultima = await Geolocator.getLastKnownPosition();
      if (ultima != null) return ultima;

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 6),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  String _locationName(Position position) {
    final lat = position.latitude.toStringAsFixed(2);
    final lon = position.longitude.toStringAsFixed(2);
    return '$lat, $lon';
  }

  String _message(num rain, num maximum, num minimum) {
    if (rain > 45) return 'probabilidad de lluvia.';
    if (maximum >= 29) return 'día caluroso.';
    if (minimum <= 5) return 'día frío.';
    return 'día agradable.';
  }
}
