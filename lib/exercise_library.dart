import 'package:flutter/material.dart';

import 'analysis.dart';
import 'exercise_guide.dart';
import 'pictogram.dart';
import 'store.dart';
import 'workout.dart';

/// Ficha de un ejercicio: pictograma animado, músculos y cómo se hace.
void showExerciseDetail(BuildContext context, Store store, ExerciseDef d) {
  final cs = Theme.of(context).colorScheme;
  final tip = patternTips[d.pattern] ??
      (d.custom ? 'Ejercicio creado por ti.' : 'Mantén una buena técnica y un movimiento controlado.');
  final guide = guideFor(d);
  final hist = Analysis(store).byExercise[d.id];
  String? best;
  if (hist != null && hist.isNotEmpty) {
    final v = hist.map((s) => Analysis.markValue(d, s.sets)).reduce((a, b) => a > b ? a : b);
    best = '${fmtNum(double.parse(v.toStringAsFixed(1)))} ${Analysis.markUnit(d, anyKm: hist.any((s) => s.sets.any((x) => (x.km ?? 0) > 0)))}';
  }
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .78,
      minChildSize: .4,
      maxChildSize: .95,
      builder: (c, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(d.name, style: Theme.of(c).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text([
            exCatNames[d.cat]!,
            if (d.equipment.isNotEmpty) d.equipment,
          ].join(' · '), style: TextStyle(color: cs.outline)),
          const SizedBox(height: 12),
          TechniqueAnimation(def: d),
          const SizedBox(height: 12),
          if (guide == null) ...[
            Text('Cómo se hace', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(tip),
          ] else ...[
            _GuideSection(Icons.accessibility_new, 'Posición inicial', [guide.setup]),
            _GuideSection(Icons.format_list_numbered, 'Paso a paso', guide.steps, numbered: true),
            _GuideSection(Icons.air, 'Respiración', [breathFor(d, guide)]),
            _GuideSection(Icons.warning_amber_rounded, 'Errores frecuentes', guide.mistakes, warn: true),
            if (guide.tip != null) _GuideSection(Icons.lightbulb_outline, 'Consejo', [guide.tip!]),
          ],
          if (equipmentNotes[d.equipment] != null)
            _GuideSection(Icons.handyman_outlined, 'Material: ${d.equipment}', [equipmentNotes[d.equipment]!]),
          const SizedBox(height: 16),
          Text('Músculos que trabaja', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final m in d.primary)
              Chip(
                avatar: Icon(Icons.circle, size: 10, color: cs.onPrimary),
                label: Text(muscleNames[m]!, style: TextStyle(color: cs.onPrimary, fontSize: 12)),
                backgroundColor: cs.primary,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            for (final m in d.secondary)
              Chip(
                label: Text(muscleNames[m]!, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
              ),
          ]),
          const SizedBox(height: 4),
          Text('Relleno = principal · borde = secundario (ayuda en el movimiento)',
              style: TextStyle(fontSize: 11, color: cs.outline)),
          if (best != null) ...[
            const SizedBox(height: 16),
            Row(children: [
              Icon(Icons.emoji_events, color: cs.tertiary),
              const SizedBox(width: 8),
              Text('Tu mejor marca: $best', style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ],
        ],
      ),
    ),
  );
}

/// Bloque de la guía (posición, pasos, errores…).
class _GuideSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> lines;
  final bool numbered, warn;
  const _GuideSection(this.icon, this.title, this.lines, {this.numbered = false, this.warn = false});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = warn ? cs.error : cs.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 4),
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 3, left: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 22,
                child: Text(numbered ? '${i + 1}.' : (lines.length > 1 ? '•' : ''),
                    style: TextStyle(fontWeight: FontWeight.bold, color: color)),
              ),
              Expanded(child: Text(lines[i])),
            ]),
          ),
      ]),
    );
  }
}

