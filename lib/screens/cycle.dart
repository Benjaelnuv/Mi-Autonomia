import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/state.dart';
import '../core/theme.dart';
import '../shared/base/base.dart';

/// Calendario del ciclo menstrual inspirado en Flo.
///
/// La persona solo anota UNA vez el inicio del ciclo (con el
/// botón grande o tocando el día en el calendario). La app marca los días de
/// menstrual y calcula la próxima fecha, que aparece marcada con un
/// círculo punteado. Sin píldoras ni términos difíciles.
///
/// Información sensible: la app completa se protege con PIN / cara.
class PantallaCiclo extends StatefulWidget {
  const PantallaCiclo({super.key});

  @override
  State<PantallaCiclo> createState() => _EstadoPantallaCiclo();
}

String _fecha(DateTime d) => '${d.day} de ${monthNames[d.month - 1]}';

String _dias(int n) => n == 1 ? '1 día' : '$n días';

class _EstadoPantallaCiclo extends State<PantallaCiclo> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  bool _esFuturo(DateTime d) =>
      CicloMenstrual.soloFecha(d)
          .isAfter(CicloMenstrual.soloFecha(DateTime.now()));

  /// Anotar (o borrar) el inicio del ciclo en [fecha].
  Future<void> _tocarDia(DateTime fecha, {bool desdeBoton = false}) async {
    if (_esFuturo(fecha)) {
      showNotice(
        'Solo puedes anotar hoy o días que ya pasaron.',
        color: kBlue,
        icon: Icons.info_outline,
      );
      return;
    }

    final inicio = appState.cycle.inicioQueIncluye(fecha);
    if (inicio != null) {
      // Tocó un día ya marcado: se ofrece borrar ese registro.
      final borrar = await confirm(
        context,
        '¿Borrar el registro del ciclo que empezó el ${_fecha(inicio)}?',
      );
      if (!borrar) return;
      appState.removePeriodStart(inicio);
      showNotice('Listo, la borré.', color: kBlue, icon: Icons.delete_outline);
      return;
    }

    final cercana = appState.periodStartNear(fecha);
    final pregunta = cercana != null
        ? '¿Cambiar el inicio de tu ciclo del ${_fecha(cercana)} al ${_fecha(fecha)}?'
        : desdeBoton
        ? '¿Hoy comenzó tu ciclo menstrual?'
        : '¿Tu ciclo menstrual comenzó el ${_fecha(fecha)}?';
    if (!mounted || !await confirm(context, pregunta)) return;

    appState.registerPeriodStart(fecha);
    final proxima = appState.cycle.proximoInicio;
    showNotice(
      proxima == null
          ? '¡Anotado! 💗'
          : '¡Anotado! 💗 Tu próxima fecha podría ser cerca del '
                '${_fecha(proxima)}.',
      color: kRed,
      icon: Icons.water_drop,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ciclo menstrual'),
        backgroundColor: kRed,
        foregroundColor: Colors.white,
      ),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final ciclo = appState.cycle;
          final hoy = DateTime.now();
          final hoyConRegla = ciclo.esDiaDeRegla(hoy);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            children: [
              _CirculoEstado(ciclo: ciclo, hoy: hoy),
              const SizedBox(height: 20),
              if (hoyConRegla)
                const _AvisoAnotado()
              else
                BotonGrande(
                  label: 'Hoy comenzó mi ciclo',
                  icon: Icons.water_drop,
                  color: kRed,
                  onPressed: () => _tocarDia(hoy, desdeBoton: true),
                ),
              const SizedBox(height: 16),
              _CalendarioRegla(
                month: _month,
                ciclo: ciclo,
                hoy: hoy,
                onShift: _shift,
                onTapDay: _tocarDia,
              ),
              const SizedBox(height: 14),
              _TarjetaDuracion(ciclo: ciclo),
              if (ciclo.inicios.isNotEmpty) ...[
                const SizedBox(height: 14),
                _Historial(
                  ciclo: ciclo,
                  onDelete: (inicio) async {
                    if (await confirm(
                      context,
                      '¿Borrar el registro del ciclo del ${_fecha(inicio)}?',
                    )) {
                      appState.removePeriodStart(inicio);
                    }
                  },
                ),
              ],
              const SizedBox(height: 14),
              const _NotaCalculo(),
              const SizedBox(height: 12),
              const NotaPrivacidad(),
            ],
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------ Círculo

class _CirculoEstado extends StatelessWidget {
  const _CirculoEstado({required this.ciclo, required this.hoy});
  final CicloMenstrual ciclo;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final estado = ciclo.estado(hoy);
    final (arriba, grande, abajo, lleno) = switch (estado) {
      SinDatos() => (
        'Cuando te llegue',
        'Anota el inicio de tu ciclo',
        'Toca el botón rojo 👇',
        false,
      ),
      EnRegla(:final dia) => (
        'Estás en tu ciclo menstrual',
        'Día $dia',
        'Cámbiate seguido y descansa 💗',
        true,
      ),
      CercaDeOvulacion(:final dias) => (
        'Aproximación a la ovulación',
        'En ${_dias(dias)}',
        'Tu cuerpo se prepara con energía 🌱',
        false,
      ),
      EnOvulacion() => (
        'Etapa de ovulación',
        'Días fértiles',
        'Es normal sentir más energía y vitalidad 🌸',
        true,
      ),
      Faltan(:final dias, :final fecha) => (
        'Tu próximo ciclo llega en',
        _dias(dias),
        dias <= 3
            ? 'Lleva toallitas en tu mochila 🎒'
            : 'Cerca del ${_fecha(fecha)}',
        false,
      ),
      LlegaHoy() => (
        'Tu ciclo menstrual',
        'Puede llegar hoy',
        'Lleva toallitas en tu mochila 🎒',
        false,
      ),
      Atrasada(:final dias) => (
        'Tu ciclo menstrual viene',
        '${_dias(dias)} tarde',
        'Si te preocupa, consulta en tu centro de salud o con alguien que tú elijas',
        false,
      ),
    };
    final esOvulacion = estado is EnOvulacion || estado is CercaDeOvulacion;
    final colorBase = esOvulacion ? const Color(0xFF9333EA) : kRed;
    final texto = lleno ? Colors.white : colorBase;

    return Center(
      child: Semantics(
        label: '$arriba $grande. $abajo',
        child: AnimatedContainer(
          duration: appState.accessibilityReduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
          constraints: const BoxConstraints(
            minWidth: 240,
            minHeight: 240,
            maxWidth: 320,
          ),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(140),
            color: lleno ? colorBase : colorBase.withValues(alpha: 0.12),
            border: Border.all(color: colorBase, width: lleno ? 0 : 8),
            boxShadow: [
              BoxShadow(
                color: colorBase.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              NoSplitText(
                arriba,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: texto,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  grande,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    color: texto,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              NoSplitText(
                abajo,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: texto),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvisoAnotado extends StatelessWidget {
  const _AvisoAnotado();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: kGreen.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Row(
      children: [
        Icon(Icons.check_circle, color: kGreen, size: 34),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'El inicio de tu ciclo ya está anotado. No tienes que hacer nada más.',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------- Calendario

class _CalendarioRegla extends StatelessWidget {
  const _CalendarioRegla({
    required this.month,
    required this.ciclo,
    required this.hoy,
    required this.onShift,
    required this.onTapDay,
  });

  final DateTime month;
  final CicloMenstrual ciclo;
  final DateTime hoy;
  final void Function(int delta) onShift;
  final void Function(DateTime day) onTapDay;

  @override
  Widget build(BuildContext context) {
    final lead = DateTime(month.year, month.month, 1).weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor(context),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => onShift(-1),
                iconSize: 32,
                tooltip: 'Mes anterior',
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: NoSplitText(
                  '${monthNames[month.month - 1]} ${month.year}'.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => onShift(1),
                iconSize: 32,
                tooltip: 'Mes siguiente',
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Row(
            children: [
              for (final l in weekdayLetters)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < lead; i++) const SizedBox(),
              for (var d = 1; d <= days; d++)
                _CeldaDia(
                  date: DateTime(month.year, month.month, d),
                  regla: ciclo.esDiaDeRegla(
                    DateTime(month.year, month.month, d),
                  ),
                  prevista: ciclo.esDiaPrevisto(
                    DateTime(month.year, month.month, d),
                    hoy: hoy,
                  ),
                  today:
                      month.year == hoy.year &&
                      month.month == hoy.month &&
                      d == hoy.day,
                  onTap: onTapDay,
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 8,
            children: [
              _Leyenda(tipo: _TipoLeyenda.regla, texto: 'Ciclo menstrual'),
              _Leyenda(tipo: _TipoLeyenda.prevista, texto: 'Puede llegar'),
              _Leyenda(tipo: _TipoLeyenda.hoy, texto: 'Hoy'),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Toca un día para anotar o borrar el inicio de tu ciclo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _CeldaDia extends StatelessWidget {
  const _CeldaDia({
    required this.date,
    required this.regla,
    required this.prevista,
    required this.today,
    required this.onTap,
  });

  final DateTime date;
  final bool regla;
  final bool prevista;
  final bool today;
  final void Function(DateTime day) onTap;

  @override
  Widget build(BuildContext context) {
    final etiqueta = [
      _fecha(date),
      if (today) 'hoy',
      if (regla) 'con regla',
      if (prevista) 'la regla puede llegar',
    ].join(', ');
    return Semantics(
      button: true,
      label: etiqueta,
      child: GestureDetector(
        onTap: () => onTap(date),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: today ? Border.all(color: kBlue, width: 3) : null,
          ),
          padding: EdgeInsets.all(today ? 2 : 0),
          child: CustomPaint(
            painter: prevista ? const _AnilloPunteado(kRed) : null,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: regla
                    ? kRed
                    : prevista
                    ? kRed.withValues(alpha: 0.12)
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: regla
                          ? Colors.white
                          : prevista
                          ? kRed
                          : contentColor(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Círculo punteado para los días en que la regla PUEDE llegar (como Flo).
class _AnilloPunteado extends CustomPainter {
  const _AnilloPunteado(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - 1.5,
    );
    const segmentos = 12;
    const paso = 2 * math.pi / segmentos;
    for (var i = 0; i < segmentos; i++) {
      canvas.drawArc(rect, i * paso, paso * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_AnilloPunteado oldDelegate) => oldDelegate.color != color;
}

enum _TipoLeyenda { regla, prevista, hoy }

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.tipo, required this.texto});
  final _TipoLeyenda tipo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final muestra = switch (tipo) {
      _TipoLeyenda.regla => const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: kRed),
      ),
      _TipoLeyenda.prevista => const CustomPaint(
        painter: _AnilloPunteado(kRed),
      ),
      _TipoLeyenda.hoy => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: kBlue, width: 3),
        ),
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 22, height: 22, child: muestra),
        const SizedBox(width: 6),
        Text(
          texto,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Duración

class _TarjetaDuracion extends StatelessWidget {
  const _TarjetaDuracion({required this.ciclo});
  final CicloMenstrual ciclo;

  @override
  Widget build(BuildContext context) {
    final pocasReglas = ciclo.inicios.length < 2;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor(context),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.autorenew, color: kRed, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Tu ciclo vuelve cada ${_dias(ciclo.duracionCiclo)}',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (pocasReglas)
            const Padding(
              padding: EdgeInsets.only(left: 44, top: 4),
              child: Text(
                'Es un cálculo inicial. Mejora cada vez que anotas tu ciclo.',
                style: TextStyle(fontSize: 16),
              ),
            ),
          const Divider(height: 26),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.water_drop, color: kRed, size: 32),
                  SizedBox(width: 12),
                  Flexible(
                    child: NoSplitText(
                      'Duración de mi ciclo',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Menos días',
                    onPressed: appState.periodLength > 2
                        ? () =>
                              appState.setPeriodLength(appState.periodLength - 1)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: NoSplitText(
                      _dias(appState.periodLength),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Más días',
                    onPressed: appState.periodLength < 10
                        ? () =>
                              appState.setPeriodLength(appState.periodLength + 1)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Historial

class _Historial extends StatelessWidget {
  const _Historial({required this.ciclo, required this.onDelete});
  final CicloMenstrual ciclo;
  final void Function(DateTime inicio) onDelete;

  @override
  Widget build(BuildContext context) {
    final inicios = ciclo.inicios;
    final desde = math.max(0, inicios.length - 6);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
      decoration: BoxDecoration(
        color: surfaceColor(context),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Mis ciclos anotados',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          for (var i = inicios.length - 1; i >= desde; i--)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.water_drop, color: kRed, size: 30),
              title: Text(
                'Empezó el ${_fecha(inicios[i])}',
                style: const TextStyle(fontSize: 18),
              ),
              subtitle: i == 0
                  ? null
                  : Text(
                      'Llegó ${_dias(CicloMenstrual.diasEntre(inicios[i - 1], inicios[i]))} '
                      'después de la anterior',
                      style: const TextStyle(fontSize: 16),
                    ),
              trailing: IconButton(
                tooltip: 'Borrar',
                icon: const Icon(Icons.delete_outline, color: kRed),
                onPressed: () => onDelete(inicios[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotaCalculo extends StatelessWidget {
  const _NotaCalculo();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kYellow.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Row(
      children: [
        Icon(Icons.lightbulb_outline, color: kInk),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Es un cálculo aproximado: cada cuerpo es distinto. Si tienes '
            'dudas o dolor, conversa con tu médico o equipo de salud.',
            style: TextStyle(fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
