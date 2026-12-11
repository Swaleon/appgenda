import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'workout.dart';

// ───────────────────────── Tiempos, distancias y ritmos ─────────────────────────

/// "30" → 30 min; "29:45" → 29 min 45 s; "1:05:30" → 1 h 5 min 30 s; "12,5" → 12 min 30 s.
/// Devuelve segundos (null si no se entiende).
int? parseDuration(String text) {
  final t = text.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  if (t.contains(':')) {
    final parts = t.split(':').map((p) => int.tryParse(p.trim())).toList();
    if (parts.any((p) => p == null || p < 0)) return null;
    final secs = parts.length == 2
        ? parts[0]! * 60 + parts[1]!
        : parts.length == 3
            ? parts[0]! * 3600 + parts[1]! * 60 + parts[2]!
            : null;
    return secs == null || secs <= 0 ? null : secs;
  }
  final v = double.tryParse(t);
  if (v == null || v <= 0) return null;
  return (v * 60).round();
}

/// 1785 → "29:45"; 3930 → "1:05:30".
String fmtDuration(int secs) {
  final h = secs ~/ 3600, m = (secs % 3600) ~/ 60, s = secs % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// Ritmo en min/km: "5:12 /km".
String fmtPace(int secsPerKm) => '${fmtDuration(secsPerKm)} /km';

/// "400 m" o "2,5 km".
String fmtDistance(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${fmtNum(km).replaceAll('.', ',')} km';

/// "400" → 0,4 km si [meters]; "2,5" → 2,5 km.
double? parseDistance(String text, {bool meters = false}) {
  final v = double.tryParse(text.trim().replaceAll(',', '.'));
  if (v == null || v <= 0) return null;
  return meters ? v / 1000 : v;
}

/// Ritmo medio y velocidad de unas series (solo las que tienen tiempo y distancia).
({int? pace, double? kmh, double km, int secs}) cardioTotals(Iterable<SetLog> sets) {
  var km = 0.0, secs = 0, kmT = 0.0, secsT = 0;
  for (final s in sets) {
    km += s.km ?? 0;
    secs += s.seconds ?? 0;
    if ((s.km ?? 0) > 0 && (s.seconds ?? 0) > 0) {
      kmT += s.km!;
      secsT += s.seconds!;
    }
  }
  if (kmT <= 0 || secsT <= 0) return (pace: null, kmh: null, km: km, secs: secs);
  return (pace: (secsT / kmT).round(), kmh: kmT / (secsT / 3600), km: km, secs: secs);
}

/// Resumen de una sesión de cardio: "Continua · 32:10 · 6 km · 5:22 /km" o
/// "Series 8 × 400 m · descanso 1:30 · ritmo medio 4:05 /km".
String cardioSummary(ExerciseLog ex, {bool onlyDone = true}) {
  final sets = onlyDone ? ex.sets.where((s) => s.done).toList() : ex.sets;
  if (sets.isEmpty) return '';
  final t = cardioTotals(sets);
  if (!ex.isIntervals) {
    return [
      if (t.secs > 0) fmtDuration(t.secs),
      if (t.km > 0) fmtDistance(t.km),
      if (t.pace != null) fmtPace(t.pace!),
    ].join(' · ');
  }
  final first = sets.first;
  final rep = ex.cardioMode == 'dist' && (first.km ?? 0) > 0
      ? fmtDistance(first.km!)
      : (first.seconds ?? 0) > 0
          ? fmtDuration(first.seconds!)
          : 'serie';
  return [
    '${sets.length} × $rep',
    if (ex.rest > 0) 'descanso ${fmtDuration(ex.rest)}',
    if (t.pace != null) 'ritmo medio ${fmtPace(t.pace!)}',
  ].join(' · ');
}

/// Resumen de un plan de cardio.
String cardioPlanSummary(PlanItem p) {
  if (p.sets <= 1) {
    return [
      'Continua',
      if ((p.seconds ?? 0) > 0) fmtDuration(p.seconds!),
      if ((p.km ?? 0) > 0) fmtDistance(p.km!),
    ].join(' · ');
  }
  final rep = (p.km ?? 0) > 0 ? fmtDistance(p.km!) : fmtDuration(p.seconds ?? 60);
  return 'Series ${p.sets} × $rep · descanso ${fmtDuration(p.rest)}';
}

/// Crea las series de una sesión de cardio a partir del plan (o una sola si es continua).
ExerciseLog cardioFromPlan(String exId, PlanItem? plan, List<SetLog>? last) {
  if (plan != null && plan.sets > 1) {
    final byDist = (plan.km ?? 0) > 0;
    return ExerciseLog(exId,
        rest: plan.rest,
        cardioMode: byDist ? 'dist' : 'time',
        sets: [
          for (var i = 0; i < plan.sets; i++)
            SetLog(km: byDist ? plan.km : null, seconds: byDist ? null : plan.seconds),
        ]);
  }
  final prev = last == null || last.isEmpty ? null : last.first;
  return ExerciseLog(exId,
      rest: 0, sets: [SetLog(seconds: plan?.seconds ?? prev?.seconds, km: plan?.km ?? prev?.km)]);
}

// ───────────────────────── Tarjeta de cardio en la sesión ─────────────────────────

/// Registro de cardio con dos modos: carrera continua (tiempo y distancia, con ritmo)
/// o series (p. ej. 8 × 400 m con 1:30 de descanso, cada una con su tiempo).
class CardioPanel extends StatefulWidget {
  final ExerciseLog ex;
  final ValueChanged<bool> onSetDone; // al marcar una serie (empieza el descanso)
  final VoidCallback onChanged;
  const CardioPanel({super.key, required this.ex, required this.onSetDone, required this.onChanged});
  @override
  State<CardioPanel> createState() => _CardioPanelState();
}

class _CardioPanelState extends State<CardioPanel> {
  ExerciseLog get ex => widget.ex;
  // creador de series
  int _n = 6;
  bool _byDist = true;
  final _rep = TextEditingController(text: '400');
  final _rest = TextEditingController(text: '1:30');

  @override
  void dispose() {
    _rep.dispose();
    _rest.dispose();
    super.dispose();
  }

  void _setMode(bool intervals) {
    setState(() {
      if (intervals) {
        ex.cardioMode = _byDist ? 'dist' : 'time';
        ex.sets.clear(); // se crean con el asistente
      } else {
        final t = cardioTotals(ex.sets);
        ex
          ..cardioMode = ''
          ..rest = 0
          ..sets
              .replaceRange(0, ex.sets.length, [SetLog(seconds: t.secs > 0 ? t.secs : null, km: t.km > 0 ? t.km : null)]);
      }
    });
    widget.onChanged();
  }

  void _create() {
    final v = _byDist ? parseDistance(_rep.text, meters: true) : parseDuration(_rep.text);
    if (v == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_byDist ? 'Indica los metros de cada serie (p. ej. 400)' : 'Indica el tiempo de cada serie (p. ej. 3 o 2:30)')));
      return;
    }
    setState(() {
      ex
        ..cardioMode = _byDist ? 'dist' : 'time'
        ..rest = parseDuration(_rest.text) ?? 0
        ..sets.clear();
      for (var i = 0; i < _n; i++) {
        ex.sets.add(SetLog(km: _byDist ? v as double : null, seconds: _byDist ? null : v as int));
      }
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (ex.sets.isEmpty && !ex.isIntervals) ex.sets.add(SetLog());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.trending_flat), label: Text('Continua')),
            ButtonSegment(value: true, icon: Icon(Icons.repeat), label: Text('Series')),
          ],
          selected: {ex.isIntervals},
          onSelectionChanged: (v) => _setMode(v.first),
        ),
      ),
      const SizedBox(height: 8),
      if (!ex.isIntervals)
        _ContinuousRow(set: ex.sets.first, onDone: widget.onSetDone, onChanged: () {
          setState(() {});
          widget.onChanged();
        })
      else if (ex.sets.isEmpty)
        _builder(cs)
      else
        ..._intervals(cs),
    ]);
  }

  Widget _builder(ColorScheme cs) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('¿Cómo son tus series?', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Row(children: [
          const Expanded(child: Text('Número de series')),
          IconButton.filledTonal(
              onPressed: _n > 1 ? () => setState(() => _n--) : null, icon: const Icon(Icons.remove)),
          SizedBox(width: 40, child: Text('$_n', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge)),
          IconButton.filledTonal(
              onPressed: _n < 40 ? () => setState(() => _n++) : null, icon: const Icon(Icons.add)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(
            label: const Text('Por distancia'),
            selected: _byDist,
            onSelected: (_) => setState(() {
              _byDist = true;
              _rep.text = '400';
            }),
          ),
          ChoiceChip(
            label: const Text('Por tiempo'),
            selected: !_byDist,
            onSelected: (_) => setState(() {
              _byDist = false;
              _rep.text = '1:00';
            }),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _rep,
              keyboardType: TextInputType.text,
              decoration: InputDecoration(
                labelText: _byDist ? 'Cada serie' : 'Cada serie (m:ss)',
                suffixText: _byDist ? 'm' : null,
                helperText: _byDist ? '400, 1000…' : '1:00, 3, 2:30…',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _rest,
              decoration: const InputDecoration(labelText: 'Descanso (m:ss)', helperText: '1:30, 2, 0:45…'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _create, icon: const Icon(Icons.check), label: Text('Crear $_n series')),
      ]);

  List<Widget> _intervals(ColorScheme cs) {
    final byDist = ex.cardioMode == 'dist';
    final done = ex.sets.where((s) => s.done).toList();
    final t = cardioTotals(done);
    return [
      Row(children: [
        const SizedBox(width: 30, child: Text('#', style: TextStyle(fontSize: 10))),
        Expanded(child: Text(byDist ? 'DISTANCIA' : 'TIEMPO', style: const TextStyle(fontSize: 10))),
        Expanded(child: Text(byDist ? 'TU TIEMPO (m:ss)' : 'DISTANCIA (km, opcional)', style: const TextStyle(fontSize: 10))),
        const SizedBox(width: 44),
      ]),
      for (var i = 0; i < ex.sets.length; i++)
        _IntervalRow(
          key: ObjectKey(ex.sets[i]),
          index: i,
          set: ex.sets[i],
          byDist: byDist,
          onDone: (d) {
            setState(() {});
            widget.onSetDone(d);
          },
          onChanged: () => setState(() {}),
        ),
      Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        TextButton.icon(
          onPressed: () {
            final last = ex.sets.last;
            setState(() => ex.sets.add(SetLog(km: byDist ? last.km : null, seconds: byDist ? null : last.seconds)));
            widget.onChanged();
          },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Otra serie'),
        ),
        if (ex.sets.length > 1)
          TextButton.icon(
            onPressed: () {
              setState(() => ex.sets.removeLast());
              widget.onChanged();
            },
            icon: const Icon(Icons.remove, size: 18),
            label: const Text('Quitar la última'),
          ),
        TextButton.icon(
          onPressed: () {
            setState(() => ex.sets.clear());
            widget.onChanged();
          },
          icon: const Icon(Icons.restart_alt, size: 18),
          label: const Text('Rehacer'),
        ),
      ]),
      Text(
        [
          'Descanso entre series: ${ex.rest > 0 ? fmtDuration(ex.rest) : 'sin descanso'}',
          if (done.isNotEmpty) '${done.length} de ${ex.sets.length} hechas',
          if (t.km > 0) fmtDistance(t.km),
          if (t.pace != null) 'ritmo medio ${fmtPace(t.pace!)}',
        ].join(' · '),
        style: TextStyle(fontSize: 11, color: cs.outline),
      ),
    ];
  }
}

InputDecoration _dec(String hint) => InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
    );

