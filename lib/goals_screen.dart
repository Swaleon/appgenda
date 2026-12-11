import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'analysis.dart';
import 'charts.dart';
import 'exercise_library.dart';
import 'models.dart' show dateOnly;
import 'store.dart';
import 'workout.dart';

String goalTitle(Store store, Goal g) {
  if (g.title.trim().isNotEmpty) return g.title.trim();
  switch (g.type) {
    case GoalType.sessionsPerWeek:
      return '${fmtNum(g.target)} sesiones por semana';
    case GoalType.minutesPerWeek:
      return '${fmtNum(g.target)} min por semana';
    case GoalType.exerciseMark:
      final d = store.exercise(g.exId ?? '');
      if (g.measure.isNotEmpty) {
        final v = Analysis.cardioText(g.measure, g.target);
        return switch (g.measure) {
          'km' => '${d.name}: $v en una sesión',
          'min' => '${d.name}: $v seguidos',
          'pace' => '${d.name}: ritmo de $v o menos',
          _ => '${d.name}: ${fmtNum(g.dist ?? 0)} km en $v o menos',
        };
      }
      return '${d.name}: ${fmtNum(g.target)} ${Analysis.markUnit(d)}';
    case GoalType.bodyWeight:
      return 'Llegar a ${fmtNum(g.target)} kg';
    case GoalType.cardioDistance:
      return 'Sumar ${fmtNum(g.target)} km de cardio';
  }
}

/// Lista de metas con su progreso. Se usa dentro de una pestaña.
class GoalsTab extends StatelessWidget {
  final Store store;
  const GoalsTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final a = Analysis(store);
        final list = store.goals.map(a.goalProgress).toList()
          ..sort((x, y) => (x.done ? 1 : 0) - (y.done ? 1 : 0));
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showGoalEditor(context, store),
            icon: const Icon(Icons.flag),
            label: const Text('Nueva meta'),
          ),
          body: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.flag_outlined, size: 56, color: cs.outline.withValues(alpha: .5)),
                      const SizedBox(height: 12),
                      Text('Ponte metas y mira cuánto te falta',
                          style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(
                          'Por ejemplo: entrenar 4 días a la semana, llegar a 100 kg en press de banca, bajar a 70 kg o correr 100 km.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: cs.outline)),
                    ]),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  children: [for (final p in list) GoalCard(store: store, p: p)],
                ),
        );
      },
    );
  }
}

