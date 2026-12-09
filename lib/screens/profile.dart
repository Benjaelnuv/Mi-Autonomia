import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../services/agenda_widget_service.dart';
import '../services/camara_segura_service.dart';
import '../services/contactos_service.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_dictado_input.dart';
import '../shared/widgets/editor_turno_semanal.dart';

class PantallaPerfil extends StatefulWidget {
  const PantallaPerfil({super.key});

  @override
  State<PantallaPerfil> createState() => _EstadoPantallaPerfil();
}

class _EstadoPantallaPerfil extends State<PantallaPerfil>
    with MixinLimpieza<PantallaPerfil> {
  static const _avatars = ['😊', '🌟', '🦋', '🐱', '🌈', '🚀', '🌻', '🎨'];

  late final _name = registrarLimpieza(
    TextEditingController(text: appState.username),
    (controller) => controller.dispose(),
  );
  late final _emergencyPhone = registrarLimpieza(
    TextEditingController(text: appState.emergencyPhone ?? ''),
    (controller) => controller.dispose(),
  );
  DateTime? _birthday = appState.birthday;
  TurnoLaboral? _workShift = appState.workShift?.copiar();
  String _avatar = appState.profileAvatar;
  String? _imagePath = appState.profileImagePath;

  String _birthdayLabel() {
    final date = _birthday;
    if (date == null) return 'Elige tu fecha de cumpleaños';
    return '${date.day} de ${monthNames[date.month - 1]} de ${date.year}';
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Selecciona tu cumpleaños',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (selected != null) setState(() => _birthday = selected);
  }

  Future<void> _pickImage() async {
    final res = await CamaraSeguraService.instance.elegirFoto(
      ImageSource.gallery,
    );
    if (!mounted) return;
    if (res.ok) {
      setState(() => _imagePath = res.path);
    } else if (res.mensajeError != null) {
      showNotice(res.mensajeError!, color: kRed);
    }
  }

  void _save() {
    final name = _name.text.trim();
    if (name.length < 2) {
      showNotice('Escribe un nombre de al menos 2 letras.', color: kRed);
      return;
    }
    final turno = _workShift;
    if (turno != null && !turno.todosLosHorariosValidos()) {
      showNotice(
        'En todos tus días laborales, la hora de salida debe ser después de la entrada.',
        color: kRed,
      );
      return;
    }
    appState.updateProfile(
      name: name,
      birthday: _birthday,
      imagePath: _imagePath,
      avatar: _avatar,
      emergencyPhone: _emergencyPhone.text.trim(),
    );
    appState.setWorkShift(_workShift);
    // El botón rojo del widget SOS llama con un toque si Android lo permite.
    if (_emergencyPhone.text.trim().isNotEmpty) {
      AgendaWidgetService.instance.solicitarPermisoLlamadaSos();
    }
    showNotice('Tu perfil se guardó correctamente.');
  }

  Widget _editorTurno(TurnoLaboral shift) => EditorTurnoSemanal(
    shift: shift,
    alCambiar: () => setState(() {}),
  );

  Future<void> _mostrarPopupContactosApoyo() async {
    HapticFeedback.selectionClick();
    final abrirContactos = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.contacts_rounded, color: kBlue, size: 28),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Teléfono de apoyo',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: const Text(
          'También puedes elegir tu teléfono de apoyo directamente desde los contactos guardados en tu teléfono.',
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Escribir yo'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.contacts_rounded),
            label: const Text('Abrir contactos'),
          ),
        ],
      ),
    );
    if (abrirContactos != true || !mounted) return;
    final elegido = await ContactosService.instance.elegirContactoTelefono();
    if (!mounted || elegido == null) return;
    final soloDigitos = elegido.telefono.replaceAll(RegExp(r'[^0-9]'), '');
    if (soloDigitos.isEmpty) return;
    setState(() {
      _emergencyPhone.text = soloDigitos;
    });
    appState.setEmergencyContact(
      name: elegido.nombre.isEmpty ? 'Contacto de emergencia' : elegido.nombre,
      phone: soloDigitos,
    );
    showNotice(
      'Teléfono de apoyo elegido: ${elegido.nombre.isNotEmpty ? elegido.nombre : soloDigitos}',
      color: kGreen,
      icon: Icons.contact_phone_rounded,
    );
  }

  Widget _avatarPreview() {
    final imagePath = _imagePath;
    final existe = imagePath != null && File(imagePath).existsSync();
    return CircleAvatar(
      radius: 62,
      backgroundColor: kBlue.withValues(alpha: 0.15),
      backgroundImage: existe ? ResizeImage(FileImage(File(imagePath)), width: 256) : null,
      onBackgroundImageError: existe
          ? (_, _) {
              if (mounted) setState(() => _imagePath = null);
            }
          : null,
      child: !existe
          ? Text(_avatar, style: const TextStyle(fontSize: 64))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi perfil'),
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: _avatarPreview()),
          const SizedBox(height: 12),
          BotonArmonioso(
            texto: 'Elegir una imagen',
            icono: Icons.photo_library_outlined,
            color: AppTokens.azul,
            variante: VarianteBoton.tonal,
            compacto: true,
            alTocar: _pickImage,
          ),
          const SizedBox(height: 22),
          const NoSplitText(
            'Elige un avatar',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final avatar in _avatars)
                ChoiceChip(
                  label: Text(avatar, style: const TextStyle(fontSize: 30)),
                  selected: _imagePath == null && _avatar == avatar,
                  onSelected: (_) => setState(() {
                    _avatar = avatar;
                    _imagePath = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            maxLength: 20,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              labelText: '¿Cómo quieres que te llamemos?',
              prefixIcon: const Icon(Icons.person_outline),
              suffixIcon: BotonDictadoInput(controller: _name),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _emergencyPhone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              labelText: 'Teléfono de apoyo',
              hintText: 'Ejemplo: 133',
              prefixIcon: const Icon(Icons.phone_outlined),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BotonDictadoInput(
                    controller: _emergencyPhone,
                    soloNumeros: true,
                    compacto: true,
                  ),
                  IconButton(
                    key: const Key('perfil_ayuda_contactos'),
                    tooltip: 'Elegir desde mis contactos',
                    icon: const Icon(Icons.contacts_rounded, color: kBlue),
                    onPressed: _mostrarPopupContactosApoyo,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          BotonArmonioso(
            key: const Key('perfil_elegir_contacto_apoyo'),
            texto: 'Elegir desde mis contactos guardados',
            icono: Icons.contacts_rounded,
            color: AppTokens.azul,
            variante: VarianteBoton.tonal,
            compacto: true,
            alTocar: _mostrarPopupContactosApoyo,
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cake_outlined, color: kRed, size: 30),
              title: const NoSplitText(
                'Fecha de cumpleaños',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              subtitle: NoSplitText(
                _birthdayLabel(),
                style: const TextStyle(fontSize: 17),
              ),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _pickBirthday,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  secondary: const Icon(Icons.work_outline, color: kBlue),
                  title: const NoSplitText(
                    'Tengo un turno laboral',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                  ),
                  subtitle: NoSplitText(
                    _workShift == null
                        ? 'Opcional: aparecerá en Mi calendario.'
                        : 'Se mostrará en Mi calendario los días elegidos.',
                  ),
                  value: _workShift != null,
                  onChanged: (enabled) => setState(() {
                    _workShift = enabled
                        ? TurnoLaboral(
                            description: 'Mi turno',
                            weekdays: {1, 2, 3, 4, 5},
                            start: const TimeOfDay(hour: 9, minute: 0),
                            end: const TimeOfDay(hour: 13, minute: 0),
                          )
                        : null;
                  }),
                ),
                if (_workShift != null) _editorTurno(_workShift!),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Parte 5.4: proteger "Mi salud" y el ciclo si se presta el teléfono.
          ListenableBuilder(
            listenable: appState,
            builder: (context, _) => Card(
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                secondary: const Icon(Icons.health_and_safety, color: kRed),
                title: const NoSplitText(
                  'Pedir PIN para entrar a Mi salud',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                subtitle: NoSplitText(
                  appState.pinEnabled
                      ? 'Protege tu información de salud si prestas tu teléfono.'
                      : 'Primero crea tu clave PIN en la pantalla de inicio.',
                ),
                value: appState.pinEnabled && appState.pinSaludHabilitado,
                onChanged: appState.pinEnabled
                    ? (activo) {
                        HapticFeedback.selectionClick();
                        appState.setPinSaludHabilitado(activo);
                      }
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 24),
          BotonGrande(
            label: 'Guardar mi perfil',
            icon: Icons.save,
            onPressed: _save,
          ),
          const SizedBox(height: 12),
          const NotaPrivacidad(),
        ],
      ),
    );
  }
}