class _ContinuousRow extends StatefulWidget {
  final SetLog set;
  final ValueChanged<bool> onDone;
  final VoidCallback onChanged;
  const _ContinuousRow({required this.set, required this.onDone, required this.onChanged});
  @override
  State<_ContinuousRow> createState() => _ContinuousRowState();
}

class _ContinuousRowState extends State<_ContinuousRow> {
  SetLog get s => widget.set;
  late final _time = TextEditingController(text: s.seconds == null ? '' : fmtDuration(s.seconds!));
  late final _km = TextEditingController(text: s.km == null ? '' : fmtNum(s.km!).replaceAll('.', ','));

  @override
  void dispose() {
    _time.dispose();
    _km.dispose();
    super.dispose();
  }

  void _read() {
    s.seconds = parseDuration(_time.text);
    s.km = parseDistance(_km.text);
    setState(() {});
    widget.onChanged();
  }

  void _toggle() {
    _read();
    if (!s.done && s.seconds == null && s.km == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Indica el tiempo o la distancia')));
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => s.done = !s.done);
    widget.onDone(s.done);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = cardioTotals([s]);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: s.done ? cs.primaryContainer.withValues(alpha: .35) : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _time,
              enabled: !s.done,
              onChanged: (_) => _read(),
              decoration: _dec('').copyWith(labelText: 'Tiempo', helperText: '30 o 29:45'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _km,
              enabled: !s.done,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              onChanged: (_) => _read(),
              decoration: _dec('').copyWith(labelText: 'Distancia', suffixText: 'km', helperText: 'opcional'),
            ),
          ),
          IconButton(
            tooltip: s.done ? 'Desmarcar' : 'Hecho',
            onPressed: _toggle,
            icon: Icon(s.done ? Icons.check_circle : Icons.check_circle_outline,
                color: s.done ? cs.primary : cs.outline, size: 30),
          ),
        ]),
        if (t.pace != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Ritmo ${fmtPace(t.pace!)} · ${t.kmh!.toStringAsFixed(1).replaceAll('.', ',')} km/h',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
            ),
          ),
      ]),
    );
  }
}

