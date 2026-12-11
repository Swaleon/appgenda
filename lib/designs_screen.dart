import 'package:flutter/material.dart';

import 'models.dart';
import 'plan_editor.dart';
import 'session_screen.dart';
import 'store.dart';
import 'workout.dart';

/// "6 ejercicios · 18 series · ~55 min"
String designSummary(WorkoutDesign d) {
  final n = d.plan.length;
  return [
    '$n ${n == 1 ? 'ejercicio' : 'ejercicios'}',
    if (d.totalSets > 0) '${d.totalSets} series',
    if (n > 0) '~${d.estimatedMinutes} min',
  ].join(' · ');
}

/// Diseños ordenados: los que más usas primero.
List<WorkoutDesign> sortedDesigns(Store store) =>
    [...store.designs]..sort((a, b) {
        final u = store.designUses(b).compareTo(store.designUses(a));
        return u != 0 ? u : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

/// Elegir uno de «Mis entrenamientos». Devuelve (true, diseño) o (true, null) para «en blanco»;
/// null si se cancela.
Future<(bool, WorkoutDesign?)?> pickDesign(BuildContext context, Store store,
    {String title = '¿Cuál hiciste?', String blank = 'En blanco: elijo los ejercicios'}) {
  return showModalBottomSheet<(bool, WorkoutDesign?)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(title, style: Theme.of(c).textTheme.titleMedium),
          ),
          for (final d in sortedDesigns(store))
            ListTile(
              leading: Icon(workoutTypes[d.category] ?? Icons.fitness_center),
              title: Text(d.name),
              subtitle: Text(designSummary(d)),
              onTap: () => Navigator.pop(c, (true, d)),
            ),
          ListTile(
            leading: const Icon(Icons.add_circle_outline),
            title: Text(blank),
            onTap: () => Navigator.pop(c, (true, null)),
          ),
        ]),
      ),
    ),
  );
}

// ───────────────────────── Tarjeta «Mis entrenamientos» ─────────────────────────

class MyWorkoutsCard extends StatelessWidget {
  final Store store;
  const MyWorkoutsCard({super.key, required this.store});

