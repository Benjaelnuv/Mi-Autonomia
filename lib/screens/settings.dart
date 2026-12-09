import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'actualizacion_screen.dart';
import '../features/settings/settings_controller.dart';
import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../services/actualizacion_service.dart';
import '../services/contactos_service.dart';
import '../services/voz/tts_service.dart';
import '../services/voz/voces_pregrabadas.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/easter_egg_pixel_art.dart';

class PantallaConfiguracion extends StatefulWidget {
  const PantallaConfiguracion({super.key});

  @override
  State<PantallaConfiguracion> createState() => _EstadoPantallaConfiguracion();
}

class _EstadoPantallaConfiguracion extends State<PantallaConfiguracion>
    with MixinLimpieza<PantallaConfiguracion> {
  final _controller = ControladorConfiguracion(appState);
  late final _current = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late final _newPin = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late final _confirm = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  String? _error;

  void _changePin() {
    setState(() => _error = null);
    final result = _controller.changePin(
      current: _current.text,
      next: _newPin.text,
      confirmation: _confirm.text,
    );
    switch (result) {
      case ResultadoCambioPin.noCoincide:
        setState(() => _error = 'Los nuevos PIN no coinciden.');
        return;
      case ResultadoCambioPin.formatoInvalido:
        setState(() => _error = 'El nuevo PIN debe tener 4 números.');
        return;
      case ResultadoCambioPin.actualIncorrecto:
        setState(() => _error = 'El PIN actual no es correcto.');
        return;
      case ResultadoCambioPin.exitoso:
        break;
    } 
    _current.clear();
    _newPin.clear();
    _confirm.clear();
    showNotice('Tu PIN se cambió correctamente.');
  }

  void _createPin() {
    setState(() => _error = null);
    final result = _controller.createPin(
      next: _newPin.text,
      confirmation: _confirm.text,
    );
    switch (result) {
      case ResultadoCambioPin.noCoincide:
        setState(() => _error = 'Los números no coinciden.');
        return;
      case ResultadoCambioPin.formatoInvalido:
        setState(() => _error = 'El PIN debe tener exactamente 4 números.');
        return;
      case ResultadoCambioPin.actualIncorrecto:
        setState(() => _error = 'No se pudo crear el PIN.');
        return;
      case ResultadoCambioPin.exitoso:
        break;
    }
    _newPin.clear();
    _confirm.clear();
    showNotice('¡Listo! Tu app ahora está protegida con PIN 🔐');
  }

  Widget _pinField(String label, TextEditingController controller) => TextField(
    controller: controller,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 4,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    style: const TextStyle(fontSize: 22, letterSpacing: 8),
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline),
      counterText: '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
      ),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: SwitchListTile(
                secondary: Icon(
                  appState.darkMode ? Icons.dark_mode : Icons.light_mode,
                  color: kBlue,
                ),
                title: const NoSplitText(
                  'Modo oscuro',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                subtitle: NoSplitText(
                  appState.darkMode
                      ? 'Tema oscuro activado'
                      : 'Tema claro activado',
                ),
                value: appState.darkMode,
                onChanged: (enabled) {
                  appState.setDarkMode(enabled);
                  setState(() {});
                },
              ),
            ),
            const SizedBox(height: 20),
            const _TituloAccesibilidad(),
            const SizedBox(height: 8),
            _TamanoLetra(escalaActual: appState.escalaTexto),
            const SizedBox(height: 10),
            _AccesibilidadOpcion(
              icon: Icons.contrast,
              title: 'Colores con más contraste',
              subtitle: 'Hace más fácil distinguir botones y textos.',
              value: appState.accessibilityHighContrast,
              onChanged: appState.setAccessibilityHighContrast,
            ),
            _AccesibilidadOpcion(
              icon: Icons.motion_photos_off,
              title: 'Menos movimiento',
              subtitle: 'Reduce las animaciones de la aplicación.',
              value: appState.accessibilityReduceMotion,
              onChanged: appState.setAccessibilityReduceMotion,
            ),
            _AccesibilidadOpcion(
              icon: Icons.record_voice_over,
              title: 'Leer respuestas automáticamente',
              subtitle: 'El asistente leerá sus respuestas en voz alta.',
              value: appState.accessibilityAutoRead,
              onChanged: appState.setAccessibilityAutoRead,
            ),
            Card(
              child: SwitchListTile(
                key: const Key('ajustes_asistente_internet'),
                secondary: const Icon(Icons.privacy_tip_rounded, size: 32),
                title: const NoSplitText(
                  'Asistente con internet',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                subtitle: const NoSplitText(
                  'Si lo apagas, el asistente responde solo con lo que está '
                  'en tu teléfono.',
                  style: TextStyle(fontSize: 16),
                ),
                value: appState.asistenteConsentimiento &&
                    !appState.asistenteModoManual,
                onChanged: (usar) {
                  HapticFeedback.selectionClick();
                  appState.setAsistenteConsentimiento(usar);
                  appState.setAsistenteModoManual(!usar);
                },
              ),
            ),
            const SizedBox(height: 10),
            _AjustesVoz(velocidadVoz: appState.velocidadVoz),
            const SizedBox(height: 10),
            _MetaAgua(metaVasos: appState.metaVasos),
            const SizedBox(height: 10),
            _TarjetaContactoEmergencia(
              nombre: appState.emergencyContactName,
              telefono: appState.emergencyPhone,
            ),
            const SizedBox(height: 20),
            if (!appState.pinEnabled) ...[
              const Icon(Icons.lock_open_rounded, size: 70, color: kBlue),
              const NoSplitText(
                'Crear clave PIN',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const NoSplitText(
                'Crea una clave de 4 números. Solo tú la sabes. No uses 1234 ni tu fecha de nacimiento.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17),
              ),
              const SizedBox(height: 20),
              _pinField('Nuevo PIN (4 números)', _newPin),
              const SizedBox(height: 14),
              _pinField('Repite el nuevo PIN', _confirm),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: NoSplitText(
                    _error!,
                    style: const TextStyle(fontSize: 17, color: kRed),
                  ),
                ),
              const SizedBox(height: 18),
              BotonGrande(
                label: 'Crear y proteger con PIN',
                icon: Icons.lock,
                onPressed: _createPin,
              ),
            ] else ...[
              Card(
                child: SwitchListTile(
                  secondary: const Icon(Icons.security, color: kBlue),
                  title: const NoSplitText(
                    'Protección por PIN',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  subtitle: const NoSplitText(
                    'Bloquea la app y áreas privadas',
                  ),
                  value: appState.pinEnabled,
                  onChanged: (enabled) {
                    appState.setPinHabilitado(enabled);
                    setState(() {});
                  },
                ),
              ),
              const SizedBox(height: 16),
              const Icon(Icons.lock_reset, size: 70, color: kBlue),
              const NoSplitText(
                'Cambiar clave PIN',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const NoSplitText(
                'Usa un PIN de 4 números para proteger tu cuenta.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17),
              ),
              const SizedBox(height: 20),
              _pinField('PIN actual', _current),
              const SizedBox(height: 14),
              _pinField('Nuevo PIN', _newPin),
              const SizedBox(height: 14),
              _pinField('Repite el nuevo PIN', _confirm),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: NoSplitText(
                    _error!,
                    style: const TextStyle(fontSize: 17, color: kRed),
                  ),
                ),
              const SizedBox(height: 18),
              BotonGrande(
                label: 'Guardar nuevo PIN',
                icon: Icons.save,
                onPressed: _changePin,
              ),
            ],
            const SizedBox(height: 20),
            const NotaPrivacidad(),
            const SizedBox(height: 16),
            const _TarjetaActualizacion(),
          ],
        ),
      ),
    );
  }
}