class _IntervalRow extends StatefulWidget {
  final int index;
  final SetLog set;
  final bool byDist;
  final ValueChanged<bool> onDone;
  final VoidCallback onChanged;
  const _IntervalRow(
      {super.key, required this.index, required this.set, required this.byDist, required this.onDone, required this.onChanged});
  @override
  State<_IntervalRow> createState() => _IntervalRowState();
}

class _IntervalRowState extends State<_IntervalRow> {
  SetLog get s => widget.set;
  late final _c = TextEditingController(
      text: widget.byDist
          ? (s.seconds == null ? '' : fmtDuration(s.seconds!))
          : (s.km == null ? '' : fmtNum(s.km!).replaceAll('.', ',')));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _read() {
    if (widget.byDist) {
      s.seconds = parseDuration(_c.text.contains(':') ? _c.text : (_c.text.isEmpty ? '' : '0:${_c.text}'));
    } else {
      s.km = parseDistance(_c.text);
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final target = widget.byDist ? fmtDistance(s.km ?? 0) : fmtDuration(s.seconds ?? 0);
    final t = cardioTotals([s]);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      color: s.done ? cs.primaryContainer.withValues(alpha: .35) : null,
      child: Row(children: [
        SizedBox(width: 30, child: Text('${widget.index + 1}', style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(target),
            if (t.pace != null) Text(fmtPace(t.pace!), style: TextStyle(fontSize: 11, color: cs.primary)),
          ]),
        ),
        Expanded(
          child: TextField(
            controller: _c,
            enabled: !s.done,
            onChanged: (_) => _read(),
            keyboardType: TextInputType.text,
            decoration: _dec(widget.byDist ? '1:35' : 'km'),
          ),
        ),
        SizedBox(
          width: 44,
          child: IconButton(
            tooltip: s.done ? 'Desmarcar' : 'Serie hecha',
            onPressed: () {
              _read();
              HapticFeedback.lightImpact();
              setState(() => s.done = !s.done);
              widget.onDone(s.done);
            },
            icon: Icon(s.done ? Icons.check_circle : Icons.check_circle_outline,
                color: s.done ? cs.primary : cs.outline),
          ),
        ),
      ]),
    );
  }
}

