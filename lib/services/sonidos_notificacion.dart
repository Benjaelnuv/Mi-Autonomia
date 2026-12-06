import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Categorías de sonido personalizado para las notificaciones de recordatorios.
///
/// Cada variante usa un recurso nativo en `android/app/src/main/res/raw/`
/// y un canal de notificación propio, ya que Android fija el sonido del canal
/// al crearlo por primera vez.
enum TipoSonidoNotificacion {
  tarea(
    clave: 'tarea',
    etiqueta: 'Tarea',
    descripcion: 'Toque suave para pendientes',
    recursoRaw: 'sonido_tarea',
    channelId: 'notif_tarea_v1',
    channelName: 'Tareas y pendientes',
    channelDescription: 'Avisos personalizados para tareas y pendientes.',
    icono: Icons.check_circle_outline_rounded,
  ),
  remedios(
    clave: 'remedios',
    etiqueta: 'Remedios',
    descripcion: 'Campana clara para medicamentos',
    recursoRaw: 'sonido_remedios',
    channelId: 'notif_remedios_v1',
    channelName: 'Remedios y salud',
    channelDescription: 'Avisos claros para medicamentos y controles de salud.',
    icono: Icons.medication_rounded,
  ),
  comidaAgua(
    clave: 'comida_agua',
    etiqueta: 'Comida / Agua',
    descripcion: 'Timbre fresco para comidas o agua',
    recursoRaw: 'sonido_comida_agua',
    channelId: 'notif_comida_agua_v1',
    channelName: 'Comida e hidratación',
    channelDescription: 'Avisos frescos para hidratación y horarios de comida.',
    icono: Icons.water_drop_rounded,
  ),
  trabajoTaller(
    clave: 'trabajo_taller',
    etiqueta: 'Trabajo / Taller',
    descripcion: 'Pulso firme para actividades',
    recursoRaw: 'sonido_trabajo_taller',
    channelId: 'notif_trabajo_v1',
    channelName: 'Trabajo y taller',
    channelDescription: 'Avisos para trabajo, clases o talleres.',
    icono: Icons.work_outline_rounded,
  ),
  descanso(
    clave: 'descanso',
    etiqueta: 'Descanso',
    descripcion: 'Acorde cálido para pausas',
    recursoRaw: 'sonido_descanso',
    channelId: 'notif_descanso_v1',
    channelName: 'Descanso y sueño',
    channelDescription: 'Avisos cálidos para pausas y descanso.',
    icono: Icons.bedtime_outlined,
  );

  const TipoSonidoNotificacion({
    required this.clave,
    required this.etiqueta,
    required this.descripcion,
    required this.recursoRaw,
    required this.channelId,
    required this.channelName,
    required this.channelDescription,
    required this.icono,
  });

  final String clave;
  final String etiqueta;
  final String descripcion;
  final String recursoRaw;
  final String channelId;
  final String channelName;
  final String channelDescription;
  final IconData icono;
}

const MethodChannel _canalSonidos = MethodChannel('itsmylife/sonidos');

/// Convierte una clave persistida o de metadata en [TipoSonidoNotificacion].
TipoSonidoNotificacion? sonidoNotificacionDesdeClave(String? clave) {
  if (clave == null || clave.trim().isEmpty) return null;
  final normalizada = clave.trim().toLowerCase();
  for (final tipo in TipoSonidoNotificacion.values) {
    if (tipo.clave == normalizada) return tipo;
  }
  return null;
}

/// Elige automáticamente el sonido más representativo según el título o rubro.
TipoSonidoNotificacion inferirSonidoNotificacion(
  String titulo, {
  String? categoria,
  bool esRemedio = false,
}) {
  if (esRemedio) return TipoSonidoNotificacion.remedios;

  final texto = _normalizarSinTildes('$titulo ${categoria ?? ''}');
  if (_contieneAlguno(texto, const [
    'remedio',
    'medicamento',
    'pastilla',
    'dosis',
    'jarabe',
    'capsula',
    'vitamina',
    'inhalador',
    'insulina',
    'doctor',
    'medico',
    'salud',
    'farmacia',
  ])) {
    return TipoSonidoNotificacion.remedios;
  }
  if (_contieneAlguno(texto, const [
    'agua',
    'hidratacion',
    'desayuno',
    'almuerzo',
    'comida',
    'cena',
    'once',
    'colacion',
    'merienda',
    'comer',
    'beber',
  ])) {
    return TipoSonidoNotificacion.comidaAgua;
  }
  if (_contieneAlguno(texto, const [
    'trabajo',
    'taller',
    'reunion',
    'clase',
    'estudio',
    'estudiar',
    'curso',
    'oficina',
    'turno',
    'terapia',
  ])) {
    return TipoSonidoNotificacion.trabajoTaller;
  }
  if (_contieneAlguno(texto, const [
    'descanso',
    'descansar',
    'dormir',
    'sueno',
    'siesta',
    'pausa',
    'relajo',
    'respirar',
    'acostarse',
  ])) {
    return TipoSonidoNotificacion.descanso;
  }
  return TipoSonidoNotificacion.tarea;
}

/// Reproduce una vista previa del sonido nativo en Android.
Future<bool> reproducirVistaPreviaSonido(TipoSonidoNotificacion sonido) async {
  try {
    final ok = await _canalSonidos.invokeMethod<bool>(
      'reproducirPreview',
      <String, Object?>{'recurso': sonido.recursoRaw},
    );
    return ok ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

/// Detiene cualquier vista previa activa del selector de sonidos.
Future<void> detenerVistaPreviaSonido() async {
  try {
    await _canalSonidos.invokeMethod<bool>('detenerPreview');
  } catch (_) {}
}

bool _contieneAlguno(String texto, List<String> palabras) {
  for (final palabra in palabras) {
    if (texto.contains(palabra)) return true;
  }
  return false;
}

String _normalizarSinTildes(String valor) => valor
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u')
    .replaceAll('ñ', 'n');