class _TituloAccesibilidad extends StatelessWidget {
  const _TituloAccesibilidad();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        const ExcludeSemantics(
          child: Icon(Icons.accessibility_new, size: 34, color: kBlue),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: NoSplitText(
            'Accesibilidad',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
}

class _AccesibilidadOpcion extends StatelessWidget {
  const _AccesibilidadOpcion({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final animationDuration = appState.accessibilityReduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return AnimatedContainer(
      duration: animationDuration,
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: value ? kBlue.withValues(alpha: 0.12) : surfaceColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: value ? kBlue : Theme.of(context).colorScheme.outlineVariant,
          width: value ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: SwitchListTile(
          secondary: AnimatedSwitcher(
            duration: appState.accessibilityReduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: Icon(
              icon,
              key: ValueKey(value),
              size: 32,
              color: value ? kBlue : contentColor(context),
            ),
          ),
          title: NoSplitText(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          subtitle: NoSplitText(subtitle, style: const TextStyle(fontSize: 16)),
          value: value,
          onChanged: (val) {
            HapticFeedback.selectionClick();
            onChanged(val);
          },
        ),
      ),
    );
  }
}

/// Tamaño de letra en 3 niveles, con vista previa.
class _TamanoLetra extends StatelessWidget {
  const _TamanoLetra({required this.escalaActual});

  final double escalaActual;

  static String nombre(double escala) => escala <= 1.0
      ? 'Normal'
      : escala <= 1.35
      ? 'Grande'
      : 'Muy grande';

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.format_size_rounded, size: 32),
                SizedBox(width: 12),
                Expanded(
                  child: NoSplitText(
                    'Tamaño de letra',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final escala in EstadoAplicacion.nivelesEscalaTexto)
                  ChoiceChip(
                    key: Key('escala_${nombre(escala)}'),
                    label: Text(nombre(escala)),
                    selected: escalaActual == escala,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      appState.setEscalaTexto(escala);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const NoSplitText(
              'Así se ve la letra.',
              style: TextStyle(fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Velocidad de la voz en porcentaje (50% a 150%), selector de voz natural
/// local (sin sobrecalentar el teléfono) y botón para probarla.
class _AjustesVoz extends StatefulWidget {
  const _AjustesVoz({required this.velocidadVoz});

  final double velocidadVoz;

  @override
  State<_AjustesVoz> createState() => _EstadoAjustesVoz();
}

class _EstadoAjustesVoz extends State<_AjustesVoz> {
  List<VozEspanol> _voces = const [];

  @override
  void initState() {
    super.initState();
    _cargarVoces();
  }

  Future<void> _cargarVoces() async {
    final voces = await TtsService.instancia.vocesNaturalesEnEspanol(maximo: 4);
    if (!mounted || voces.isEmpty) return;
    setState(() => _voces = voces);
  }

  @override
  Widget build(BuildContext context) {
    final porcentaje = (widget.velocidadVoz * 200).round().clamp(50, 150);
    final preferida = appState.vozPreferida;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.record_voice_over_rounded, size: 32),
                SizedBox(width: 12),
                Expanded(
                  child: NoSplitText(
                    'Velocidad y voz natural',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            Slider(
              key: const Key('ajustes_velocidad_voz'),
              value: porcentaje.toDouble(),
              min: 50,
              max: 150,
              divisions: 100,
              label: '$porcentaje%',
              onChanged: (nuevoPorcentaje) {
                appState.setVelocidadVoz(nuevoPorcentaje / 200.0);
              },
            ),
            NoSplitText(
              'Velocidad actual: $porcentaje%',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            // WCAG 2.2 (2.5.7): alternativa de toque simple al slider.
            ResponsiveButtonPair(
              principal: DebouncedButton(
                key: const Key('voz_mas'),
                texto: 'Más rápida (+5%)',
                icono: Icons.add_rounded,
                alTocar: porcentaje >= 150
                    ? null
                    : () => appState.setVelocidadVoz(
                        ((porcentaje + 5).clamp(50, 150)) / 200.0,
                      ),
              ),
              secundario: DebouncedButton(
                key: const Key('voz_menos'),
                texto: 'Más lenta (-5%)',
                icono: Icons.remove_rounded,
                contorno: true,
                alTocar: porcentaje <= 50
                    ? null
                    : () => appState.setVelocidadVoz(
                        ((porcentaje - 5).clamp(50, 150)) / 200.0,
                      ),
              ),
            ),
            const SizedBox(height: 12),
            const NoSplitText(
              'Voces pregrabadas (Chile · sin internet):',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in kVocesPregrabadas)
                  ChoiceChip(
                    key: Key('voz_pregrabada_${v.carpeta}'),
                    label: Text(v.nombreCorto),
                    selected: preferida == v.id,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      appState.setVozPreferida(v.id);
                    },
                  ),
              ],
            ),
            if (esVozPregrabada(preferida)) ...[
              const SizedBox(height: 6),
              NoSplitText(
                'Usa voz pregrabada en pictogramas, SOS y tareas rápidas. Para frases nuevas usa Google TTS.',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ],
            const SizedBox(height: 12),
            const NoSplitText(
              'Voces de Google (del teléfono):',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('voz_google_auto'),
                  label: const Text('Google (Auto)'),
                  selected: preferida == null,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    appState.setVozPreferida(null);
                  },
                ),
                for (final v in _voces)
                  ChoiceChip(
                    label: Text(v.etiqueta),
                    selected: preferida == v.nombre,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      appState.setVozPreferida(v.nombre);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            BotonArmonioso(
              texto: 'Probar la voz',
              icono: Icons.volume_up_rounded,
              color: AppTokens.azul,
              variante: VarianteBoton.tonal,
              compacto: true,
              alTocar: () => TtsService.instancia.hablar(
                esVozPregrabada(preferida)
                    ? kFrasePruebaVozPregrabada
                    : 'Hola, así suena mi voz al $porcentaje por ciento. Puedo leerte tus tareas, el clima y tus rutas.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Meta diaria de vasos de agua: la elige la persona (no es indicación médica).
class _MetaAgua extends StatelessWidget {
  const _MetaAgua({required this.metaVasos});

  final int metaVasos;

  @override
  Widget build(BuildContext context) {
    final meta = metaVasos;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.water_drop_rounded, size: 30),
                SizedBox(width: 10),
                Expanded(
                  child: NoSplitText(
                    'Mi meta de agua',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            NoSplitText(
              meta == 0 ? 'Sin meta: solo cuento los vasos.' : '$meta vasos al día',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            ResponsiveButtonPair(
              principal: DebouncedButton(
                key: const Key('meta_agua_mas'),
                texto: 'Un vaso más',
                icono: Icons.add_rounded,
                alTocar: meta >= EstadoAplicacion.maxWaterGlasses
                    ? null
                    : () => appState.setMetaVasos(meta + 1),
              ),
              secundario: DebouncedButton(
                key: const Key('meta_agua_menos'),
                texto: 'Un vaso menos',
                icono: Icons.remove_rounded,
                contorno: true,
                alTocar: meta <= 0 ? null : () => appState.setMetaVasos(meta - 1),
              ),
            ),
            const SizedBox(height: 8),
            const NoSplitText(
              'Pregunta a tu equipo de salud cuánta agua es buena para ti.',
              style: TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

/// Contacto de emergencia configurable desde Ajustes, con acceso directo a la
/// lista de contactos guardados del teléfono o ingreso manual.
class _TarjetaContactoEmergencia extends StatelessWidget {
  const _TarjetaContactoEmergencia({
    required this.nombre,
    required this.telefono,
  });

  final String? nombre;
  final String? telefono;

  Future<void> _elegirDeContactos(BuildContext context) async {
    HapticFeedback.selectionClick();
    final elegido = await ContactosService.instance.elegirContactoTelefono();
    if (!context.mounted) return;
    if (elegido == null) {
      showNotice(
        'No se seleccionó ningún contacto. También puedes escribir el número manualmente.',
        color: kBlue,
      );
      return;
    }
    appState.setEmergencyContact(
      name: elegido.nombre.isEmpty ? 'Contacto de emergencia' : elegido.nombre,
      phone: elegido.telefono,
    );
    showNotice(
      'Contacto guardado: ${elegido.nombre.isNotEmpty ? elegido.nombre : elegido.telefono}',
      color: kGreen,
      icon: Icons.contact_phone_rounded,
    );
  }

  Future<void> _editarManual(BuildContext context) async {
    await showSheet<void>(
      context,
      _HojaEditarContactoEmergencia(
        nombreInicial: nombre ?? '',
        telefonoInicial: telefono ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tieneTelefono = telefono != null && telefono!.trim().isNotEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.contact_emergency_rounded, size: 30, color: kRed),
                SizedBox(width: 10),
                Expanded(
                  child: NoSplitText(
                    'Contacto de emergencia',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            NoSplitText(
              tieneTelefono
                  ? '${nombre != null && nombre!.isNotEmpty ? "$nombre · " : ""}$telefono'
                  : 'Todavía no tienes un contacto guardado.',
              style: TextStyle(
                fontSize: 17,
                fontWeight: tieneTelefono ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 10),
            ResponsiveButtonPair(
              principal: DebouncedButton(
                key: const Key('ajustes_elegir_contacto'),
                texto: 'Elegir de mis contactos',
                icono: Icons.contacts_rounded,
                color: kBlue,
                alTocar: () => _elegirDeContactos(context),
              ),
              secundario: DebouncedButton(
                key: const Key('ajustes_escribir_contacto'),
                texto: 'Escribir número',
                icono: Icons.edit_rounded,
                contorno: true,
                alTocar: () => _editarManual(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HojaEditarContactoEmergencia extends StatefulWidget {
  const _HojaEditarContactoEmergencia({
    required this.nombreInicial,
    required this.telefonoInicial,
  });

  final String nombreInicial;
  final String telefonoInicial;

  @override
  State<_HojaEditarContactoEmergencia> createState() =>
      _EstadoHojaEditarContactoEmergencia();
}

class _EstadoHojaEditarContactoEmergencia
    extends State<_HojaEditarContactoEmergencia> {
  late final TextEditingController _nombreCtrl = TextEditingController(
    text: widget.nombreInicial,
  );
  late final TextEditingController _telCtrl = TextEditingController(
    text: widget.telefonoInicial,
  );

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _telCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final tel = _telCtrl.text.replaceAll(RegExp(r'[^0-9+]'), '').trim();
    if (tel.length < 3) {
      showNotice('Escribe un número de teléfono válido.', color: kRed);
      return;
    }
    appState.setEmergencyContact(
      name: _nombreCtrl.text.trim(),
      phone: tel,
    );
    Navigator.of(context).pop();
    showNotice('Contacto de emergencia guardado.', color: kGreen);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Contacto de emergencia'),
        TextField(
          controller: _nombreCtrl,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            labelText: 'Nombre (ej: Mamá, Papá, Hermana)',
            prefixIcon: const Icon(Icons.person_rounded),
            suffixIcon: BotonDictadoInput(controller: _nombreCtrl),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _telCtrl,
          keyboardType: TextInputType.phone,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            labelText: 'Teléfono',
            hintText: '+56912345678',
            prefixIcon: const Icon(Icons.phone_rounded),
            suffixIcon: BotonDictadoInput(
              controller: _telCtrl,
              soloNumeros: true,
            ),
          ),
        ),
        const SizedBox(height: 16),
        BotonGrande(
          label: 'Guardar contacto',
          icon: Icons.check_circle_rounded,
          color: kGreen,
          onPressed: _guardar,
        ),
      ],
    );
  }
}

/// Tarjeta de versión y búsqueda manual de actualizaciones desde GitHub Releases.
class _TarjetaActualizacion extends StatefulWidget {
  const _TarjetaActualizacion();

  @override
  State<_TarjetaActualizacion> createState() => _EstadoTarjetaActualizacion();
}

class _EstadoTarjetaActualizacion extends State<_TarjetaActualizacion> {
  bool _revisando = false;
  int _toquesVersion = 0;
  DateTime? _ultimoToqueVersion;

  void _alTocarVersion() {
    final ahora = DateTime.now();
    if (_ultimoToqueVersion != null &&
        ahora.difference(_ultimoToqueVersion!) > const Duration(seconds: 3)) {
      _toquesVersion = 0;
    }
    _ultimoToqueVersion = ahora;
    _toquesVersion++;
    HapticFeedback.selectionClick();
    if (_toquesVersion >= 5) {
      _toquesVersion = 0;
      mostrarEasterEggPixelArt(context);
    } else if (_toquesVersion >= 3) {
      final faltan = 5 - _toquesVersion;
      showNotice(
        faltan == 1 ? '¡1 toque más para la sorpresa!' : 'Te faltan $faltan toques...',
        color: kBlue,
      );
    }
  }

  Future<void> _buscar() async {
    if (_revisando) return;
    HapticFeedback.selectionClick();
    setState(() => _revisando = true);
    try {
      final info = await ActualizacionService.instancia.revisarManual();
      if (!mounted) return;
      if (info == null) {
        final v = ActualizacionService.instancia.versionEfectiva.value;
        showNotice(
          'Tu aplicación ya está al día (v$v).',
          color: kGreen,
          icon: Icons.verified_rounded,
        );
      } else {
        await mostrarActualizacionGuiada(context, info);
      }
    } catch (_) {
      if (!mounted) return;
      showNotice(
        'No pude revisar ahora. Intenta cuando tengas internet.',
        color: kRed,
        icon: Icons.wifi_off_rounded,
      );
    } finally {
      if (mounted) setState(() => _revisando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<InfoActualizacion?>(
      valueListenable: ActualizacionService.instancia.disponible,
      builder: (context, info, _) {
        return Card(
          key: const Key('ajustes_tarjeta_actualizacion'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    key: const Key('ajustes_version_easter_egg'),
                    onTap: _alTocarVersion,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: ValueListenableBuilder<String>(
                        valueListenable:
                            ActualizacionService.instancia.versionEfectiva,
                        builder: (_, v, _) => NoSplitText(
                          ActualizacionService.formatearEtiquetaVersion(v),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (info != null) ...[
                  NoSplitText(
                    'Nueva versión lista: v${info.version}. Tus datos se mantienen guardados.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: kBlue,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DebouncedButton(
                    key: const Key('ajustes_descargar_actualizacion'),
                    texto: 'Actualizar ahora',
                    icono: Icons.download_rounded,
                    color: kBlue,
                    alTocar: () => mostrarActualizacionGuiada(
                      context,
                      info,
                      iniciarDescargaAlAbrir: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                BotonArmonioso(
                  key: const Key('ajustes_buscar_actualizacion'),
                  texto: _revisando
                      ? 'Buscando actualización...'
                      : 'Buscar actualizaciones',
                  icono: Icons.system_update_rounded,
                  color: AppTokens.azul,
                  variante: VarianteBoton.tonal,
                  compacto: true,
                  alTocar: _revisando ? null : _buscar,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
