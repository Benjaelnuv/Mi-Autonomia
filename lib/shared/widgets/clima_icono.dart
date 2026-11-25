import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ClimaIcono extends StatelessWidget {
  const ClimaIcono({
    super.key,
    this.mensaje = '',
    this.probLluvia,
    this.tempMax,
    this.tempMin,
    this.size = 40.0,
  });

  final String mensaje;
  final num? probLluvia;
  final num? tempMax;
  final num? tempMin;
  final double size;

  static String obtenerAssetPath({
    String mensaje = '',
    num? probLluvia,
    num? tempMax,
    num? tempMin,
  }) {
    final msg = mensaje.toLowerCase();

    // 1. Tormenta eléctrica
    if (msg.contains('tormenta') ||
        msg.contains('trueno') ||
        msg.contains('eléctric') ||
        msg.contains('electr')) {
      return 'assets/clima/clima_tormenta.svg';
    }

    // 2. Nieve
    if (msg.contains('nieve') ||
        msg.contains('nevada') ||
        msg.contains('aguanieve') ||
        msg.contains('helada')) {
      return 'assets/clima/clima_nieve.svg';
    }

    // 3. Lluvia / Precipitaciones
    if ((probLluvia != null && probLluvia > 40) ||
        msg.contains('lluvia') ||
        msg.contains('precipita') ||
        msg.contains('chubasc') ||
        msg.contains('llovizna')) {
      return 'assets/clima/clima_lluvia.svg';
    }

    // 4. Viento
    if (msg.contains('viento') ||
        msg.contains('ventolera') ||
        msg.contains('temporal') ||
        msg.contains('ráfaga')) {
      return 'assets/clima/clima_viento.svg';
    }

    // 5. Niebla / Neblina
    if (msg.contains('niebla') ||
        msg.contains('neblina') ||
        msg.contains('bruma') ||
        msg.contains('humo')) {
      return 'assets/clima/clima_niebla.svg';
    }

    // 6. Calor / Soleado
    if ((tempMax != null && tempMax >= 28) ||
        msg.contains('calor') ||
        msg.contains('caluroso') ||
        msg.contains('soleado') ||
        msg.contains('despejado')) {
      return 'assets/clima/clima_calor.svg';
    }

    // 7. Frío
    if ((tempMin != null && tempMin <= 8) ||
        msg.contains('frío') ||
        msg.contains('frio') ||
        msg.contains('baja temp')) {
      return 'assets/clima/clima_frio.svg';
    }

    // 8. Nublado (defecto)
    return 'assets/clima/clima_nublado.svg';
  }

  static Color obtenerColorTema({
    String mensaje = '',
    num? probLluvia,
    num? tempMax,
    num? tempMin,
  }) {
    final asset = obtenerAssetPath(
      mensaje: mensaje,
      probLluvia: probLluvia,
      tempMax: tempMax,
      tempMin: tempMin,
    );

    if (asset.contains('tormenta')) return const Color(0xFF6366F1);
    if (asset.contains('nieve')) return const Color(0xFF0EA5E9);
    if (asset.contains('lluvia')) return const Color(0xFF2563EB);
    if (asset.contains('viento')) return const Color(0xFF0D9488);
    if (asset.contains('niebla')) return const Color(0xFF64748B);
    if (asset.contains('calor')) return const Color(0xFFEA580C);
    if (asset.contains('frio')) return const Color(0xFF0284C7);
    return const Color(0xFF475569);
  }

  @override
  Widget build(BuildContext context) {
    final assetPath = obtenerAssetPath(
      mensaje: mensaje,
      probLluvia: probLluvia,
      tempMax: tempMax,
      tempMin: tempMin,
    );

    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      semanticsLabel: mensaje.isNotEmpty ? mensaje : 'Pictograma del clima',
    );
  }
}
