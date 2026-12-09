part of 'calendar.dart';

class _EntradaFlujoCalendario {
  const _EntradaFlujoCalendario({
    required this.inicioMin,
    required this.finMin,
    required this.widget,
  });

  final int? inicioMin;
  final int? finMin;
  final Widget widget;
}

class _TarjetaEventoGlobal extends StatelessWidget {
  const _TarjetaEventoGlobal({required this.event});

  final EventoGlobalModel event;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.red.shade300, width: 2),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const Icon(Icons.celebration, color: Colors.red, size: 36),
        title: Text(
          event.titulo,
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          event.tipo == 'feriado' ? 'Feriado Oficial en Chile' : event.tipo,
          style: const TextStyle(color: Color(0xFF475569), fontSize: 16),
        ),
      ),
    );
  }
}

class _TarjetaEventoCumpleanos extends StatelessWidget {
  const _TarjetaEventoCumpleanos({
    required this.nombre,
    required this.nacimiento,
    required this.fechaSeleccionada,
    required this.esHoy,
    required this.onCelebrar,
  });

  final String? nombre;
  final DateTime nacimiento;
  final DateTime fechaSeleccionada;
  final bool esHoy;
  final VoidCallback onCelebrar;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final edad = edadEnFecha(nacimiento, fechaSeleccionada);
    final titulo = tituloCumpleanos(nombre: nombre, esHoy: esHoy);
    final mensaje = mensajeCumpleanosMotivacional(
      nombre: nombre,
      edad: edad,
      esHoy: esHoy,
    );
    final textoVoz = mensajeVozCumpleanos(
      nombre: nombre,
      edad: edad,
      esHoy: esHoy,
    );

