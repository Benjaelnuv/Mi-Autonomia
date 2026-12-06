part of 'pantalla_pictogramas.dart';

enum _AccionEdicion { agregar, quitar }

/// Hoja del modo edición (⚙️): pide confirmar antes de cambiar opciones,
/// para evitar toques accidentales cuando la persona va en la calle.
class _HojaModoEdicion extends StatelessWidget {
  const _HojaModoEdicion({required this.hayPropias});

  final bool hayPropias;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Cambiar mis opciones'),
        const SizedBox(height: 8),
        const NoSplitText(
          'Esto es solo para agregar o quitar opciones. '
          'No hace falta para hablar.',
          style: TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 16),
        BotonArmonioso(
          texto: 'Agregar opción',
          icono: Icons.add_rounded,
          color: kBlue,
          variante: VarianteBoton.primario,
          alTocar: () => Navigator.of(context).pop(_AccionEdicion.agregar),
        ),
        if (hayPropias) ...[
          const SizedBox(height: 12),
          BotonArmonioso(
            texto: 'Quitar opciones',
            icono: Icons.remove_circle_outline_rounded,
            color: AppTokens.rojo,
            variante: VarianteBoton.tonal,
            alTocar: () => Navigator.of(context).pop(_AccionEdicion.quitar),
          ),
        ],
        const SizedBox(height: 12),
        BotonArmonioso(
          texto: 'Cancelar',
          variante: VarianteBoton.contorno,
          compacto: true,
          alTocar: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Aviso fijo mientras el modo edición está activo.
class _AvisoEdicion extends StatelessWidget {
  const _AvisoEdicion({required this.onListo});

  final VoidCallback onListo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: contentColor(context), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilaAdaptable(
            children: [
              const NoSplitText(
                'Modo edición: toca una opción tuya para quitarla.',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              FilledButton.icon(
                onPressed: onListo,
                icon: const Icon(Icons.check_rounded),
                label: const NoSplitText('Listo'),
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, altoMinimoTactil(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvisoDeshacer extends StatelessWidget {
  const _AvisoDeshacer({required this.texto, required this.onDeshacer});

  final String texto;
  final VoidCallback onDeshacer;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: contentColor(context), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilaAdaptable(
            children: [
              NoSplitText(texto,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              OutlinedButton.icon(
                onPressed: onDeshacer,
                icon: const Icon(Icons.undo_rounded),
                label: const NoSplitText('Deshacer',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, altoMinimoTactil(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para agregar una opción propia (solo en este teléfono).
class _HojaAgregarOpcion extends StatefulWidget {
  const _HojaAgregarOpcion({required this.existentes});

  final List<OpcionPictograma> existentes;

  @override
  State<_HojaAgregarOpcion> createState() => _EstadoHojaAgregarOpcion();
}

class _EstadoHojaAgregarOpcion extends State<_HojaAgregarOpcion> {
  final TextEditingController _texto = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _guardar() {
    final error = validarOpcionNueva(_texto.text, widget.existentes);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_texto.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Agregar opción'),
        const SizedBox(height: 12),
        TextField(
          controller: _texto,
          autofocus: true,
          maxLength: kMaxLargoOpcion,
          style: const TextStyle(fontSize: 20),
          onSubmitted: (_) => _guardar(),
          decoration: InputDecoration(
            labelText: 'Escribe la opción',
            errorText: _error,
            errorStyle: const TextStyle(fontSize: 16),
            suffixIcon: BotonDictadoInput(
              controller: _texto,
              onDictado: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        BotonArmonioso(
          texto: 'Guardar',
          icono: Icons.check_rounded,
          color: AppTokens.verde,
          variante: VarianteBoton.primario,
          alTocar: _guardar,
        ),
      ],
    );
  }
}

/// Hoja sencilla para fijar un tablero o acceso directo de pictogramas fuera
/// de la app (en la pantalla de inicio de Android, sin pedir PIN).
class _HojaAccesoRapidoPictogramas extends StatefulWidget {
  const _HojaAccesoRapidoPictogramas();

  @override
  State<_HojaAccesoRapidoPictogramas> createState() =>
      _EstadoHojaAccesoRapidoPictogramas();
}

class _EstadoHojaAccesoRapidoPictogramas
    extends State<_HojaAccesoRapidoPictogramas> {
  String? _mensajeManual;

  Future<void> _ponerWidget() async {
    final ok = await AgendaWidgetService.instance.fijarWidgetPictogramas();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      showNotice(
        'Sigue el aviso de tu teléfono para dejar el tablero en tu inicio.',
        color: kBlue,
        icon: Icons.widgets_rounded,
      );
    } else {
      setState(() {
        _mensajeManual =
            'Para ponerlo a mano: mantén presionado un espacio libre en la '
            'pantalla de inicio de tu celular, toca «Widgets» y elige '
            '«Pictogramas Mi Autonomía».';
      });
    }
  }

  Future<void> _ponerAccesoDirecto() async {
    final ok =
        await AgendaWidgetService.instance.fijarAccesoDirectoPictogramas();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      showNotice(
        'Sigue el aviso de tu teléfono para agregar el acceso directo.',
        color: kGreen,
        icon: Icons.add_to_home_screen_rounded,
      );
    } else {
      setState(() {
        _mensajeManual =
            'También puedes mantener presionado el ícono de It’s my life y '
            'arrastrar «Pictogramas» a tu pantalla de inicio.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('hoja_acceso_rapido_pictogramas'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('Acceso rápido en tu inicio'),
        const NoSplitText(
          'Úsalo sin abrir toda la app ni poner clave. Ideal para pedir '
          'ayuda, agua o volver a casa con un toque.',
          style: TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 16),
        BotonArmonioso(
          key: const Key('btn_fijar_widget_pictogramas'),
          texto: 'Poner tablero 2×2 (Ayuda, Agua, Casa)',
          icono: Icons.grid_view_rounded,
          color: const Color(0xFF0369A1),
          variante: VarianteBoton.primario,
          alTocar: _ponerWidget,
        ),
        const SizedBox(height: 12),
        BotonArmonioso(
          key: const Key('btn_fijar_atajo_pictogramas'),
          texto: 'Poner ícono directo «Pictogramas»',
          icono: Icons.touch_app_rounded,
          color: AppTokens.azul,
          variante: VarianteBoton.tonal,
          alTocar: _ponerAccesoDirecto,
        ),
        if (_mensajeManual != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTokens.azul.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppTokens.radio),
              border: Border.all(color: AppTokens.azul, width: 1.5),
            ),
            child: NoSplitText(
              _mensajeManual!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        BotonArmonioso(
          texto: 'Cerrar',
          variante: VarianteBoton.contorno,
          compacto: true,
          alTocar: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Fila de botones grandes para filtrar: "Todos" y una por categoría.
class _FiltroCategorias extends StatelessWidget {
  const _FiltroCategorias({required this.seleccionada, required this.onCambio});

  final CategoriaPictograma? seleccionada;
  final ValueChanged<CategoriaPictograma?> onCambio;

  @override
  Widget build(BuildContext context) {
    // Alto según la escala de texto: la fila no se corta con letra grande.
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return SizedBox(
      height: 60 + 24 * escala,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        children: [
          _BotonFiltro(
            titulo: 'Todos',
            icono: Icons.apps,
            color: kInk,
            activo: seleccionada == null,
            onTap: () => onCambio(null),
          ),
          for (final c in CategoriaPictograma.values)
            _BotonFiltro(
              titulo: c.titulo,
              icono: c.icono,
              color: c.color,
              activo: seleccionada == c,
              onTap: () => onCambio(c),
            ),
        ],
      ),
    );
  }
}

class _BotonFiltro extends StatelessWidget {
  const _BotonFiltro({
    required this.titulo,
    required this.icono,
    required this.color,
    required this.activo,
    required this.onTap,
  });

  final String titulo;
  final IconData icono;
  final Color color;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texto = activo
        ? (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
              ? Colors.white
              : kInk)
        : contentColor(context);

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Semantics(
        button: true,
        selected: activo,
        child: Material(
          color: activo ? color : surfaceColor(context),
          shape: StadiumBorder(side: BorderSide(color: color, width: 3)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Icon(icono, size: 28, color: activo ? texto : color),
                  const SizedBox(width: 8),
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: texto,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Panel inferior con la frase en letra grande, para mostrarla a otra
/// persona, y un botón para volver a escucharla.
class _PanelFrase extends StatelessWidget {
  const _PanelFrase({required this.pictograma, required this.onRepetir});

  final Pictograma pictograma;
  final VoidCallback onRepetir;

  @override
  Widget build(BuildContext context) {
    final p = pictograma;
    return Material(
      color: p.colorContraste,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              SimboloPictograma(pictograma: p, size: 56),
              const SizedBox(width: 14),
              Expanded(
                // Franja gigante (Parte 4.3): para enseñarla al chofer o al
                // guardia cuando hay mucho ruido y no se escucha la voz.
                child: NoSplitText(
                  p.frase,
                  style: TextStyle(
                    fontSize: 27,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                    color: p.colorTexto,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: onRepetir,
                tooltip: 'Escuchar otra vez',
                iconSize: 34,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: kInk,
                  minimumSize: const Size(60, 60),
                ),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
