import 'package:flutter/material.dart';

mixin MixinLimpieza<T extends StatefulWidget> on State<T> {
  final List<VoidCallback> _limpiezas = [];

  R registrarLimpieza<R>(R recurso, void Function(R) limpiar) {
    _limpiezas.add(() => limpiar(recurso));
    return recurso;
  }

  @override
  void dispose() {
    try {
      for (final limpiar in _limpiezas.reversed) {
        limpiar();
      }
    } finally {
      _limpiezas.clear();
      super.dispose();
    }
  }
}

mixin MixinUtilidades<T extends StatefulWidget> on State<T> {
  int _toque = 0;

  int get toque => _toque;

  /// Proporciona una flecha de navegación para un State.
  Widget crearFlechaVolver({
    VoidCallback? onPressed,
    String tooltip = 'Volver',
  }) {
    return IconButton(
      tooltip: tooltip,
      icon: const Icon(Icons.arrow_back),
      onPressed: onPressed ?? _volver,
    );
  }

  /// Agrega detección de toques y toques prolongados a un State.
  Widget detectaToques({required Widget child}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (infoToque) {
        _toque++;
        unToque(infoToque);
      },
      onLongPressStart: toqueLargo,
      child: child,
    );
  }

  void unToque(TapUpDetails infoToque) {}

  void toqueLargo(LongPressStartDetails infoLargo) {}

  /// Operaciones comunes para crear, filtrar y ordenar listas.
  List<E> generarLista<E>(Iterable<E> itemsLista) => List<E>.of(itemsLista);

  List<E> filtrarLista<E>(List<E> itemsLista, bool Function(E item) condicion) {
    return itemsLista.where(condicion).toList();
  }

  List<E> ordenarLista<E>(List<E> itemsLista, int Function(E a, E b) comparar) {
    return List<E>.of(itemsLista)..sort(comparar);
  }

  /// Validaciones básicas reutilizables para objetos y colecciones.
  bool objetoEsValido(Object? value) => 
    value != null;

  bool stringEsValido(String? value) =>
      value != null && value.trim().isNotEmpty;

  bool coleccionEsValida<E>(Iterable<E>? values) =>
      values != null && values.isNotEmpty;

  void _volver() {
    final navegador = Navigator.of(context);
    if (navegador.canPop()) navegador.pop();
  }
}