// ───────────────────────── Plan de cardio (al diseñar o programar) ─────────────────────────

/// Hoja para ajustar un ejercicio de cardio del plan: continua o por series.
Future<bool> editCardioPlan(BuildContext context, PlanItem p, String name) async {
  var intervals = p.sets > 1;
  var byDist = (p.km ?? 0) > 0 || p.seconds == null;
  var n = p.sets > 1 ? p.sets : 6;
  final dur = TextEditingController(text: !intervals && p.seconds != null ? fmtDuration(p.seconds!) : '');
  final km = TextEditingController(text: !intervals && p.km != null ? fmtNum(p.km!).replaceAll('.', ',') : '');
  final rep = TextEditingController(
      text: intervals
          ? ((p.km ?? 0) > 0 ? '${(p.km! * 1000).round()}' : fmtDuration(p.seconds ?? 60))
          : '400');
  final rest = TextEditingController(text: fmtDuration(intervals ? p.rest : 90));
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: Theme.of(c).textTheme.titleLarge),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.trending_flat), label: Text('Continua')),
                  ButtonSegment(value: true, icon: Icon(Icons.repeat), label: Text('Series')),
                ],
                selected: {intervals},
                onSelectionChanged: (v) => setS(() => intervals = v.first),
              ),
            ),
            const SizedBox(height: 12),
            if (!intervals) ...[
              TextField(
                controller: dur,
                decoration: const InputDecoration(labelText: 'Duración', helperText: '30 (minutos) o 29:45'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: km,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Distancia (opcional)', suffixText: 'km'),
              ),
            ] else ...[
              Row(children: [
                const Expanded(child: Text('Número de series')),
                IconButton.filledTonal(onPressed: n > 2 ? () => setS(() => n--) : null, icon: const Icon(Icons.remove)),
                SizedBox(width: 40, child: Text('$n', textAlign: TextAlign.center, style: Theme.of(c).textTheme.titleLarge)),
                IconButton.filledTonal(onPressed: n < 40 ? () => setS(() => n++) : null, icon: const Icon(Icons.add)),
              ]),
              Wrap(spacing: 8, children: [
                ChoiceChip(
                    label: const Text('Por distancia'),
                    selected: byDist,
                    onSelected: (_) => setS(() {
                          byDist = true;
                          rep.text = '400';
                        })),
                ChoiceChip(
                    label: const Text('Por tiempo'),
                    selected: !byDist,
                    onSelected: (_) => setS(() {
                          byDist = false;
                          rep.text = '1:00';
                        })),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: rep,
                    decoration: InputDecoration(
                        labelText: byDist ? 'Cada serie' : 'Cada serie (m:ss)', suffixText: byDist ? 'm' : null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(controller: rest, decoration: const InputDecoration(labelText: 'Descanso (m:ss)')),
                ),
              ]),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Listo')),
            ),
          ]),
        ),
      ),
    ),
  );
  if (ok == true) {
    if (!intervals) {
      p
        ..sets = 1
        ..seconds = parseDuration(dur.text)
        ..km = parseDistance(km.text)
        ..rest = 0;
    } else {
      p
        ..sets = n
        ..rest = parseDuration(rest.text) ?? 90
        ..km = byDist ? parseDistance(rep.text, meters: true) : null
        ..seconds = byDist ? null : parseDuration(rep.text);
    }
  }
  for (final c in [dur, km, rep, rest]) {
    c.dispose();
  }
  return ok == true;
}