/// Biblioteca de ejercicios. Con [pick] devuelve los ejercicios elegidos.
class ExerciseLibraryScreen extends StatefulWidget {
  final Store store;
  final bool pick;
  final bool single; // en modo pick, elige uno y vuelve
  final Muscle? initialMuscle; // abre filtrado por un músculo
  const ExerciseLibraryScreen(
      {super.key, required this.store, this.pick = false, this.single = false, this.initialMuscle});
  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final _search = TextEditingController();
  Muscle? _muscle;
  final _selected = <String>[];

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    _muscle = widget.initialMuscle;
  }

  static const _tabs = <ExCat?>[
    null,
    ExCat.pecho,
    ExCat.espalda,
    ExCat.hombros,
    ExCat.brazos,
    ExCat.piernas,
    ExCat.core,
    ExCat.cardio,
    ExCat.movilidad,
    ExCat.funcional,
    ExCat.personalizado,
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = TextEditingController();
    var metric = Metric.pesoReps;
    final primary = <Muscle>{};
    final secondary = <Muscle>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nuevo ejercicio', style: Theme.of(c).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                ),
                const SizedBox(height: 16),
                const Text('¿Cómo se mide?'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in const {
                    Metric.pesoReps: 'Peso × repeticiones',
                    Metric.reps: 'Repeticiones',
                    Metric.tiempo: 'Tiempo',
                    Metric.cardio: 'Cardio (min / km)',
                  }.entries)
                    ChoiceChip(
                      label: Text(m.value),
                      selected: metric == m.key,
                      onSelected: (_) => setS(() => metric = m.key),
                    ),
                ]),
                const SizedBox(height: 16),
                const Text('Músculos principales'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in Muscle.values)
                    FilterChip(
                      label: Text(muscleNames[m]!),
                      selected: primary.contains(m),
                      onSelected: (v) => setS(() {
                        if (v) {
                          primary.add(m);
                          secondary.remove(m);
                        } else {
                          primary.remove(m);
                        }
                      }),
                    ),
                ]),
                const SizedBox(height: 16),
                const Text('Músculos secundarios (opcional)'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in Muscle.values.where((m) => !primary.contains(m)))
                    FilterChip(
                      label: Text(muscleNames[m]!),
                      selected: secondary.contains(m),
                      onSelected: (v) => setS(() => v ? secondary.add(m) : secondary.remove(m)),
                    ),
                ]),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Crear ejercicio'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final n = name.text.trim();
    name.dispose();
    if (ok != true) return;
    if (n.isEmpty || primary.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pon un nombre y elige al menos un músculo principal')));
      }
      return;
    }
    await store.addCustomExercise(ExerciseDef(
      ExCat.personalizado,
      'c${DateTime.now().millisecondsSinceEpoch}',
      n,
      metric,
      primary.toList(),
      secondary.toList(),
      'Personalizado',
      '',
      1.0,
      true,
    ));
    if (mounted) setState(() {});
  }

  void _toggle(ExerciseDef e) {
    if (widget.single) {
      Navigator.pop(context, [e]);
      return;
    }
    setState(() => _selected.contains(e.id) ? _selected.remove(e.id) : _selected.add(e.id));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _search.text.trim().toLowerCase();
    List<ExerciseDef> listFor(ExCat? cat) => store.allExercises.where((e) {
          if (cat != null && e.cat != cat) return false;
          if (_muscle != null && !e.allMuscles.contains(_muscle)) return false;
          return q.isEmpty || e.name.toLowerCase().contains(q);
        }).toList();

    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.pick ? 'Elige ejercicios' : 'Ejercicios'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final t in _tabs) Tab(text: t == null ? 'Todos' : exCatNames[t]),
            ],
          ),
        ),
        floatingActionButton: widget.pick && !widget.single && _selected.isNotEmpty
            ? FloatingActionButton.extended(
                onPressed: () => Navigator.pop(context, [for (final id in _selected) store.exercise(id)]),
                icon: const Icon(Icons.check),
                label: Text('Añadir ${_selected.length}'),
              )
            : FloatingActionButton.extended(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Crear'),
              ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Buscar entre ${store.allExercises.length} ejercicios',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(_search.clear)),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Cualquier músculo'),
                    selected: _muscle == null,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _muscle = null),
                  ),
                ),
                for (final m in Muscle.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(muscleNames[m]!),
                      selected: _muscle == m,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _muscle = _muscle == m ? null : m),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final t in _tabs) _list(listFor(t), cs, t == ExCat.personalizado),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _list(List<ExerciseDef> list, ColorScheme cs, bool mine) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
              mine ? 'Aquí aparecerán los ejercicios que crees con «Crear».' : 'Sin resultados',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.outline)),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: list.length,
      itemBuilder: (c, i) {
        final e = list[i];
        final sel = _selected.contains(e.id);
        return ListTile(
          leading: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: sel ? cs.primaryContainer : cs.surfaceContainerHighest.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(14),
              border: sel ? Border.all(color: cs.primary, width: 2) : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: ExercisePictogram(def: e, size: 50),
            ),
          ),
          title: Text(e.name),
          subtitle: Text([
            e.primary.map((m) => muscleNames[m]!).join(', '),
            if (e.secondary.isNotEmpty) '+ ${e.secondary.length} secundarios',
          ].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: widget.pick
              ? IconButton(
                  tooltip: 'Ver cómo se hace',
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => showExerciseDetail(context, store, e))
              : (e.custom
                  ? IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Eliminar',
                      onPressed: () async {
                        await store.deleteCustomExercise(e);
                        if (mounted) setState(() {});
                      })
                  : const Icon(Icons.chevron_right)),
          onTap: widget.pick ? () => _toggle(e) : () => showExerciseDetail(context, store, e),
        );
      },
    );
  }
}
