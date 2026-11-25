import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Rutas tipadas de los SVG generados por tool/generate_senadis_assets.dart.
abstract final class AppAssets {
  static const String combinacion = 'assets/pictograms/combinacion.svg';
  static const String dolorMalestar = 'assets/pictograms/dolor_malestar.svg';
  static const String emocionAnsioso = 'assets/pictograms/emocion_ansioso.svg';
  static const String emocionCansado = 'assets/pictograms/emocion_cansado.svg';
  static const String emocionEnojado = 'assets/pictograms/emocion_enojado.svg';
  static const String emocionFeliz = 'assets/pictograms/emocion_feliz.svg';
  static const String enElTrabajo = 'assets/pictograms/en_el_trabajo.svg';
  static const String estacionMetro = 'assets/pictograms/estacion_metro.svg';
  static const String estoyPerdido = 'assets/pictograms/estoy_perdido.svg';
  static const String hablaMasLento = 'assets/pictograms/habla_mas_lento.svg';
  static const String metroL1 = 'assets/pictograms/metro_l1.svg';
  static const String metroL2 = 'assets/pictograms/metro_l2.svg';
  static const String metroL3 = 'assets/pictograms/metro_l3.svg';
  static const String metroL4 = 'assets/pictograms/metro_l4.svg';
  static const String metroL4a = 'assets/pictograms/metro_l4a.svg';
  static const String metroL5 = 'assets/pictograms/metro_l5.svg';
  static const String metroL6 = 'assets/pictograms/metro_l6.svg';
  static const String necesitoAgua = 'assets/pictograms/necesito_agua.svg';
  static const String necesitoBano = 'assets/pictograms/necesito_bano.svg';
  static const String noEntiendo = 'assets/pictograms/no_entiendo.svg';
  static const String paraderoMicro = 'assets/pictograms/paradero_micro.svg';
  static const String pedirAyuda = 'assets/pictograms/pedir_ayuda.svg';
  static const String tarjetaBip = 'assets/pictograms/tarjeta_bip.svg';
  static const String almuerzo = 'assets/icons/almuerzo.svg';
  static const String baileMusica = 'assets/icons/baile_musica.svg';
  static const String cena = 'assets/icons/cena.svg';
  static const String cicloMenstrual = 'assets/icons/ciclo_menstrual.svg';
  static const String consultaMedica = 'assets/icons/consulta_medica.svg';
  static const String desayuno = 'assets/icons/desayuno.svg';
  static const String despertar = 'assets/icons/despertar.svg';
  static const String dormirHora = 'assets/icons/dormir_hora.svg';
  static const String ducharme = 'assets/icons/ducharme.svg';
  static const String dulcesChatarra = 'assets/icons/dulces_chatarra.svg';
  static const String emergenciaSos = 'assets/icons/emergencia_sos.svg';
  static const String enCasa = 'assets/icons/en_casa.svg';
  static const String eventoCalendario = 'assets/icons/evento_calendario.svg';
  static const String higiene = 'assets/icons/higiene.svg';
  static const String once = 'assets/icons/once.svg';
  static const String ordenarPieza = 'assets/icons/ordenar_pieza.svg';
  static const String salidaSegura = 'assets/icons/salida_segura.svg';
  static const String tomarRemedios = 'assets/icons/tomar_remedios.svg';
  static const String turnoTrabajo = 'assets/icons/turno_trabajo.svg';
  static const String vasoAgua = 'assets/icons/vaso_agua.svg';
  static const String videojuegos = 'assets/icons/videojuegos.svg';

  /// Todas las rutas (para pruebas y precarga).
  static const List<String> todos = [
    combinacion,
    dolorMalestar,
    emocionAnsioso,
    emocionCansado,
    emocionEnojado,
    emocionFeliz,
    enElTrabajo,
    estacionMetro,
    estoyPerdido,
    hablaMasLento,
    metroL1,
    metroL2,
    metroL3,
    metroL4,
    metroL4a,
    metroL5,
    metroL6,
    necesitoAgua,
    necesitoBano,
    noEntiendo,
    paraderoMicro,
    pedirAyuda,
    tarjetaBip,
    almuerzo,
    baileMusica,
    cena,
    cicloMenstrual,
    consultaMedica,
    desayuno,
    despertar,
    dormirHora,
    ducharme,
    dulcesChatarra,
    emergenciaSos,
    enCasa,
    eventoCalendario,
    higiene,
    once,
    ordenarPieza,
    salidaSegura,
    tomarRemedios,
    turnoTrabajo,
    vasoAgua,
    videojuegos,
  ];
}

/// Muestra un SVG de la app. Si el archivo falta, muestra un ícono de
/// respaldo en vez de romper la pantalla.
class AppSvg extends StatelessWidget {
  const AppSvg(this.ruta, {super.key, this.tamano = 48, this.etiqueta});

  final String ruta;
  final double tamano;

  /// Texto para lectores de pantalla. `null` = decorativo.
  final String? etiqueta;

  @override
  Widget build(BuildContext context) {
    final imagen = SvgPicture.asset(
      ruta,
      width: tamano,
      height: tamano,
      excludeFromSemantics: etiqueta == null,
      semanticsLabel: etiqueta,
      placeholderBuilder: (_) => SizedBox.square(dimension: tamano),
    );
    return imagen;
  }
}