class GoalCard extends StatelessWidget {
  final Store store;
  final GoalProgress p;
  final bool compact;
  const GoalCard({super.key, required this.store, required this.p, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = p.goal;
    final color = p.done ? cs.tertiary : cs.primary;
    final pct = (p.pct * 100).round();
    Widget chart;
    if (compact) {
      chart = const SizedBox.shrink();
    } else if (g.type == GoalType.sessionsPerWeek || g.type == GoalType.minutesPerWeek) {
      chart = Padding(
        padding: const EdgeInsets.only(top: 12),
        child: BarChart(bars: p.bars, goal: g.target, height: 120),
      );
    } else {
      chart = Padding(
        padding: const EdgeInsets.only(top: 12),
        child: LineChart(
          points: p.series,
          unit: p.unit,
          target: g.target,
          height: 150,
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      color: p.done ? cs.tertiaryContainer.withValues(alpha: .55) : cs.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: compact ? null : () => showGoalEditor(context, store, goal: g),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: p.pct,
                      strokeWidth: 6,
                      color: color,
                      backgroundColor: color.withValues(alpha: .18),
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  p.done
                      ? Icon(Icons.emoji_events, color: color)
                      : Text('$pct%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(goalTypeIcons[g.type], size: 16, color: cs.outline),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(goalTitle(store, g),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ]),
                  const SizedBox(height: 2),
                  Text(p.headline, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: p.pct,
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(6),
            ),
            if (p.detail.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(p.detail, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            if (g.deadline != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Fecha límite: ${DateFormat("d 'de' MMMM y", 'es').format(g.deadline!)}'
                  '${g.deadline!.isBefore(dateOnly(DateTime.now())) && !p.done ? ' (vencida)' : ''}',
                  style: TextStyle(fontSize: 12, color: cs.outline),
                ),
              ),
            chart,
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────── Crear / editar ─────────────────────────

Future<void> showGoalEditor(BuildContext context, Store store, {Goal? goal}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _GoalEditor(store: store, goal: goal),
  );
}

class _GoalEditor extends StatefulWidget {
  final Store store;
  final Goal? goal;
  const _GoalEditor({required this.store, this.goal});
  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  late GoalType _type = widget.goal?.type ?? GoalType.sessionsPerWeek;
  late final TextEditingController _target =
      TextEditingController(text: widget.goal == null ? '' : fmtNum(widget.goal!.target));
  late final TextEditingController _title = TextEditingController(text: widget.goal?.title ?? '');
  late final TextEditingController _current = TextEditingController(
      text: widget.store.weights.isEmpty ? '' : fmtNum(widget.store.weights.last.kg));
  String? _exId;
  DateTime? _deadline;
  late String _measure = widget.goal?.measure.isNotEmpty == true ? widget.goal!.measure : 'km';
  late final TextEditingController _dist =
      TextEditingController(text: widget.goal?.dist == null ? '5' : fmtNum(widget.goal!.dist!));

  Store get store => widget.store;

  bool get _cardioGoal =>
      _type == GoalType.exerciseMark && _exId != null && store.exercise(_exId!).isCardio;

  /// Lee el valor del objetivo según la medida: ritmo y tiempos admiten "5:30".
  double? _targetValue() {
    final t = _target.text.trim();
    if (!_cardioGoal) return _num(t);
    switch (_measure) {
      case 'pace':
      case 'time':
        final s = _dur(t);
        return s?.toDouble();
      case 'min':
        final s = _dur(t);
        return s == null ? null : s / 60;
      default:
        return _num(t);
    }
  }

  /// "25" → 25 min (1500 s); "24:30" → 1470 s; "1:05:00" → 3900 s.
  int? _dur(String t) {
    if (t.contains(':')) {
      final p = t.split(':').map((x) => int.tryParse(x.trim())).toList();
      if (p.any((x) => x == null)) return null;
      return p.length == 2 ? p[0]! * 60 + p[1]! : (p.length == 3 ? p[0]! * 3600 + p[1]! * 60 + p[2]! : null);
    }
    final v = _num(t);
    return v == null ? null : (v * 60).round();
  }

  @override
  void initState() {
    super.initState();
    _exId = widget.goal?.exId;
    _deadline = widget.goal?.deadline;
  }

  @override
  void dispose() {
    _target.dispose();
    _title.dispose();
    _current.dispose();
    _dist.dispose();
    super.dispose();
  }

  double? _num(String t) => double.tryParse(t.trim().replaceAll(',', '.'));

  Future<void> _pickExercise() async {
    final r = await Navigator.push<List<ExerciseDef>>(context,
        MaterialPageRoute(builder: (_) => ExerciseLibraryScreen(store: store, pick: true, single: true)));
    if (r != null && r.isNotEmpty) setState(() => _exId = r.first.id);
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _save() async {
    if (_type == GoalType.exerciseMark && _exId == null) return _snack('Elige un ejercicio');
    final target = _targetValue();
    if (target == null || target <= 0) {
      return _snack(_cardioGoal && (_measure == 'pace' || _measure == 'time')
          ? 'Escribe el tiempo como minutos:segundos, por ejemplo 5:30'
          : 'Indica el valor de la meta');
    }
    final dist = _num(_dist.text);
    if (_cardioGoal && _measure == 'time' && (dist == null || dist <= 0)) {
      return _snack('Indica la distancia, por ejemplo 5 km');
    }
    var baseline = 0.0;
    if (_cardioGoal) {
      // la marca de partida se calcula al ver el progreso (primera sesión medible)
      baseline = widget.goal != null && widget.goal!.measure == _measure ? widget.goal!.baseline : 0;
    } else if (_type == GoalType.exerciseMark) {
      final a = Analysis(store);
      final d = store.exercise(_exId!);
      final hist = a.byExercise[_exId] ?? const [];
      baseline = hist.isEmpty
          ? 0
          : hist.map((s) => Analysis.markValue(d, s.sets)).reduce((x, y) => x > y ? x : y);
      if (widget.goal != null && widget.goal!.exId == _exId) baseline = widget.goal!.baseline;
    }
    if (_type == GoalType.bodyWeight) {
      final cur = _num(_current.text);
      if (cur == null || cur < 20 || cur > 400) return _snack('Indica tu peso actual');
      if ((cur - target).abs() < .05) return _snack('La meta es igual a tu peso actual');
      final today = dateOnly(DateTime.now());
      if (store.weights.isEmpty || store.weights.last.kg != cur) await store.addWeight(today, cur);
      baseline = widget.goal != null && widget.goal!.type == _type ? widget.goal!.baseline : cur;
    }
    final g = Goal(
      id: widget.goal?.id ?? store.newGoalId(),
      type: _type,
      title: _title.text.trim(),
      target: target,
      baseline: baseline,
      start: widget.goal?.start ?? dateOnly(DateTime.now()),
      deadline: (_type == GoalType.sessionsPerWeek || _type == GoalType.minutesPerWeek) ? null : _deadline,
      exId: _type == GoalType.exerciseMark ? _exId : null,
      measure: _cardioGoal ? _measure : '',
      dist: _cardioGoal && _measure == 'time' ? dist : null,
    );
    await store.saveGoal(g);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final g = widget.goal!;
    final messenger = ScaffoldMessenger.of(context);
    await store.deleteGoal(g);
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: const Text('Meta eliminada'),
      action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveGoal(g)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final weekly = _type == GoalType.sessionsPerWeek || _type == GoalType.minutesPerWeek;
    final d = _exId == null ? null : store.exercise(_exId!);
    final suffix = switch (_type) {
      GoalType.sessionsPerWeek => 'sesiones',
      GoalType.minutesPerWeek => 'min',
      GoalType.exerciseMark => d == null
          ? ''
          : d.isCardio
              ? switch (_measure) { 'km' => 'km', 'min' => 'min', 'pace' => 'min:seg por km', _ => 'min:seg' }
              : Analysis.markUnit(d),
      GoalType.bodyWeight => 'kg',
      GoalType.cardioDistance => 'km',
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(widget.goal == null ? 'Nueva meta' : 'Editar meta',
                    style: Theme.of(context).textTheme.titleLarge)),
            if (widget.goal != null)
              IconButton(
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _delete),
          ]),
          const SizedBox(height: 12),
          if (widget.goal == null)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in GoalType.values)
                ChoiceChip(
                  avatar: Icon(goalTypeIcons[t], size: 16),
                  label: Text(goalTypeNames[t]!),
                  selected: _type == t,
                  onSelected: (_) => setState(() {
                    _type = t;
                    _target.clear();
                  }),
                ),
            ]),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 12),
            child: Text(goalTypeHints[_type]!, style: TextStyle(color: cs.outline, fontSize: 12)),
          ),
          if (_type == GoalType.exerciseMark)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.fitness_center),
              title: Text(d?.name ?? 'Elegir ejercicio'),
              subtitle: d == null ? null : Text(d.primary.map((m) => muscleNames[m]!).join(', ')),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.goal != null ? null : _pickExercise,
            ),
          if (_cardioGoal) ...[
            const SizedBox(height: 4),
            const Text('¿Qué quieres mejorar?', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final m in cardioMeasures.entries)
                ChoiceChip(
                  label: Text(m.value),
                  selected: _measure == m.key,
                  onSelected: (_) => setState(() {
                    _measure = m.key;
                    _target.clear();
                  }),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              child: Text(cardioMeasureHints[_measure]!, style: TextStyle(color: cs.outline, fontSize: 12)),
            ),
            if (_measure == 'time')
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _dist,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Distancia', suffixText: 'km'),
                ),
              ),
          ],
          if (_type == GoalType.bodyWeight)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _current,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(labelText: 'Tu peso actual', suffixText: 'kg'),
              ),
            ),
          TextField(
            controller: _target,
            keyboardType: _cardioGoal && _measure != 'km'
                ? TextInputType.datetime
                : const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,:]'))],
            decoration: InputDecoration(
              helperText: _cardioGoal
                  ? switch (_measure) {
                      'km' => 'Por ejemplo 10',
                      'min' => 'Por ejemplo 45 (minutos)',
                      'pace' => 'Por ejemplo 5:30',
                      _ => 'Por ejemplo 25:00',
                    }
                  : null,
              labelText: switch (_type) {
                GoalType.exerciseMark when _cardioGoal => switch (_measure) {
                    'km' => 'Distancia que quieres alcanzar',
                    'min' => 'Tiempo que quieres aguantar',
                    'pace' => 'Ritmo objetivo',
                    _ => 'Tiempo objetivo para esa distancia',
                  },
                GoalType.exerciseMark => 'Marca que quieres alcanzar',
                GoalType.bodyWeight => 'Peso objetivo',
                GoalType.cardioDistance => 'Kilómetros en total',
                _ => 'Objetivo semanal',
              },
              suffixText: suffix,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre (opcional)'),
          ),
          if (!weekly)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_deadline == null
                  ? 'Sin fecha límite (toca para añadir)'
                  : 'Hasta el ${DateFormat("d 'de' MMMM y", 'es').format(_deadline!)}'),
              trailing: _deadline == null
                  ? null
                  : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _deadline = null)),
              onTap: () async {
                final r = await showDatePicker(
                  context: context,
                  initialDate: _deadline ?? DateTime.now().add(const Duration(days: 60)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2100),
                );
                if (r != null) setState(() => _deadline = r);
              },
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Guardar meta'),
            ),
          ),
        ]),
      ),
    );
  }
}
