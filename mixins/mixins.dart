import 'package:flutter/material.dart';

// Para aclarar: T es usado como un parametro generico, asi se puede utilizar con cualquier tipo de Widget Stateful

// Mixin de Deteccion de Toques
mixin MixinToquePantalla<T extends StatefulWidget> on State<T> {
  int _toque = 0;

  int get toque => _toque;

  void unToque(TapUpDetails infoToque) {}

  void toqueLargo(LongPressStartDetails infoLargo) {}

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
}

// Mixin de Generacion de Listas y Filtrado
mixin MixinGenerarLista<T> {
  List<T> generarLista(Iterable<T> itemsLista) => List<T>.of(itemsLista);

  List<T> filtrarLista(List<T> itemsLista, bool Function(T item) condicion) =>
      itemsLista.where(condicion).toList();

  List<T> ordenarLista(List<T> itemsLista, int Function(T a, T b) comparar) =>
      List<T>.of(itemsLista)..sort(comparar);
}

// Genera un widget de flecha de retroceso generico.
mixin MixinFlechaRetroceder<T extends StatefulWidget> on State<T> {
  Widget crearFlechaVolver({
    VoidCallback? onPressed,
    String tooltip = 'Volver',
  }){
    return IconButton(
      tooltip: tooltip,
      icon: const Icon(Icons.arrow_back),
      onPressed: onPressed ?? _volver,
    );
  }

  void _volver() {
    final navegador = Navigator.of(context);
    if (navegador.canPop()) navegador.pop();
  }
}

// Validacion de multiples tipos de objetos y variables.
mixin MixinValidacionObjeto {
  bool objetoEsValido(Object? value) => value != null;

  bool stringEsValido(String? value) =>
      value != null && value.trim().isNotEmpty;

  bool coleccionEsValida<T>(Iterable<T>? values) =>
      values != null && values.isNotEmpty;
}

//Si se necesitan mas Mixins, porfavor hacer saber.