import 'package:flutter/material.dart';

import '../core/mixins.dart';
import '../core/state.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../features/mi_dia/adaptivo.dart';
import '../shared/base/base.dart';
import '../shared/widgets/boton_dictado_input.dart';

/// Registro inicial: nombre de usuario y sexo biológico.
/// El sexo biológico se usa para mostrar u ocultar el módulo "Mi regla".
class PantallaRegistro extends StatefulWidget {
  const PantallaRegistro({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<PantallaRegistro> createState() => _EstadoPantallaRegistro();
}

class _EstadoPantallaRegistro extends State<PantallaRegistro>
    with MixinLimpieza<PantallaRegistro> {
  late final _name = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late final _pin = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  late final _confirmPin = registrarLimpieza(
    TextEditingController(),
    (controller) => controller.dispose(),
  );
  Sexo? _sex;
  bool _pinEnabled = true;
  bool _nameError = false;
  bool _sexError = false;
  String? _pinError;

  void _submit() {
    final name = _name.text.trim();
    final pin = _pin.text;
    setState(() {
      _nameError = name.length < 2;
      _sexError = _sex == null;
      _pinError = !_pinEnabled
          ? null
          : !RegExp(r'^[0-9]{4}$').hasMatch(pin)
          ? 'El PIN debe tener 4 números.'
          : pin != _confirmPin.text
          ? 'Los PIN no coinciden.'
          : null;
    });
    if (_nameError || _sexError || _pinError != null) return;
    appState.register(
      name,
      _sex!,
      pin: _pinEnabled ? pin : '',
      pinEnabled: _pinEnabled,
    );
    widget.onDone();
    showNotice('¡Hola $name! Qué bueno tenerte aquí 🎉');
  }

  Widget _pinField(String label, TextEditingController controller) => TextField(
    controller: controller,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 4,
    style: const TextStyle(fontSize: 22, letterSpacing: 8),
    onChanged: (_) => setState(() => _pinError = null),
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: const Icon(Icons.lock_outline),
      counterText: '',
      filled: true,
      fillColor: surfaceColor(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: LogoAplicacion(size: 72)),
              const SizedBox(height: 6),
              const NoSplitText(
                '¡Bienvenido a\nIt\'s my life!',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: kBlue,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              const NoSplitText(
                'Primero cuéntanos un poco de ti.',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 12),
              const NoSplitText(
                '¿Cómo quieres que te llamemos?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                maxLength: 20,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                onChanged: (_) => setState(() => _nameError = false),
                decoration: InputDecoration(
                  hintText: 'Mi nombre de usuario',
                  prefixIcon: const Icon(Icons.person, size: 28),
                  suffixIcon: BotonDictadoInput(
                    controller: _name,
                    onDictado: (_) => setState(() => _nameError = false),
                  ),
                  filled: true,
                  fillColor: surfaceColor(context),
                  errorText: _nameError ? 'Escribe tu nombre 😊' : null,
                  errorStyle: const TextStyle(fontSize: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const NoSplitText(
                'Sexo biológico',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              const NoSplitText(
                'Con esto la app se adapta a ti.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              // Lado a lado en 360+ dp con letra normal; apiladas en 320 dp o letra grande.
              FilaAdaptable(
                espacio: 12,
                children: [
                  _TarjetaSexo(
                    label: 'Mujer',
                    icon: Icons.female,
                    color: kRed,
                    selected: _sex == Sexo.mujer,
                    onTap: () => setState(() {
                      _sex = Sexo.mujer;
                      _sexError = false;
                    }),
                  ),
                  _TarjetaSexo(
                    label: 'Hombre',
                    icon: Icons.male,
                    color: kBlue,
                    selected: _sex == Sexo.hombre,
                    onTap: () => setState(() {
                      _sex = Sexo.hombre;
                      _sexError = false;
                    }),
                  ),
                ],
              ),
              if (_sexError)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: NoSplitText(
                    'Elige una opción 😊',
                    style: TextStyle(fontSize: 16, color: kRed),
                  ),
                ),
              const SizedBox(height: 12),
              const NoSplitText(
                'Crea tu clave',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const NoSplitText(
                  'Usar PIN para entrar',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                subtitle: const NoSplitText(
                  'Puedes entrar sin PIN si lo desactivas.',
                ),
                value: _pinEnabled,
                onChanged: (enabled) => setState(() {
                  _pinEnabled = enabled;
                  _pinError = null;
                }),
              ),
              if (_pinEnabled) ...[
                const SizedBox(height: 10),
                _pinField('Nuevo PIN', _pin),
                const SizedBox(height: 10),
                _pinField('Repite tu PIN', _confirmPin),
              ],
              if (_pinError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: NoSplitText(
                    _pinError!,
                    style: const TextStyle(fontSize: 17, color: kRed),
                  ),
                ),
              const SizedBox(height: 20),
              BotonGrande(
                label: 'Crear mi cuenta',
                icon: Icons.check_circle,
                color: kGreen,
                onPressed: _submit,
              ),
              const SizedBox(height: 16),
              const NotaPrivacidad(),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaSexo extends StatelessWidget {
  const _TarjetaSexo({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = appState.accessibilityReduceMotion;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: selected ? Colors.white : color),
            const SizedBox(height: 4),
            NoSplitText(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: selected ? Colors.white : kInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