    return Card(
      key: const Key('calendario_tarjeta_cumpleanos'),
      color: isDark ? const Color(0xFF3B1328) : const Color(0xFFFDF2F8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kColorCumpleanos, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: kColorCumpleanos,
                  child: Icon(
                    Icons.cake_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NoSplitText(
                        titulo,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: contentColor(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      NoSplitText(
                        edad != null
                            ? (esHoy
                                  ? 'Celebras tus $edad años'
                                  : 'Cumples $edad años')
                            : 'Evento especial del año',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? const Color(0xFFF9A8D4)
                              : const Color(0xFF9D174D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NoSplitText(
              mensaje,
              style: TextStyle(
                fontSize: 16,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: contentColor(context),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('calendario_cumpleanos_celebrar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: kColorCumpleanos,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    onCelebrar();
                  },
                  icon: const Icon(Icons.celebration_rounded),
                  label: const Text(
                    'Abrir celebración',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('calendario_cumpleanos_escuchar'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    side: const BorderSide(color: kColorCumpleanos, width: 1.5),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    TtsService.instancia.hablar(textoVoz);
                  },
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text(
                    'Escuchar',
                    style: TextStyle(fontWeight: FontWeight.w800),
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

String _diasTurnoFijo(Set<int> weekdays) {
  final ordenados = weekdays.toList()..sort();
  if (ordenados.length == 5 &&
      ordenados.first == 1 &&
      ordenados.last == 5) {
    return 'Lun a Vie';
  }
  const cortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  return ordenados
      .where((d) => d >= 1 && d <= 7)
      .map((d) => cortos[d - 1])
      .join(', ');
}

String _capitalizar(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String _rangoHoras(BuildContext context, TimeOfDay? start, TimeOfDay? end) {
  if (start == null && end == null) return 'Horario flexible';
  if (end == null) return 'Desde las ${start!.format(context)}';
  if (start == null) return 'Hasta las ${end.format(context)}';
  return '${start.format(context)} a ${end.format(context)}';
}

String _resumenTurnoSemanal(BuildContext context, TurnoLaboral shift) {
  final ordenados = shift.weekdays.toList()..sort();
  if (ordenados.isEmpty) {
    return 'Horario semanal: elige tus días en Mi perfil';
  }
  if (!shift.tieneHorariosDistintos) {
    final primero = ordenados.first;
    return 'Horario semanal (${_diasTurnoFijo(shift.weekdays)}): '
        '${_rangoHoras(context, shift.inicioParaDia(primero), shift.finParaDia(primero))}';
  }
  const cortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  final tramos = [
    for (final d in ordenados)
      if (d >= 1 && d <= 7)
        '${cortos[d - 1]} '
            '${shift.inicioParaDia(d) != null ? HorarioTurnoHelper.formato24h(shift.inicioParaDia(d)!) : '?'}'
            '–'
            '${shift.finParaDia(d) != null ? HorarioTurnoHelper.formato24h(shift.finParaDia(d)!) : '?'}',
  ];
  return 'Horario semanal: ${tramos.join(' · ')}';
}

class _TarjetaTurno extends StatelessWidget {
  const _TarjetaTurno({required this.shift, required this.onDelete});
  final TurnoCalendario shift;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final esCubierto = shift.esTurnoCubierto;
    final colorBase = esCubierto ? const Color(0xFF0369A1) : kGreen;
    final detalle = [
      if (esCubierto) 'Turno cubierto en el trabajo',
      _rangoHoras(context, shift.start, shift.end),
      if (shift.place != null) shift.place!,
      switch (shift.origen) {
        OrigenDato.perfil => 'Horario semanal (Mi perfil)',
        OrigenDato.remoto => 'Solo este día · Base de datos',
        _ => 'Solo este día',
      },
    ].whereType<String>().join(' · ');
    return Card(
      color: colorBase.withValues(alpha: 0.14),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: colorBase,
          child: Icon(
            esCubierto ? Icons.swap_horiz_rounded : Icons.work,
            color: Colors.white,
          ),
        ),
        title: Text(
          shift.title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(detalle, style: const TextStyle(fontSize: 16)),
        trailing: IconButton(
          tooltip: shift.origen == OrigenDato.perfil
              ? 'Cambiar en Mi perfil'
              : 'Borrar turno',
          icon: Icon(
            shift.origen == OrigenDato.perfil
                ? Icons.info_outline
                : Icons.delete_outline,
            color: shift.origen == OrigenDato.perfil ? kBlue : kRed,
          ),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

/// Ícono de la barra: muestra si el calendario está conectado a la base de
/// datos. Al tocarlo se vuelve a sincronizar.
class _EstadoConexion extends StatelessWidget {
  const _EstadoConexion({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (appState.calendarSyncing) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
        ),
      );
    }
    final connected = appState.databaseConnected;
    final error = appState.calendarSyncError != null;
    return IconButton(
      tooltip: !connected
          ? 'Guardado en el teléfono'
          : error
          ? 'Sin conexión con la base de datos'
          : 'Conectado a la base de datos',
      icon: Icon(
        !connected
            ? Icons.smartphone
            : error
            ? Icons.cloud_off
            : Icons.cloud_done,
      ),
      onPressed: () {
        if (!connected) {
          showNotice(
            'Tus turnos y eventos se guardan en este teléfono.',
            color: kBlue,
            icon: Icons.smartphone,
          );
          return;
        }
        onRefresh();
      },
    );
  }
}

class _AvisoSinConexion extends StatelessWidget {
  const _AvisoSinConexion();

  @override
  Widget build(BuildContext context) => Card(
    color: kYellow.withValues(alpha: 0.22),
    child: const ListTile(
      leading: Icon(Icons.cloud_off, color: kInk, size: 30),
      title: Text(
        'Sin conexión',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        'Te muestro lo guardado en el teléfono. Desliza hacia abajo para '
        'intentar de nuevo.',
        style: TextStyle(fontSize: 16),
      ),
    ),
  );
}

class _Punto extends StatelessWidget {
  const _Punto({required this.color, this.size = 10});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _DialogoDuracion extends StatefulWidget {
  const _DialogoDuracion({this.inicial});
  final Duration? inicial;

  @override
  State<_DialogoDuracion> createState() => _EstadoDialogoDuracion();
}

class _EstadoDialogoDuracion extends State<_DialogoDuracion> {
  late final _hours = TextEditingController(
    text: '${widget.inicial?.inHours ?? 1}',
  );
  late final _minutes = TextEditingController(
    text: '${widget.inicial?.inMinutes.remainder(60) ?? 0}',
  );
  String? _error;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _accept() {
    final result = validarDuracion(_hours.text, _minutes.text);
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    Navigator.pop(context, result.duracion);
  }

  Widget _field(TextEditingController controller, String label) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(2),
    ],
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: BotonDictadoInput(
        controller: controller,
        soloNumeros: true,
        compacto: true,
        onDictado: (_) {
          if (_error != null) setState(() => _error = null);
        },
      ),
    ),
    onChanged: (_) {
      if (_error != null) setState(() => _error = null);
    },
    onSubmitted: (_) => _accept(),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Duración personalizada'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: _field(_hours, 'Horas (0 a 23)')),
            const SizedBox(width: 12),
            Expanded(child: _field(_minutes, 'Minutos (0 a 59)')),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: const TextStyle(color: kRed)),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      BotonArmonioso(
        texto: 'Usar duración',
        color: AppTokens.azul,
        variante: VarianteBoton.primario,
        expandir: false,
        compacto: true,
        enDialogo: true,
        alTocar: _accept,
      ),
    ],
  );
}

class _DiaCalendario extends StatelessWidget {
  const _DiaCalendario({
    required this.date,
    required this.selected,
    required this.today,
    required this.hasFixedShift,
    required this.hasShift,
    required this.hasCoveredShift,
    required this.hasEvent,
    this.isBirthday = false,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final bool today;
  final bool hasFixedShift;
  final bool hasShift;
  final bool hasCoveredShift;
  final bool hasEvent;
  final bool isBirthday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: [
      '${date.day} de ${monthNames[date.month - 1]}',
      if (today) 'hoy',
      if (isBirthday) 'tu cumpleaños',
      if (hasCoveredShift) 'tiene turno cubierto',
      if (hasShift) 'tiene turno único',
      if (hasFixedShift) 'tiene horario semanal',
      if (hasEvent) 'tiene evento',
    ].join(', '),
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected
              ? kBlue
              : (isBirthday
                    ? kColorCumpleanos.withValues(alpha: 0.16)
                    : (hasFixedShift ? kGreen.withValues(alpha: 0.13) : null)),
          border: today ? Border.all(color: kYellow, width: 3) : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : contentColor(context),
                  ),
                ),
              ),
            ),
            if (isBirthday)
              Positioned(
                top: 2,
                right: 2,
                child: Icon(
                  Icons.cake_rounded,
                  size: 11,
                  color: selected ? Colors.white : kColorCumpleanos,
                ),
              ),
            if (hasShift || hasCoveredShift || hasEvent || isBirthday)
              Positioned(
                bottom: 3,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasShift)
                      _Punto(color: selected ? Colors.white : kGreen, size: 6),
                    if (hasShift && (hasCoveredShift || hasEvent || isBirthday))
                      const SizedBox(width: 2),
                    if (hasCoveredShift)
                      _Punto(
                        color: selected
                            ? Colors.white
                            : const Color(0xFF0369A1),
                        size: 6,
                      ),
                    if (hasCoveredShift && (hasEvent || isBirthday))
                      const SizedBox(width: 2),
                    if (hasEvent)
                      _Punto(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.75)
                            : kRed,
                        size: 6,
                      ),
                    if (hasEvent && isBirthday) const SizedBox(width: 2),
                    if (isBirthday)
                      _Punto(
                        color: selected ? Colors.white : kColorCumpleanos,
                        size: 6,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
