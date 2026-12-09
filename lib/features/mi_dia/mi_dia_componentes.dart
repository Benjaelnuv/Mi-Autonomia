part of 'pantalla_mi_dia.dart';

class _TiraSemanal extends StatelessWidget {
  const _TiraSemanal({
    required this.dias,
    required this.hoy,
    required this.seleccionado,
    required this.reduceMotion,
    required this.etiqueta,
    required this.diasConActividades,
    required this.puedeRetroceder,
    required this.puedeAvanzar,
    required this.onSemanaAnterior,
    required this.onSemanaSiguiente,
    required this.onElegir,
    this.onVolverAHoy,
  });

  final List<DateTime> dias;
  final DateTime hoy;
  final DateTime seleccionado;
  final bool reduceMotion;
  final String etiqueta;
  final Set<DateTime> diasConActividades;
  final bool puedeRetroceder;
  final bool puedeAvanzar;
  final VoidCallback? onSemanaAnterior;
  final VoidCallback? onSemanaSiguiente;
  final ValueChanged<DateTime> onElegir;
  final VoidCallback? onVolverAHoy;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('mi_dia_semana_anterior'),
              tooltip: 'Semana anterior',
              onPressed: puedeRetroceder ? onSemanaAnterior : null,
              icon: const Icon(Icons.chevron_left_rounded),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
            Expanded(
              child: Text(
                etiqueta,
                key: const Key('mi_dia_etiqueta_semana'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.texto,
                ),
              ),
            ),
            IconButton(
              key: const Key('mi_dia_semana_siguiente'),
              tooltip: 'Semana siguiente',
              onPressed: puedeAvanzar ? onSemanaSiguiente : null,
              icon: const Icon(Icons.chevron_right_rounded),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ),
        if (onVolverAHoy != null) ...[
          Center(
            child: ActionChip(
              key: const Key('mi_dia_volver_hoy'),
              avatar: Icon(Icons.today_rounded, size: 18, color: p.azulTexto),
              label: Text(
                'Volver a hoy',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: p.azulTexto,
                ),
              ),
              onPressed: onVolverAHoy,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            for (final d in dias)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _CeldaDia(
                    dia: d,
                    esHoy: d == hoy,
                    elegido: d == seleccionado,
                    tieneActividades: diasConActividades.contains(d),
                    paleta: p,
                    reduceMotion: reduceMotion,
                    onTap: () => onElegir(d),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CeldaDia extends StatelessWidget {
  const _CeldaDia({
    required this.dia,
    required this.esHoy,
    required this.elegido,
    required this.tieneActividades,
    required this.paleta,
    required this.reduceMotion,
    required this.onTap,
  });

  final DateTime dia;
  final bool esHoy;
  final bool elegido;
  final bool tieneActividades;
  final PaletaMiDia paleta;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorTexto = elegido ? Colors.white : paleta.texto;
    return Semantics(
      button: true,
      selected: elegido,
      label:
          '${nombreCompletoDia(dia)}${esHoy ? ', hoy' : ''}'
          '${tieneActividades ? ', con actividades' : ''}',
      excludeSemantics: true,
      child: Material(
        color: elegido ? kBlue : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: elegido
              ? BorderSide.none
              : esHoy
              ? BorderSide(color: paleta.azulTexto, width: 2)
              : paleta.borde,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: altoMinimoTactil(context)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      abreviaturaDia(dia),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorTexto,
                      ),
                    ),
                    Text(
                      '${dia.day}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tieneActividades
                            ? (elegido ? Colors.white : paleta.azulTexto)
                            : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ícono o sprite del ítem dentro de un círculo.
class _IconoItem extends StatelessWidget {
  const _IconoItem({required this.item, this.lado = 48, this.relleno});

  final ItemDelDia item;
  final double lado;
  final Color? relleno;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: relleno ?? item.color.withValues(alpha: 0.18),
      ),
      alignment: Alignment.center,
      child: item.sprite != null
          ? SpriteDecorativo(item.sprite!, size: lado * 0.66)
          : Icon(
              item.icono,
              size: lado * 0.55,
              color: relleno != null ? Colors.white : item.color,
            ),
    );
  }
}

class _TarjetaUrgente extends StatelessWidget {
  const _TarjetaUrgente({
    required this.item,
    required this.ahora,
    required this.puedePosponer,
    required this.onHecho,
    required this.onPosponer,
  });

  final ItemDelDia item;
  final DateTime ahora;
  final bool puedePosponer;
  final VoidCallback onHecho;
  final VoidCallback onPosponer;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final atrasado = estadoDe(item, ahora) == EstadoItem.atrasado;
    final colorBorde = atrasado ? const Color(0xFFDC2626) : kYellow;
    final pildora = textoPildora(item, ahora);
    final consultar = superoAtrasoMaximo(item, ahora);
    final primario = altoMinimoTactil(context, principal: true);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colorBorde, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: atrasado ? p.rojoFondo : p.amarilloFondo,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    atrasado
                        ? Icons.warning_amber_rounded
                        : Icons.schedule_rounded,
                    size: 20,
                    color: atrasado ? p.rojoTexto : p.amarilloTexto,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: NoSplitText(
                      pildora,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: atrasado ? p.rojoTexto : p.amarilloTexto,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _IconoItem(
                  item: item,
                  lado: 48,
                  relleno: item.sprite == null
                      ? (atrasado ? const Color(0xFFB91C1C) : item.color)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        item.titulo,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: p.texto,
                        ),
                      ),
                      NoSplitText(
                        subtextoUrgente(item, ahora),
                        style: TextStyle(fontSize: 16, color: p.secundario),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (consultar) ...[
              const SizedBox(height: 6),
              NoSplitText(
                kTextoConsultaMedico,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.texto,
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilaAdaptable(
              children: [
                FilledButton.icon(
                  onPressed: onHecho,
                  icon: const Icon(Icons.check_rounded, size: 28),
                  label: NoSplitText(
                    etiquetaAccion(item),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: kVerdeBoton,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, primario),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                if (puedePosponer)
                  FilledButton.icon(
                    onPressed: onPosponer,
                    icon: const Icon(Icons.schedule_rounded, size: 26),
                    label: const NoSplitText(
                      'En 10 min',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: kAmarilloBoton,
                      foregroundColor: kInk,
                      minimumSize: Size(0, primario),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaListo extends StatelessWidget {
  const _TarjetaListo({required this.item, required this.onDeshacer});

  final ItemDelDia item;
  final VoidCallback onDeshacer;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.verdeFondo,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: kVerdeBoton, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 36, color: p.verdeTexto),
                const SizedBox(width: 10),
                Expanded(
                  child: NoSplitText(
                    'Listo ✓  ${item.titulo}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: p.verdeTexto,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onDeshacer,
              icon: const Icon(Icons.undo_rounded, size: 26),
              label: const NoSplitText(
                'Deshacer',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, altoMinimoTactil(context, principal: true)),
                foregroundColor: p.verdeTexto,
                side: BorderSide(color: p.verdeTexto, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EstadoVacio extends StatelessWidget {
  const _EstadoVacio({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.wb_twilight_rounded, size: 48, color: p.secundario),
          const SizedBox(height: 10),
          NoSplitText(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: p.texto,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconoMomento(MomentoDia m) => switch (m) {
  MomentoDia.manana => Icons.wb_twilight_rounded,
  MomentoDia.tarde => Icons.wb_sunny_rounded,
  MomentoDia.noche => Icons.nightlight_round,
  MomentoDia.sinHora => Icons.schedule_rounded,
};

class _Bloque extends StatelessWidget {
  const _Bloque({
    required this.bloque,
    required this.abierto,
    required this.ahora,
    required this.esHoy,
    this.esDiaPasado = false,
    required this.reduceMotion,
    required this.onAlternar,
    required this.onCheck,
    required this.onAbrir,
    required this.onBorrar,
  });

  final BloqueDelDia bloque;
  final bool abierto;
  final DateTime ahora;
  final bool esHoy;
  final bool esDiaPasado;
  final bool reduceMotion;
  final VoidCallback onAlternar;
  final ValueChanged<ItemDelDia> onCheck;
  final ValueChanged<ItemDelDia> onAbrir;
  final ValueChanged<ItemDelDia> onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final nombre = nombreMomento(bloque.momento);
    final contador = bloque.total == 0
        ? ''
        : '${bloque.completados} de ${bloque.total} tareas completadas';
    final accion = abierto ? 'tocar para contraer' : 'tocar para expandir';

    final encabezado = Semantics(
      button: true,
      expanded: abierto,
      label: [
        'Bloque $nombre',
        if (contador.isNotEmpty) contador,
        accion,
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: p.tarjeta,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: p.borde,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onAlternar,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: altoMinimoTactil(context)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    _iconoMomento(bloque.momento),
                    size: 28,
                    color: p.azulTexto,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Text(
                          nombre,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: p.texto,
                          ),
                        ),
                        if (bloque.total > 0)
                          bloque.completo
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.verdeFondo,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_rounded,
                                        size: 20,
                                        color: p.verdeTexto,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${bloque.completados} de ${bloque.total}',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: p.verdeTexto,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Text(
                                  textoContador(
                                    bloque.completados,
                                    bloque.total,
                                  ),
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: p.secundario,
                                  ),
                                ),
                      ],
                    ),
                  ),
                  Icon(
                    abierto
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 30,
                    color: p.texto,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        encabezado,
        AnimatedSize(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: abierto
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in bloque.items) ...[
                      const SizedBox(height: 8),
                      _FilaItem(
                        item: item,
                        ahora: ahora,
                        esHoy: esHoy,
                        esDiaPasado: esDiaPasado,
                        onCheck: () => onCheck(item),
                        onAbrir: () => onAbrir(item),
                        onBorrar: () => onBorrar(item),
                      ),
                    ],
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _FilaItem extends StatelessWidget {
  const _FilaItem({
    required this.item,
    required this.ahora,
    required this.esHoy,
    this.esDiaPasado = false,
    required this.onCheck,
    required this.onAbrir,
    required this.onBorrar,
  });

  final ItemDelDia item;
  final DateTime ahora;
  final bool esHoy;
  final bool esDiaPasado;
  final VoidCallback onCheck;
  final VoidCallback onAbrir;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final estado = esHoy
        ? estadoDe(item, ahora)
        : (esDiaPasado
              ? estadoDe(item, ahora, esDiaPasado: true)
              : EstadoItem.pendiente);
    final atrasado = estado == EstadoItem.atrasado;
    final noCompletado = estado == EstadoItem.noCompletado;
    final pronto = estado == EstadoItem.pronto;
    final detalle = textoFila(
      item,
      ahora,
      esHoy: esHoy,
      esDiaPasado: esDiaPasado,
    );
    final colorDetalle = (atrasado || noCompletado)
        ? p.rojoTexto
        : pronto
        ? p.amarilloTexto
        : p.secundario;
    final abrible =
        item.origen == OrigenItem.evento ||
        (item.origen == OrigenItem.rutina && esHoy);

    final cuerpo = Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(
        children: [
          _IconoItem(item: item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NoSplitText(
                  item.titulo,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: item.hecho ? p.secundario : p.texto,
                    decoration: item.hecho ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (detalle.isNotEmpty)
                  Row(
                    children: [
                      if (atrasado || noCompletado) ...[
                        Icon(
                          noCompletado
                              ? Icons.cancel_outlined
                              : Icons.warning_amber_rounded,
                          size: 18,
                          color: colorDetalle,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: NoSplitText(
                          detalle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: atrasado || pronto || noCompletado
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: colorDetalle,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final Widget derecha;
    if (item.tieneCheck && esDiaPasado) {
      derecha = Semantics(
        label: item.hecho
            ? '${item.titulo}, completada'
            : '${item.titulo}, no completada',
        excludeSemantics: true,
        child: SizedBox(
          width: 64,
          height: 64,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.hecho ? kVerdeBoton : p.rojoFondo,
                border: Border.all(
                  color: item.hecho ? kVerdeBoton : p.rojoTexto,
                  width: 3,
                ),
              ),
              child: Icon(
                item.hecho ? Icons.check_rounded : Icons.close_rounded,
                color: item.hecho ? Colors.white : p.rojoTexto,
              ),
            ),
          ),
        ),
      );
    } else if (item.tieneCheck) {
      derecha = Semantics(
        container: true,
        button: true,
        checked: item.hecho,
        label: item.hecho
            ? '${item.titulo}, completada. Tocar para desmarcar'
            : 'Marcar ${item.titulo} como hecha',
        excludeSemantics: true,
        child: InkWell(
          onTap: onCheck,
          borderRadius: BorderRadius.circular(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.hecho ? kVerdeBoton : p.tarjeta,
                  border: Border.all(
                    color: item.hecho
                        ? kVerdeBoton
                        : pronto
                        ? const Color(0xFFB45309)
                        : p.secundario,
                    width: 3,
                  ),
                ),
                child: item.hecho
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : null,
              ),
            ),
          ),
        ),
      );
    } else if (abrible) {
      derecha = Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Icon(Icons.chevron_right_rounded, size: 30, color: p.texto),
      );
    } else {
      derecha = const SizedBox(width: 12);
    }

    return Material(
      color: p.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: p.borde,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: abrible ? onAbrir : null,
        onLongPress: item.tieneCheck ? onBorrar : null,
        child: Row(
          children: [
            Expanded(child: cuerpo),
            derecha,
          ],
        ),
      ),
    );
  }
}

class _TarjetaNoCompletadasAnteriores extends StatelessWidget {
  const _TarjetaNoCompletadasAnteriores({
    required this.tareas,
    required this.ahora,
    required this.onPasarAHoy,
    required this.onMarcarHecha,
    required this.onOcultar,
    this.onOcultarTodas,
  });

  final List<ElementoTarea> tareas;
  final DateTime ahora;
  final ValueChanged<ElementoTarea> onPasarAHoy;
  final ValueChanged<ElementoTarea> onMarcarHecha;
  final ValueChanged<ElementoTarea> onOcultar;
  final VoidCallback? onOcultarTodas;

  @override
  Widget build(BuildContext context) {
    final p = PaletaMiDia.of(context);
    final minAlto = altoMinimoTactil(context);
    return Container(
      key: const Key('mi_dia_no_completadas_anteriores'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.rojoTexto, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: p.rojoFondo,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(Icons.history_rounded, size: 20, color: p.rojoTexto),
                const SizedBox(width: 6),
                Flexible(
                  child: NoSplitText(
                    'No completadas de días anteriores',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: p.rojoTexto,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          NoSplitText(
            'No se repetirán mañana. Elige qué hacer:',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.secundario,
            ),
          ),
          for (final t in tareas) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.rojoFondo.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NoSplitText(
                    t.title,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: p.texto,
                    ),
                  ),
                  const SizedBox(height: 2),
                  NoSplitText(
                    '${etiquetaFechaTareaAnterior(t.fecha!, ahora)}'
                    '${t.time != null ? ' · ${formatoHora(t.time!)}' : ''}'
                    ' · No completada',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.rojoTexto,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilaAdaptable(
                    children: [
                      FilledButton.icon(
                        key: Key('tarea_anterior_hecha_${t.title}'),
                        onPressed: () => onMarcarHecha(t),
                        icon: const Icon(Icons.check_rounded, size: 22),
                        label: const NoSplitText(
                          'Ya la hice',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: kVerdeBoton,
                          foregroundColor: Colors.white,
                          minimumSize: Size(0, minAlto),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => onPasarAHoy(t),
                        icon: const Icon(Icons.today_rounded, size: 22),
                        label: const NoSplitText(
                          'Pasar a hoy',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.azulTexto,
                          foregroundColor: Colors.white,
                          minimumSize: Size(0, minAlto),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onOcultar(t),
                        icon: const Icon(Icons.visibility_off_rounded, size: 22),
                        label: const NoSplitText(
                          'Ocultar',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.texto,
                          side: BorderSide(color: p.secundario, width: 1.5),
                          minimumSize: Size(0, minAlto),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (onOcultarTodas != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('tarea_anterior_ocultar_todas'),
              onPressed: onOcultarTodas,
              icon: const Icon(Icons.done_all_rounded, size: 20),
              label: const NoSplitText(
                'Ocultar todas',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, minAlto),
                foregroundColor: p.texto,
                side: BorderSide(color: p.secundario, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HojaAgregar extends StatelessWidget {
  const _HojaAgregar();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloHoja('¿Qué quieres agregar?'),
        const SizedBox(height: 16),
        BotonArmonioso(
          texto: 'Una tarea',
          icono: Icons.check_circle_outline_rounded,
          color: const Color(0xFF1D4ED8),
          variante: VarianteBoton.primario,
          alTocar: () => Navigator.of(context).pop('tarea'),
        ),
        const SizedBox(height: 12),
        BotonArmonioso(
          texto: 'Una rutina',
          icono: Icons.event_repeat_rounded,
          color: AppTokens.morado,
          variante: VarianteBoton.primario,
          alTocar: () => Navigator.of(context).pop('rutina'),
        ),
      ],
    );
  }
}
