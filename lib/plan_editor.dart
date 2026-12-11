import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cardio.dart';
import 'exercise_library.dart';
import 'store.dart';
import 'workout.dart';

/// Modo avanzado: lista de ejercicios con series, repeticiones, peso y descanso.
class PlanEditor extends StatefulWidget {
  final Store store;
  final List<PlanItem> plan;
  final VoidCallback onChanged;
  const PlanEditor(
      {super.key, required this.store, required this.plan, required this.onChanged});
  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  Store get store => widget.store;
  List<PlanItem> get plan => widget.plan;

  void _changed() {
    setState(() {});
    widget.onChanged();
  }

  Future<void> _add() async {
    final picked = await Navigator.push<List<ExerciseDef>>(
        context,
        MaterialPageRoute(
            builder: (_) => ExerciseLibraryScreen(store: store, pick: true)));
    if (picked == null) return;
    for (final d in picked) {
      plan.add(PlanItem(
        exId: d.id,
        sets: d.isCardio ? 1 : 3,
        reps: d.metric == Metric.tiempo ? 1 : 10,
        seconds: d.isCardio ? 30 * 60 : (d.metric == Metric.tiempo ? 40 : null),
        rest: d.isCardio ? 0 : 90,
      ));
    }
    _changed();
  }

  Future<void> _template() async {
    final t = await showModalBottomSheet<WorkoutTemplate>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Empezar desde una plantilla',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          if (store.designs.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text('Mis entrenamientos', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final d in store.designs)
              ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: Text(d.name),
                subtitle: Text(d.plan.map((p) => store.exercise(p.exId).name).take(4).join(', ')),
                onTap: () => Navigator.pop(c, WorkoutTemplate(d.name, Icons.assignment_outlined, d.planCopy)),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('Plantillas', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
          for (final t in workoutTemplates)
            ListTile(
              leading: Icon(t.icon),
              title: Text(t.name),
              subtitle: Text(t
                  .items()
                  .map((p) => store.exercise(p.exId).name)
                  .take(4)
                  .join(', ')),
              onTap: () => Navigator.pop(c, t),
            ),
        ]),
      ),
    );
    if (t == null) return;
    if (plan.isNotEmpty && mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Sustituir los ejercicios?'),
          content: const Text('Se reemplazará el plan actual por la plantilla.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sustituir')),
          ],
        ),
      );
      if (ok != true) return;
    }
    plan
      ..clear()
      ..addAll(t.items());
    _changed();
  }

  Future<void> _edit(PlanItem p) async {
    final d = store.exercise(p.exId);
    if (d.isCardio) {
      if (await editCardioPlan(context, p, d.name)) _changed();
      return;
    }
    final weight = TextEditingController(text: p.weight == null ? '' : fmtNum(p.weight!));
    final secs = TextEditingController(
        text: p.seconds == null
            ? ''
            : (d.isCardio ? fmtNum(p.seconds! / 60) : p.seconds.toString()));
    var sets = p.sets, reps = p.reps, rest = p.rest;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) {
          Widget stepper(String label, int value, int min, int max, ValueChanged<int> on, {int step = 1}) =>
              Row(children: [
                Expanded(child: Text(label)),
                IconButton.filledTonal(
                    onPressed: value > min ? () => setS(() => on(value - step)) : null,
                    icon: const Icon(Icons.remove)),
                SizedBox(
                    width: 48,
                    child: Text('$value',
                        textAlign: TextAlign.center,
                        style: Theme.of(c).textTheme.titleLarge)),
                IconButton.filledTonal(
                    onPressed: value < max ? () => setS(() => on(value + step)) : null,
                    icon: const Icon(Icons.add)),
              ]);
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name, style: Theme.of(c).textTheme.titleLarge),
                Text(d.primary.map((m) => muscleNames[m]!).join(', '),
                    style: TextStyle(color: Theme.of(c).colorScheme.outline)),
                const SizedBox(height: 12),
                if (!d.isCardio) stepper('Series', sets, 1, 12, (v) => sets = v),
                if (d.metric == Metric.pesoReps || d.metric == Metric.reps)
                  stepper('Repeticiones', reps, 1, 50, (v) => reps = v),
                if (d.metric == Metric.pesoReps) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(
                        labelText: 'Peso objetivo (opcional)', suffixText: 'kg'),
                  ),
                ],
                if (d.metric == Metric.tiempo || d.isCardio) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: secs,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: InputDecoration(
                        labelText: d.isCardio ? 'Duración' : 'Tiempo por serie',
                        suffixText: d.isCardio ? 'min' : 's'),
                  ),
                ],
                if (!d.isCardio) ...[
                  const SizedBox(height: 16),
                  const Text('Descanso entre series'),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final s in const [30, 45, 60, 90, 120, 180])
                      ChoiceChip(
                        label: Text(fmtSecs(s)),
                        selected: rest == s,
                        onSelected: (_) => setS(() => rest = s),
                      ),
                  ]),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () => Navigator.pop(c, true), child: const Text('Listo')),
                ),
              ]),
            ),
          );
        },
      ),
    );
    if (ok == true) {
      p
        ..sets = sets
        ..reps = reps
        ..rest = rest
        ..weight = double.tryParse(weight.text.replaceAll(',', '.'));
      final v = double.tryParse(secs.text.replaceAll(',', '.'));
      p.seconds = v == null ? null : (d.isCardio ? (v * 60).round() : v.round());
      _changed();
    }
    weight.dispose();
    secs.dispose();
  }

  String _summary(PlanItem p, ExerciseDef d) {
    if (d.isCardio) return cardioPlanSummary(p);
    final parts = <String>[
      switch (d.metric) {
        Metric.tiempo => '${p.sets} × ${fmtSecs(p.seconds ?? 30)}',
        Metric.reps => '${p.sets} × ${p.reps}',
        _ => '${p.sets} × ${p.reps}',
      },
      if (p.weight != null) '${fmtNum(p.weight!)} kg',
      'descanso ${fmtSecs(p.rest)}',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalSets = plan.fold(0, (a, p) => a + p.sets);
    return Card(
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.tune, color: cs.primary),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('Modo avanzado: ejercicios',
                    style: TextStyle(fontWeight: FontWeight.bold))),
            if (plan.isNotEmpty)
              Text('${plan.length} ej. · $totalSets series',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
          ]),
          const SizedBox(height: 4),
          Text(
            plan.isEmpty
                ? 'Opcional. Define ejercicios, series, repeticiones y descansos para registrar tu progreso y ver qué músculos trabajas.'
                : 'Mantén pulsado y arrastra para reordenar.',
            style: TextStyle(fontSize: 12, color: cs.outline),
          ),
          if (plan.isNotEmpty)
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: plan.length,
              onReorderItem: (a, b) {
                plan.insert(b, plan.removeAt(a));
                _changed();
              },
              itemBuilder: (c, i) {
                final p = plan[i];
                final d = store.exercise(p.exId);
                return ListTile(
                  key: ObjectKey(p),
                  contentPadding: EdgeInsets.zero,
                  leading: ReorderableDragStartListener(
                    index: i,
                    child: CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      foregroundColor: cs.onPrimaryContainer,
                      child: Text('${i + 1}'),
                    ),
                  ),
                  title: Text(d.name),
                  subtitle: Text(_summary(p, d)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Quitar',
                    onPressed: () {
                      plan.removeAt(i);
                      _changed();
                    },
                  ),
                  onTap: () => _edit(p),
                );
              },
            ),
          Wrap(spacing: 8, children: [
            TextButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: Text(plan.isEmpty ? 'Añadir ejercicios' : 'Añadir')),
            TextButton.icon(
                onPressed: _template,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Plantillas')),
          ]),
        ]),
      ),
    );
  }
}

