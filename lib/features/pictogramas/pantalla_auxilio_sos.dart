import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_assets.dart';
import '../../core/state.dart';
import '../../core/theme.dart';
import '../../services/sos/sos_hardware_service.dart';
import '../../services/voz/tts_service.dart';
import '../../shared/base/base.dart';

/// "Pedir ayuda": pantalla para mostrar en la calle (guardia de Metro, chofer
/// o transeúnte). Se abre desde el widget SOS del escritorio SIN pedir el PIN,
/// por eso solo muestra lo necesario para recibir ayuda: el nombre y el
/// teléfono de la persona de confianza.
///
/// - Sube el brillo al máximo mientras está abierta y lo devuelve al salir.
/// - Lee la frase en voz alta al abrir.
/// - Llamar: persona de confianza o, si no hay, 133 (SAMU).
/// - Mensaje: abre la app de SMS con el texto listo (no se envía solo).
class PantallaAuxilioSos extends StatefulWidget {
  const PantallaAuxilioSos({super.key, this.hablar, this.sos});

  static const frasePrincipal = 'Necesito ayuda, por favor';
  static const fraseSecundaria = '¿Me puede orientar?';

  /// Voz inyectable para pruebas.
  final Hablar? hablar;

  /// Servicio inyectable para pruebas.
  final SosHardwareService? sos;

  @override
  State<PantallaAuxilioSos> createState() => _EstadoPantallaAuxilioSos();
}

class _EstadoPantallaAuxilioSos extends State<PantallaAuxilioSos> {
  SosHardwareService get _sos => widget.sos ?? SosHardwareService.instancia;
  Hablar get _voz => widget.hablar ?? TtsService.instancia.hablar;

  String? get _telefono => SosHardwareService.numeroValido(appState.emergencyPhone);

  String get _mensajeSms {
    final nombre = appState.username?.trim();
    final quien = nombre == null || nombre.isEmpty ? '' : ' Soy $nombre.';
    return 'Necesito ayuda.$quien Por favor llámame.';
  }

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    unawaited(_sos.brilloMaximo());
    unawaited(_hablar());
  }

  Future<void> _hablar() => _voz(
    '${PantallaAuxilioSos.frasePrincipal}. ${PantallaAuxilioSos.fraseSecundaria}',
  );

  Future<void> _llamar() async {
    final ok = await _sos.llamar(_telefono);
    if (!ok) showNotice('No se pudo abrir el teléfono para llamar.', color: kRed);
  }

  Future<void> _mensaje() async {
    final ok = await _sos.enviarSms(_telefono, _mensajeSms);
    if (!ok) {
      showNotice('No se pudo abrir los mensajes.', color: kRed);
    }
  }

  @override
  void dispose() {
    unawaited(TtsService.instancia.detener());
    unawaited(_sos.restaurarBrillo());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final altoContraste = appState.accessibilityHighContrast;
    final nombre = appState.username?.trim();
    final telefono = _telefono;
    final abajo = MediaQuery.paddingOf(context).bottom;

    final escalaActual = MediaQuery.textScalerOf(context).scale(1);
    final escalaCartel = TextScaler.linear(escalaActual.clamp(1.0, 1.35));

    return Scaffold(
      backgroundColor: altoContraste ? Colors.white : const Color(0xFFFFF7ED),
      appBar: AppBar(
        title: const NoSplitText('Pedir ayuda'),
        backgroundColor: AppTokens.sos,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          key: const Key('sos_lista'),
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + abajo),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Franja gigante: ya usa cuerpo 32/24 pt, por lo que acota el
              // sobre-escalado para dejar el botón de llamada siempre a mano.
              MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: escalaCartel),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: altoContraste ? Colors.black : AppTokens.sos,
                      borderRadius: BorderRadius.circular(
                        AppTokens.radioGrande,
                      ),
                    ),
                    child: Column(
                      children: [
                        const AppSvg(AppAssets.pedirAyuda, tamano: 56),
                        const SizedBox(height: 6),
                        NoSplitText(
                          PantallaAuxilioSos.frasePrincipal,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 32,
                            height: 1.12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        NoSplitText(
                          PantallaAuxilioSos.fraseSecundaria,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (nombre != null && nombre.isNotEmpty) ...[
                NoSplitText(
                  'Me llamo $nombre',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.tinta,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              DebouncedButton(
                key: const Key('sos_llamar'),
                texto: telefono == null
                    ? 'Llamar al 133'
                    : 'Llamar a mi contacto de emergencia',
                icono: Icons.phone_in_talk_rounded,
                color: AppTokens.verde,
                colorTexto: Colors.white,
                alTocar: _llamar,
              ),
              if (telefono != null) ...[
                const SizedBox(height: 12),
                DebouncedButton(
                  key: const Key('sos_mensaje'),
                  texto: 'Enviar un mensaje',
                  icono: Icons.sms_rounded,
                  color: AppTokens.azul,
                  colorTexto: Colors.white,
                  alTocar: _mensaje,
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTokens.radioGrande),
                  border: Border.all(
                    color: altoContraste ? Colors.black : AppTokens.amarillo,
                    width: altoContraste ? 2 : 3,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const NoSplitText(
                      'Mi contacto de emergencia',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.tinta,
                      ),
                    ),
                    const SizedBox(height: 4),
                    NoSplitText(
                      telefono ?? 'Sin teléfono guardado',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppTokens.tinta,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DebouncedButton(
                key: const Key('sos_escuchar'),
                texto: 'Escuchar otra vez',
                icono: Icons.volume_up_rounded,
                contorno: true,
                color: AppTokens.azul,
                alTocar: _hablar,
              ),
              if (telefono == null) ...[
                const SizedBox(height: 16),
                const NoSplitText(
                  'Puedes guardar tu contacto de emergencia en Mi perfil.',
                  style: TextStyle(fontSize: 17, color: AppTokens.tinta),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
