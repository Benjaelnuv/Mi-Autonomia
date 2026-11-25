import 'repositorio_calendario.dart';
import 'repositorio_remoto.dart';

/// ================================================================
///  CONEXIÓN A LA BASE DE DATOS DEL CALENDARIO (turnos y eventos)
/// ================================================================
///
/// Mientras [ConfiguracionBaseDatos.desdeEntorno] no tenga URL, la app guarda
/// todo en el teléfono y el calendario funciona igual.
///
/// Para conectar (no se suben claves al repositorio):
///
///   flutter run \
///     --dart-define=CAL_DB_URL=https://TU-PROYECTO.supabase.co/rest/v1 \
///     --dart-define=CAL_DB_KEY=TU_ANON_KEY \
///     --dart-define=CAL_DB_USUARIO=usuario-demo
///
/// El script de las tablas está en `docs/base_de_datos/esquema_calendario.sql`.
class ConfiguracionBaseDatos {
  const ConfiguracionBaseDatos({
    required this.urlBase,
    required this.apiKey,
    required this.usuarioId,
    this.tiempoEspera = const Duration(seconds: 8),
  });

  /// Lee los valores pasados con `--dart-define`.
  factory ConfiguracionBaseDatos.desdeEntorno({String? usuarioPorDefecto}) {
    const url = String.fromEnvironment('CAL_DB_URL');
    const key = String.fromEnvironment('CAL_DB_KEY');
    const usuario = String.fromEnvironment('CAL_DB_USUARIO');
    return ConfiguracionBaseDatos(
      urlBase: url.endsWith('/') ? url.substring(0, url.length - 1) : url,
      apiKey: key,
      usuarioId: usuario.isNotEmpty ? usuario : (usuarioPorDefecto ?? ''),
    );
  }

  /// Ej.: https://abcd.supabase.co/rest/v1  (sin "/" al final).
  final String urlBase;

  /// Clave pública de la API (en Supabase, la "anon key").
  final String apiKey;

  /// Identifica de quién son los turnos y eventos en la tabla.
  final String usuarioId;

  final Duration tiempoEspera;

  bool get configurada => urlBase.isNotEmpty && usuarioId.isNotEmpty;
}

/// Devuelve el repositorio remoto, o `null` si no hay base de datos
/// configurada. Cambiar aquí si se usa otra implementación.
RepositorioCalendario? crearRepositorioRemoto(ConfiguracionBaseDatos config) {
  if (!config.configurada) return null;
  return RepositorioCalendarioRemoto(config);
}
