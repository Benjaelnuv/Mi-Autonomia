/// Denominaciones reales de billetes y monedas en Chile (CLP).
class DenominacionClp {
  const DenominacionClp({
    required this.valor,
    required this.esBillete,
    required this.singular,
    required this.plural,
  });

  final int valor;
  final bool esBillete;
  final String singular;
  final String plural;
}

const List<DenominacionClp> kDenominacionesClp = [
  DenominacionClp(
    valor: 20000,
    esBillete: true,
    singular: 'billete de \$20.000',
    plural: 'billetes de \$20.000',
  ),
  DenominacionClp(
    valor: 10000,
    esBillete: true,
    singular: 'billete de \$10.000',
    plural: 'billetes de \$10.000',
  ),
  DenominacionClp(
    valor: 5000,
    esBillete: true,
    singular: 'billete de \$5.000',
    plural: 'billetes de \$5.000',
  ),
  DenominacionClp(
    valor: 2000,
    esBillete: true,
    singular: 'billete de \$2.000',
    plural: 'billetes de \$2.000',
  ),
  DenominacionClp(
    valor: 1000,
    esBillete: true,
    singular: 'billete de \$1.000',
    plural: 'billetes de \$1.000',
  ),
  DenominacionClp(
    valor: 500,
    esBillete: false,
    singular: 'moneda de \$500',
    plural: 'monedas de \$500',
  ),
  DenominacionClp(
    valor: 100,
    esBillete: false,
    singular: 'moneda de \$100',
    plural: 'monedas de \$100',
  ),
  DenominacionClp(
    valor: 50,
    esBillete: false,
    singular: 'moneda de \$50',
    plural: 'monedas de \$50',
  ),
  DenominacionClp(
    valor: 10,
    esBillete: false,
    singular: 'moneda de \$10',
    plural: 'monedas de \$10',
  ),
];

/// Resultado del cálculo de vuelto en pesos chilenos.
class ResultadoVuelto {
  const ResultadoVuelto({
    required this.precio,
    required this.pagado,
    required this.vuelto,
    required this.falta,
    required this.desglose,
  });

  final int precio;
  final int pagado;
  final int vuelto;
  final int falta;
  final List<({DenominacionClp denominacion, int cantidad})> desglose;

  bool get alcanza => falta == 0 && precio > 0;

  String get explicacionLecturaFacil {
    if (precio <= 0) return 'Escribe cuánto cuesta lo que quieres comprar.';
    if (falta > 0) {
      return 'Te faltan ${_pesos(falta)} para poder pagar.';
    }
    if (vuelto == 0) {
      return 'Pagaste justo. No te tienen que dar vuelto.';
    }
    final piezas = desglose
        .map(
          (d) =>
              '${d.cantidad} ${d.cantidad == 1 ? d.denominacion.singular : d.denominacion.plural}',
        )
        .join(', ');
    return 'Te tienen que dar ${_pesos(vuelto)} de vuelto: $piezas.';
  }
}

/// Calcula el vuelto y su desglose óptimo en billetes y monedas de Chile.
ResultadoVuelto calcularVueltoClp({required int precio, required int pagado}) {
  if (precio <= 0 || pagado <= 0) {
    return ResultadoVuelto(
      precio: precio < 0 ? 0 : precio,
      pagado: pagado < 0 ? 0 : pagado,
      vuelto: 0,
      falta: precio > pagado ? precio - pagado : 0,
      desglose: const [],
    );
  }
  if (pagado < precio) {
    return ResultadoVuelto(
      precio: precio,
      pagado: pagado,
      vuelto: 0,
      falta: precio - pagado,
      desglose: const [],
    );
  }
  final vuelto = pagado - precio;
  var restante = vuelto;
  final desglose = <({DenominacionClp denominacion, int cantidad})>[];
  for (final d in kDenominacionesClp) {
    if (restante >= d.valor) {
      final cant = restante ~/ d.valor;
      restante -= cant * d.valor;
      desglose.add((denominacion: d, cantidad: cant));
    }
  }
  return ResultadoVuelto(
    precio: precio,
    pagado: pagado,
    vuelto: vuelto,
    falta: 0,
    desglose: desglose,
  );
}

String _pesos(int valor) {
  final s = valor.toString();
  final buf = StringBuffer('\$');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}