  void _edit(BuildContext context, [WorkoutDesign? d]) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => DesignEditorScreen(store: store, design: d)));

  Future<void> _menu(BuildContext context, WorkoutDesign d) async {
    final messenger = ScaffoldMessenger.of(context);
    final a = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(d.name, style: Theme.of(c).textTheme.titleMedium),
          const SizedBox(height: 8),
          ListTile(
              leading: const Icon(Icons.play_arrow),
              title: const Text('Empezar ahora'),
              onTap: () => Navigator.pop(c, 'start')),
          ListTile(
              leading: const Icon(Icons.history_edu),
              title: const Text('Apuntarlo como ya hecho'),
              subtitle: const Text('Hoy más temprano, ayer u otro día'),
              onTap: () => Navigator.pop(c, 'past')),
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar'),
              onTap: () => Navigator.pop(c, 'edit')),
          ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Duplicar'),
              subtitle: const Text('Para hacer una variante'),
              onTap: () => Navigator.pop(c, 'copy')),
          ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(c).colorScheme.error),
              title: Text('Eliminar', style: TextStyle(color: Theme.of(c).colorScheme.error)),
              onTap: () => Navigator.pop(c, 'delete')),
        ]),
      ),
    );
    if (a == null || !context.mounted) return;
    switch (a) {
      case 'start':
        await startWorkout(context, store, design: d, choose: false);
      case 'past':
        final day = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime.now().subtract(const Duration(days: 730)),
          lastDate: DateTime.now(),
          helpText: '¿Qué día lo hiciste?',
        );
        if (day != null && context.mounted) await logPastWorkout(context, store, day: day, design: d);
      case 'edit':
        _edit(context, d);
      case 'copy':
        await store.saveDesign(WorkoutDesign(
            id: store.newDesignId(), name: '${d.name} (copia)', category: d.category, plan: d.planCopy(), notes: d.notes));
      case 'delete':
        await store.deleteDesign(d);
        messenger
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: Text('«${d.name}» eliminado'),
            action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveDesign(d)),
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = sortedDesigns(store);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Icon(Icons.assignment_outlined, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Mis entrenamientos', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
              ),
              if (list.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Diseñar'),
                ),
            ]),
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  'Diseña tus entrenamientos una vez (por ejemplo «Empuje», «Pierna» o «Cardio suave») con sus '
                  'ejercicios, series y pesos. Luego, al empezar o al apuntar uno ya hecho, se cargan solos.',
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _edit(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Diseñar un entrenamiento'),
                ),
              ]),
            ),
          for (final d in list)
            ListTile(
              contentPadding: const EdgeInsets.only(left: 16, right: 8),
              leading: Icon(workoutTypes[d.category] ?? Icons.fitness_center, color: cs.secondary),
              title: Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(designSummary(d), maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: FilledButton.tonal(
                onPressed: () => startWorkout(context, store, design: d, choose: false),
                child: const Text('Empezar'),
              ),
              onTap: () => _menu(context, d),
              onLongPress: () => _menu(context, d),
            ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Diseñar un entrenamiento ─────────────────────────

class DesignEditorScreen extends StatefulWidget {
  final Store store;
  final WorkoutDesign? design;
  /// Ejercicios de partida (p. ej. al guardar una sesión como entrenamiento).
  final List<PlanItem>? initialPlan;
  final String? initialName;
  final String? initialCategory;
  const DesignEditorScreen(
      {super.key, required this.store, this.design, this.initialPlan, this.initialName, this.initialCategory});
  @override
  State<DesignEditorScreen> createState() => _DesignEditorScreenState();
}

class _DesignEditorScreenState extends State<DesignEditorScreen> {
  late final _name = TextEditingController(text: widget.design?.name ?? widget.initialName ?? '');
  late final _notes = TextEditingController(text: widget.design?.notes ?? '');
  late String _category = widget.design?.category ?? widget.initialCategory ?? 'Gimnasio';
  late final List<PlanItem> _plan = widget.design?.planCopy() ?? widget.initialPlan ?? [];
  bool _dirty = false;

  Store get store => widget.store;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (name.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Ponle un nombre, por ejemplo «Empuje» o «Pierna»')));
      return;
    }
    if (_plan.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Añade al menos un ejercicio')));
      return;
    }
    final d = widget.design ?? WorkoutDesign(id: store.newDesignId(), name: name);
    d
      ..name = name
      ..category = _category
      ..plan = _plan
      ..notes = _notes.text.trim();
    await store.saveDesign(d);
    if (!mounted) return;
    _dirty = false;
    Navigator.pop(context);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('«$name» guardado en Mis entrenamientos')));
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Guardar los cambios?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'discard'), child: const Text('Descartar')),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Guardar')),
        ],
      ),
    );
    if (r == 'save') {
      await _save();
      return false; // _save ya cierra la pantalla si todo está bien
    }
    return r == 'discard';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          _dirty = false;
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.design == null ? 'Diseñar entrenamiento' : 'Editar entrenamiento'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(onPressed: _save, child: const Text('Guardar')),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 48), children: [
          TextField(
            controller: _name,
            autofocus: widget.design == null && widget.initialName == null,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _dirty = true,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              hintText: 'Empuje, Pierna, Cuerpo completo…',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 0, children: [
            for (final t in workoutTypes.entries)
              ChoiceChip(
                avatar: Icon(t.value, size: 16),
                label: Text(t.key),
                selected: _category == t.key,
                onSelected: (_) => setState(() {
                  _category = t.key;
                  _dirty = true;
                }),
              ),
          ]),
          const SizedBox(height: 16),
          Text('Ejercicios', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text('Toca un ejercicio para ajustar series, repeticiones, peso y descanso.',
              style: TextStyle(fontSize: 12, color: cs.outline)),
          const SizedBox(height: 6),
          PlanEditor(store: store, plan: _plan, onChanged: () => setState(() => _dirty = true)),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) => _dirty = true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notas (opcional)',
              hintText: 'Calentamiento, técnica, cómo progresar…',
              prefixIcon: Icon(Icons.notes),
            ),
          ),
          if (_plan.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                designSummary(WorkoutDesign(id: 0, name: '', plan: _plan)),
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.outline),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Convierte los ejercicios de una sesión en un plan (para «Guardar como mi entrenamiento»).
List<PlanItem> planFromLog(WorkoutLog log) => [
      for (final e in log.exercises)
        if (e.sets.isNotEmpty && e.isIntervals)
          PlanItem(
            exId: e.exId,
            sets: e.sets.length,
            km: e.cardioMode == 'dist' ? e.sets.first.km : null,
            seconds: e.cardioMode == 'time' ? e.sets.first.seconds : null,
            rest: e.rest,
          )
        else if (e.sets.isNotEmpty)
          PlanItem(
            exId: e.exId,
            sets: e.sets.length,
            reps: e.sets.first.reps ?? 10,
            weight: e.sets.first.weight,
            seconds: e.sets.first.seconds,
            km: e.sets.first.km,
            rest: e.rest,
          ),
    ];
