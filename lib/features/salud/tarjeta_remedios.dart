import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../services/camara_segura_service.dart';
import '../../services/phone_notification_service.dart';
import '../../services/sonidos_notificacion.dart';
import '../../services/storage_service.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';
import '../../shared/widgets/boton_dictado_input.dart';
import '../../shared/widgets/selector_horario_turno.dart';
import 'remedios_model.dart';

/// Sección "Mis remedios" dentro de Mi salud:
/// registra cada medicamento con horario, foto opcional de la caja o pastilla,
/// alarma diaria y confirmación diaria en 1 toque ("Ya lo tomé hoy").
class SeccionRemedios extends StatefulWidget {
  const SeccionRemedios({super.key, this.obtenerAlmacen});

  final Future<StorageService> Function()? obtenerAlmacen;

  @override
  State<SeccionRemedios> createState() => _EstadoSeccionRemedios();
}

class _EstadoSeccionRemedios extends State<SeccionRemedios> {
  AlmacenRemedios _almacen = AlmacenRemedios(null);
  List<Remedio> _remedios = const [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
    _revisarFotoPendiente();
  }

  Future<void> _revisarFotoPendiente() async {
    final lostPath = await CamaraSeguraService.instance.recuperarFotoPerdida();
    if (lostPath == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _agregar(fotoInicialPath: lostPath);
    });
  }

  Future<void> _cargar() async {
    try {
      final storage = await (widget.obtenerAlmacen ?? StorageService.create)();
      if (!mounted) return;
      final almacen = AlmacenRemedios(storage);
      setState(() {
        _almacen = almacen;
        _remedios = almacen.cargar();
        _cargando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _agregar({String? fotoInicialPath}) async {
    final nuevo = await showSheet<Remedio>(
      context,
      _HojaAgregarRemedio(fotoInicialPath: fotoInicialPath),
    );
    if (nuevo == null || !mounted) return;
    final lista = await _almacen.agregar(nuevo);
    if (!mounted) return;
    setState(() => _remedios = lista);
    showNotice('Remedio guardado: ${nuevo.nombre}', color: kGreen);
  }

  Future<void> _alternarToma(Remedio r) async {
    HapticFeedback.mediumImpact();
    final yaTomado = r.tomadoHoy;
    final lista = await _almacen.alternarTomaHoy(r.id);
    if (!mounted) return;
    setState(() => _remedios = lista);
    if (!yaTomado) {
      TtsService.instancia.hablar('Muy bien, anoté que ya tomaste ${r.nombre}.');
      showNotice('¡Listo! Ya tomaste ${r.nombre} hoy.', color: kGreen);
    } else {
      showNotice('Desmarcaste ${r.nombre}.', color: kBlue);
    }
  }

  Future<void> _eliminar(Remedio r) async {
    if (!await confirm(context, '¿Borrar el remedio "${r.nombre}"?')) return;
    if (!mounted) return;
    if (r.notificationId != null &&
        PhoneNotificationService.instance.isSupported) {
      try {
        await PhoneNotificationService.instance.plugin.cancel(
          id: r.notificationId!,
        );
      } catch (_) {
        // Si el sistema no tiene la alarma, igual se borra el registro.
      }
    }
    final lista = await _almacen.eliminar(r.id);
    if (!mounted) return;
    setState(() => _remedios = lista);
  }

  void _verFotoGrande(Remedio r) {
    final ruta = r.fotoPath;
    if (ruta == null || !File(ruta).existsSync()) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NoSplitText(
                r.nombre,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(ruta),
                  fit: BoxFit.contain,
                  height: 260,
                  cacheWidth: 640,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 160,
                    child: Icon(Icons.medication_rounded, size: 64, color: kBlue),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              BotonArmonioso(
                texto: 'Cerrar',
                icono: Icons.close_rounded,
                color: AppTokens.azul,
                variante: VarianteBoton.primario,
                compacto: true,
                alTocar: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tomados = _remedios.where((r) => r.tomadoHoy).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: surfaceColor(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: kBlue.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.medication_rounded,
                        color: kBlue,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const NoSplitText(
                            'Mis remedios',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          NoSplitText(
                            _remedios.isEmpty
                                ? 'Guarda tus remedios con hora y foto.'
                                : '$tomados de ${_remedios.length} tomados hoy.',
                            style: TextStyle(
                              fontSize: 15,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                BotonArmonioso(
                  key: const Key('remedios_agregar_btn'),
                  texto: 'Agregar remedio',
                  icono: Icons.add_rounded,
                  color: kBlue,
                  variante: VarianteBoton.primario,
                  alTocar: _agregar,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_cargando)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_remedios.isEmpty)
          Card(
            color: surfaceColor(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.vaccines_rounded,
                    size: 46,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  const NoSplitText(
                    'Todavía no tienes remedios anotados.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  NoSplitText(
                    'Puedes agregar la hora y una foto de la caja para recordar cuál toca cada día.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (final r in _remedios) ...[
            _TarjetaRemedio(
              remedio: r,
              onAlternarToma: () => _alternarToma(r),
              onEliminar: () => _eliminar(r),
              onVerFoto: () => _verFotoGrande(r),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _TarjetaRemedio extends StatelessWidget {
  const _TarjetaRemedio({
    required this.remedio,
    required this.onAlternarToma,
    required this.onEliminar,
    required this.onVerFoto,
  });

  final Remedio remedio;
  final VoidCallback onAlternarToma;
  final VoidCallback onEliminar;
  final VoidCallback onVerFoto;

  @override
  Widget build(BuildContext context) {
    final tomado = remedio.tomadoHoy;
    final tieneFoto =
        remedio.fotoPath != null && File(remedio.fotoPath!).existsSync();

    return Card(
      color: tomado
          ? kGreen.withValues(alpha: 0.10)
          : surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: tomado ? kGreen : Theme.of(context).colorScheme.outlineVariant,
          width: tomado ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: tieneFoto ? onVerFoto : null,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: tieneFoto
                        ? Image.file(
                            File(remedio.fotoPath!),
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            cacheWidth: 192,
                            errorBuilder: (_, _, _) => Container(
                              width: 64,
                              height: 64,
                              color: (tomado ? kGreen : kBlue).withValues(
                                alpha: 0.15,
                              ),
                              child: Icon(
                                Icons.medication_rounded,
                                size: 34,
                                color: tomado ? kGreen : kBlue,
                              ),
                            ),
                          )
                        : Container(
                            width: 64,
                            height: 64,
                            color: (tomado ? kGreen : kBlue).withValues(
                              alpha: 0.15,
                            ),
                            child: Icon(
                              Icons.medication_rounded,
                              size: 34,
                              color: tomado ? kGreen : kBlue,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        remedio.nombre,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 18),
                          const SizedBox(width: 4),
                          NoSplitText(
                            'Todos los días · ${remedio.horarioTexto}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Escuchar remedio',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    final estado = tomado
                        ? 'Ya lo tomaste hoy.'
                        : 'Todavía falta tomarlo hoy.';
                    TtsService.instancia.hablar(
                      '${remedio.nombre}, a las ${remedio.horarioTexto}. $estado',
                    );
                  },
                  icon: const Icon(Icons.volume_up_rounded),
                ),
                IconButton(
                  tooltip: 'Borrar remedio',
                  onPressed: onEliminar,
                  icon: const Icon(Icons.delete_outline_rounded, color: kRed),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (tomado)
              BotonArmonioso(
                texto: 'Tomado hoy ✓ (tocar para desmarcar)',
                icono: Icons.check_circle_rounded,
                color: kGreen,
                variante: VarianteBoton.tonal,
                compacto: true,
                alTocar: onAlternarToma,
              )
            else
              BotonArmonioso(
                texto: 'Ya lo tomé hoy',
                icono: Icons.check_circle_outline_rounded,
                color: kGreen,
                variante: VarianteBoton.primario,
                alTocar: onAlternarToma,
              ),
          ],
        ),
      ),
    );
  }
}

class _HojaAgregarRemedio extends StatefulWidget {
  const _HojaAgregarRemedio({this.fotoInicialPath});

  final String? fotoInicialPath;

  @override
  State<_HojaAgregarRemedio> createState() => _EstadoHojaAgregarRemedio();
}

class _EstadoHojaAgregarRemedio extends State<_HojaAgregarRemedio> {
  final TextEditingController _nombreCtrl = TextEditingController();
  final FocusNode _nombreFocus = FocusNode();
  TimeOfDay _hora = const TimeOfDay(hour: 9, minute: 0);
  late String? _fotoPath = widget.fotoInicialPath;
  String? _errorNombre;
  String? _avisoFoto;
  bool _capturandoFoto = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (_fotoPath == null) {
      CamaraSeguraService.instance.recuperarFotoPerdida().then((recovered) {
        if (recovered != null && mounted && _fotoPath == null) {
          setState(() => _fotoPath = recovered);
        }
      });
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _nombreFocus.dispose();
    super.dispose();
  }

  Future<void> _elegirHora() async {
    final elegida = await mostrarSelectorHoraDigitalSenadis(
      context,
      titulo: 'Hora del remedio',
      horaInicial: _hora,
      colorAcento: kGreen,
    );
    if (elegida != null && mounted) {
      setState(() => _hora = elegida);
    }
  }

  Future<void> _tomarFoto(ImageSource fuente) async {
    if (_capturandoFoto) return;
    setState(() {
      _capturandoFoto = true;
      _avisoFoto = null;
    });
    final res = await CamaraSeguraService.instance.elegirFoto(fuente);
    if (!mounted) return;
    setState(() {
      _capturandoFoto = false;
      if (res.ok) {
        _fotoPath = res.path;
      } else if (res.mensajeError != null) {
        _avisoFoto = res.mensajeError;
      }
    });
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _errorNombre = 'Escribe el nombre del remedio.');
      _nombreFocus.requestFocus();
      return;
    }
    setState(() {
      _errorNombre = null;
      _guardando = true;
    });
    int? notifId;
    if (PhoneNotificationService.instance.isSupported) {
      notifId = await PhoneNotificationService.instance.scheduleDailyReminder(
        title: 'Hora de tu remedio: $nombre',
        time: _hora,
        sonido: TipoSonidoNotificacion.remedios,
      );
    }
    if (!mounted) return;
    final remedio = Remedio(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombre,
      hora: _hora.hour,
      minuto: _hora.minute,
      fotoPath: _fotoPath,
      notificationId: notifId,
    );
    Navigator.of(context).pop(remedio);
  }

  @override
  Widget build(BuildContext context) {
    final horaTexto =
        '${_hora.hour.toString().padLeft(2, '0')}:${_hora.minute.toString().padLeft(2, '0')}';

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const NoSplitText(
            'Nuevo remedio',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('remedio_nombre_input'),
            controller: _nombreCtrl,
            focusNode: _nombreFocus,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 18),
            onChanged: (_) {
              if (_errorNombre != null) {
                setState(() => _errorNombre = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Nombre del remedio',
              hintText: 'Ej: Vitamina D, Eutirox...',
              errorText: _errorNombre,
              errorStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
              prefixIcon: const Icon(Icons.medication_rounded),
              suffixIcon: BotonDictadoInput(
                controller: _nombreCtrl,
                onDictado: (_) {
                  if (_errorNombre != null) {
                    setState(() => _errorNombre = null);
                  }
                },
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          BotonArmonioso(
            texto: 'Hora diaria: $horaTexto (tocar para cambiar)',
            icono: Icons.access_time_rounded,
            color: AppTokens.azul,
            variante: VarianteBoton.tonal,
            compacto: true,
            alTocar: _elegirHora,
          ),
          const SizedBox(height: 12),
          const NoSplitText(
            'Foto de la caja o pastilla (opcional)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (_fotoPath != null && File(_fotoPath!).existsSync()) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                File(_fotoPath!),
                height: 140,
                fit: BoxFit.cover,
                cacheWidth: 480,
                errorBuilder: (_, _, _) => const SizedBox(
                  height: 80,
                  child: Icon(Icons.broken_image_outlined, size: 42),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_avisoFoto != null) ...[
            NoSplitText(
              _avisoFoto!,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: kRed,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BotonArmonioso(
                texto: _capturandoFoto ? 'Abriendo…' : 'Tomar foto',
                icono: Icons.photo_camera_rounded,
                color: AppTokens.azul,
                variante: VarianteBoton.tonal,
                expandir: false,
                compacto: true,
                alTocar: _capturandoFoto ? null : () => _tomarFoto(ImageSource.camera),
              ),
              BotonArmonioso(
                texto: 'Elegir foto',
                icono: Icons.photo_library_rounded,
                color: AppTokens.azul,
                variante: VarianteBoton.contorno,
                expandir: false,
                compacto: true,
                alTocar: _capturandoFoto ? null : () => _tomarFoto(ImageSource.gallery),
              ),
            ],
          ),
          const SizedBox(height: 16),
          BotonArmonioso(
            key: const Key('remedio_guardar_btn'),
            texto: 'Guardar remedio',
            icono: Icons.check_rounded,
            color: kGreen,
            variante: VarianteBoton.primario,
            alTocar: _guardando ? null : _guardar,
          ),
        ],
      ),
    );
  }
}
