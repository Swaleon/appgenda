import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'analysis.dart';
import 'body3d.dart';
import 'body_viewer.dart';
import 'designs_screen.dart';
import 'goals_screen.dart';
import 'cardio.dart';
import 'charts.dart';
import 'exercise_library.dart';
import 'models.dart';
import 'session_screen.dart';
import 'store.dart';
import 'week_plan.dart';
import 'workout.dart';

String _cap(String s) => toBeginningOfSentenceCase(s);

String _ago(DateTime d, DateTime now) {
  final days = dateOnly(now).difference(dateOnly(d)).inDays;
  if (days == 0) return 'hoy';
  if (days == 1) return 'ayer';
  return 'hace $days días';
}

String _dur(Duration d) {
  if (d.inHours < 1) return 'menos de 1 h';
  if (d.inHours < 36) return '${d.inHours} h';
  return '${(d.inHours / 24).round()} días';
}

// ───────────────────────── Pestaña Entrenamiento ─────────────────────────

class TrainingTab extends StatefulWidget {
  final Store store;
  const TrainingTab({super.key, required this.store});
  @override
  State<TrainingTab> createState() => _TrainingTabState();
}

class _TrainingTabState extends State<TrainingTab> {
  Muscle? _selected;
  bool _allTips = false;

  Store get store => widget.store;

  void _push(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  void _muscleSheet(Muscle m) {
    setState(() => _selected = m);
    final a = Analysis(store); // datos al momento de tocar
    final st = a.recovery()[m]!;
    final cs = Theme.of(context).colorScheme;
    final last = a.lastTrained(m, minEff: .5);
    final recent = a.recentExercises(m);
    final ideas = store.allExercises
        .where((e) => e.primary.contains(m) && !e.isCardio)
        .take(4)
        .toList();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
         child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: stateColors[st.state] ?? cs.outline),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(muscleNames[m]!,
                      style: Theme.of(c).textTheme.titleLarge)),
              Text(stateLabels[st.state]!,
                  style: TextStyle(color: stateColors[st.state] ?? cs.outline, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 12),
            if (st.state == RecState.untrained)
              Text(last == null
                  ? 'Aún no has trabajado este músculo.'
                  : 'Última vez: ${_ago(last, a.now)}. Está descansado y listo para entrenar.')
            else ...[
              Text('Trabajado ${_ago(st.last!, a.now)}.'),
              const SizedBox(height: 4),
              Text(st.state == RecState.recovered
                  ? 'Ya está recuperado: puedes volver a entrenarlo.'
                  : 'Necesita ${_dur(st.remaining(a.now)!)} más de descanso para estar al 100 %.'),
              if (st.state != RecState.recovered) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: st.fraction,
                  color: stateColors[st.state],
                  borderRadius: BorderRadius.circular(6),
                  minHeight: 8,
                ),
              ],
            ],
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Lo que lo ha trabajado', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(recent.join(' · ')),
            ],
            if (ideas.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Ejercicios para trabajarlo', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(ideas.map((e) => e.name).join(' · ')),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  _push(ExerciseLibraryScreen(store: store, initialMuscle: m));
                },
                icon: const Icon(Icons.fitness_center, size: 18),
                label: const Text('Ver todos los ejercicios'),
              ),
            ),
          ]),
         ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = Analysis(store);
    final rec = a.recovery();
    final today = dateOnly(DateTime.now());
    final draft = store.draft;
    final plannedToday = [
      for (final e in store.entries.where((e) => e.kind == Kind.entrenamiento))
        if (e.occursOn(today) && !e.dayDone(today)) e
    ];
    final tips = a.insights();
    final shownTips = _allTips ? tips : tips.take(4).toList();
    final cur = a.week(0);
    final weeks = [for (var i = 5; i >= 0; i--) a.week(i)];
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final recovering = rec.values.where((s) => s.state == RecState.recovering || s.state == RecState.almost).toList()
      ..sort((x, y) => x.readyAt!.compareTo(y.readyAt!));
    final readyList = rec.values.where((s) => s.state == RecState.recovered).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        // Acción principal
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: draft != null
              ? Card(
                  color: cs.primaryContainer,
                  child: ListTile(
                    leading: Icon(Icons.timer, color: cs.onPrimaryContainer),
                    title: Text('Entrenamiento en curso',
                        style: TextStyle(fontWeight: FontWeight.bold, color: cs.onPrimaryContainer)),
                    subtitle: Text('${draft.title} · ${draft.doneSets} series',
                        style: TextStyle(color: cs.onPrimaryContainer)),
                    trailing: FilledButton(
                        onPressed: () => startWorkout(context, store),
                        child: const Text('Continuar')),
                  ),
                )
              : SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: () => startWorkout(context, store),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Empezar entrenamiento', style: TextStyle(fontSize: 16)),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () => registerPastWorkout(context, store),
            icon: const Icon(Icons.history_edu),
            label: const Text('Apuntar uno que ya hice'),
          ),
        ),
        for (final e in plannedToday)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            color: cs.tertiaryContainer.withValues(alpha: .55),
            child: ListTile(
              leading: Icon(Icons.today, color: cs.tertiary),
              title: Text('Hoy: ${e.title}'),
              subtitle: Text(e.plan.isEmpty
                  ? '${e.category.isEmpty ? 'Entrenamiento' : e.category}${e.duration != null ? ' · ${e.duration} min' : ''}'
                  : '${e.plan.length} ejercicios planificados'),
              trailing: FilledButton.tonal(
                  onPressed: () => startWorkout(context, store, entry: e, day: today, choose: false),
                  child: const Text('Empezar')),
            ),
          ),

        // Semana: mover, intercambiar o saltar entrenamientos
        WeekPlanCard(store: store),

        // Entrenamientos diseñados por el usuario
        MyWorkoutsCard(store: store),

        // Sugerencia de hoy
        if (tips.isNotEmpty) _InsightTile(tips.first, highlight: true),

        // Mapa muscular
        _SectionTitle('Estado muscular', Icons.accessibility_new),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
            child: Column(children: [
              Body3DView(
                status: rec,
                selected: _selected,
                onTap: _muscleSheet,
                height: 360,
                onFullscreen: () => _push(BodyViewerScreen(store: store)),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 12, runSpacing: 4, alignment: WrapAlignment.center, children: [
                for (final s in RecState.values)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: stateColors[s] ?? cs.outline.withValues(alpha: .4)),
                    ),
                    const SizedBox(width: 4),
                    Text(stateLabels[s]!, style: const TextStyle(fontSize: 11)),
                  ]),
              ]),
              const SizedBox(height: 6),
              Text('Arrastra sobre el cuerpo para girarlo (para seguir bajando, desliza fuera de él) · pellizca para acercar · toca un músculo',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: cs.outline)),
            ]),
          ),
        ),
        if (recovering.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('En recuperación', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          ),
          for (final s in recovering)
            ListTile(
              dense: true,
              onTap: () => _muscleSheet(s.muscle),
              leading: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(shape: BoxShape.circle, color: stateColors[s.state]),
              ),
              title: Text(muscleNames[s.muscle]!),
              subtitle: LinearProgressIndicator(
                value: s.fraction,
                color: stateColors[s.state],
                borderRadius: BorderRadius.circular(4),
              ),
              trailing: Text(a.remainingText(s), style: const TextStyle(fontSize: 12)),
            ),
        ],
        if (readyList.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
                'Listos para entrenar: ${readyList.map((s) => muscleNames[s.muscle]!.toLowerCase()).join(', ')}.',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          ),
        if (a.events.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
                'Aún no hay entrenamientos. Al registrar uno, el cuerpo se coloreará según lo que hayas trabajado.',
                style: TextStyle(fontSize: 13, color: cs.outline)),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(
                'Para un mapa más preciso, registra los ejercicios concretos (modo avanzado). Si solo marcas «hecho», se estima según el tipo de entrenamiento.',
                style: TextStyle(fontSize: 11, color: cs.outline)),
          ),

        // Semana
        _SectionTitle('Esta semana', Icons.insights),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _Ring(
                    label: 'Actividad',
                    value: '${cur.minutes}',
                    unit: 'min',
                    progress: cur.minutes / 150,
                    color: cs.primary),
                _Ring(
                    label: 'Fuerza',
                    value: '${cur.strengthDays}',
                    unit: '/ 2 días',
                    progress: cur.strengthDays / 2,
                    color: cs.tertiary),
                _Ring(
                    label: 'Sesiones',
                    value: '${cur.sessions}',
                    unit: 'esta semana',
                    progress: cur.sessions / 3,
                    color: cs.secondary),
              ]),
              const SizedBox(height: 16),
              Text('Minutos por semana (objetivo OMS: 150)',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
              const SizedBox(height: 8),
              BarChart(
                goal: 150,
                bars: [
                  for (var i = 0; i < weeks.length; i++)
                    (
                      i == weeks.length - 1
                          ? 'Esta'
                          : DateFormat('d/M').format(monday.subtract(Duration(days: 7 * (weeks.length - 1 - i)))),
                      weeks[i].minutes.toDouble()
                    ),
                ],
              ),
            ]),
          ),
        ),

        // Consejos
        _SectionTitle('Cómo mejorar', Icons.tips_and_updates_outlined),
        for (final i in shownTips.skip(1)) _InsightTile(i),
        if (tips.length > 4)
          Center(
            child: TextButton(
              onPressed: () => setState(() => _allTips = !_allTips),
              child: Text(_allTips ? 'Ver menos' : 'Ver todos los consejos (${tips.length})'),
            ),
          ),

        // Metas
        _SectionTitle('Mis metas', Icons.flag_outlined),
        if (store.goals.isEmpty)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: cs.surfaceContainerHigh,
            child: ListTile(
              leading: Icon(Icons.flag, color: cs.primary),
              title: const Text('Ponte una meta'),
              subtitle: const Text('Sesiones por semana, una marca, tu peso o kilómetros: verás cuánto te falta.'),
              trailing: FilledButton.tonal(
                  onPressed: () => showGoalEditor(context, store), child: const Text('Crear')),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(children: [
              for (final g in store.goals.take(3)) GoalCard(store: store, p: a.goalProgress(g), compact: true),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              TextButton.icon(
                  onPressed: () => _push(ProgressHubScreen(store: store, initialTab: 0)),
                  icon: const Icon(Icons.show_chart),
                  label: Text(store.goals.length > 3 ? 'Ver las ${store.goals.length} metas y gráficos' : 'Ver gráficos')),
              const Spacer(),
              TextButton.icon(
                  onPressed: () => showGoalEditor(context, store),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva')),
            ]),
          ),
        ],

        // Accesos
        _SectionTitle('Tu progreso', Icons.show_chart),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: [
            Row(children: [
              _Shortcut(Icons.flag_outlined, 'Metas', '${store.goals.length} activas',
                  () => _push(ProgressHubScreen(store: store, initialTab: 0))),
              _Shortcut(Icons.trending_up, 'Ejercicios', 'Marcas y gráficas',
                  () => _push(ProgressHubScreen(store: store, initialTab: 1))),
            ]),
            Row(children: [
              _Shortcut(Icons.monitor_weight_outlined, 'Peso corporal',
                  store.weights.isEmpty ? 'Sin registros' : '${fmtNum(store.weights.last.kg)} kg',
                  () => _push(ProgressHubScreen(store: store, initialTab: 2))),
              _Shortcut(Icons.history, 'Historial', '${store.finishedLogs.length} sesiones',
                  () => _push(ProgressHubScreen(store: store, initialTab: 3))),
            ]),
            Row(children: [
              _Shortcut(Icons.menu_book_outlined, 'Biblioteca', '${store.allExercises.length} ejercicios con pictogramas',
                  () => _push(ExerciseLibraryScreen(store: store))),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text(
            'Los consejos y tiempos de descanso son estimaciones orientativas basadas en pautas generales (OMS: 150 min de actividad a la semana y 2 días de fuerza). No sustituyen el consejo de un profesional sanitario.',
            style: TextStyle(fontSize: 11, color: cs.outline),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  const _SectionTitle(this.text, this.icon);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(text, style: Theme.of(context).textTheme.titleMedium),
        ]),
      );
}

class _InsightTile extends StatelessWidget {
  final Insight i;
  final bool highlight;
  const _InsightTile(this.i, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg) = switch (i.level) {
      3 => (cs.tertiaryContainer, cs.onTertiaryContainer),
      2 => (cs.errorContainer.withValues(alpha: .7), cs.onErrorContainer),
      _ => highlight
          ? (cs.primaryContainer, cs.onPrimaryContainer)
          : (cs.surfaceContainerHigh, cs.onSurface),
    };
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i.icon, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.title, style: TextStyle(fontWeight: FontWeight.bold, color: fg)),
              const SizedBox(height: 2),
              Text(i.body, style: TextStyle(color: fg, fontSize: 13)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final String label, value, unit;
  final double progress;
  final Color color;
  const _Ring(
      {required this.label,
      required this.value,
      required this.unit,
      required this.progress,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        SizedBox(
          width: 72,
          height: 72,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                strokeWidth: 7,
                color: color,
                backgroundColor: color.withValues(alpha: .18),
                strokeCap: StrokeCap.round,
              ),
            ),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        Text(unit, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.outline)),
      ]),
    );
  }
}

class _Shortcut extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _Shortcut(this.icon, this.title, this.sub, this.onTap);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        color: cs.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: cs.primary),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(sub, style: TextStyle(fontSize: 12, color: cs.outline)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Historial ─────────────────────────

class HistoryScreen extends StatelessWidget {
  final Store store;
  final bool embedded;
  const HistoryScreen({super.key, required this.store, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final logs = store.finishedLogs.reversed.toList();
        return Scaffold(
          appBar: embedded ? null : AppBar(title: const Text('Historial')),
          body: logs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Aún no has terminado ningún entrenamiento.',
                        style: TextStyle(color: cs.outline)),
                  ),
                )
              : ListView.builder(
                  itemCount: logs.length,
                  itemBuilder: (c, i) {
                    final l = logs[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      color: cs.surfaceContainerHigh,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: cs.primaryContainer,
                          foregroundColor: cs.onPrimaryContainer,
                          child: Text('${l.effort ?? '–'}'),
                        ),
                        title: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text([
                          _cap(DateFormat("EEE d MMM · HH:mm", 'es').format(l.end!)),
                          '${l.minutes} min',
                          '${l.doneSets} series',
                          if (l.volume > 0) '${l.volume.round()} kg',
                        ].join(' · ')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => LogDetailScreen(store: store, log: l))),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class LogDetailScreen extends StatelessWidget {
  final Store store;
  final WorkoutLog log;
  const LogDetailScreen({super.key, required this.store, required this.log});

  String _set(ExerciseDef d, SetLog s) => switch (d.metric) {
        Metric.pesoReps => '${s.weight == null ? 'Sin peso' : '${fmtNum(s.weight!)} kg'} × ${s.reps ?? 0}',
        Metric.reps => '${s.reps ?? 0} repeticiones',
        Metric.tiempo => fmtSecs(s.seconds ?? 0),
        Metric.cardio => [
            if ((s.seconds ?? 0) > 0) fmtDuration(s.seconds!),
            if ((s.km ?? 0) > 0) fmtDistance(s.km!),
            if (cardioTotals([s]).pace != null) fmtPace(cardioTotals([s]).pace!),
          ].join(' · '),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (!store.logs.any((l) => l.id == log.id)) {
            return Scaffold(
                appBar: AppBar(), body: const Center(child: Text('Este entrenamiento se ha eliminado.')));
          }
          return _content(context);
        },
      );

  Widget _content(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(log.title),
        actions: [
          IconButton(
            tooltip: 'Editar: añadir o corregir ejercicios',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => logPastWorkout(context, store, existing: log),
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('¿Eliminar este entrenamiento?'),
                  content: const Text('Dejará de contar en tus récords y en el mapa muscular.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
                  ],
                ),
              );
              if (ok != true) return;
              await store.deleteLog(log);
              nav.pop();
              messenger.showSnackBar(SnackBar(
                content: const Text('Entrenamiento eliminado'),
                action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveLog(log)),
              ));
            },
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          Chip(avatar: const Icon(Icons.event, size: 18),
              label: Text(_cap(DateFormat("EEEE d 'de' MMMM, HH:mm", 'es').format(log.end!)))),
          Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text('${log.minutes} min')),
          if (log.effort != null)
            Chip(avatar: const Icon(Icons.bolt, size: 18), label: Text('Esfuerzo ${log.effort}/10')),
          if (log.volume > 0)
            Chip(avatar: const Icon(Icons.scale_outlined, size: 18), label: Text('${log.volume.round()} kg')),
        ]),
        if (log.notes.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(log.notes)),
        const SizedBox(height: 8),
        for (final e in log.exercises)
          Card(
            color: cs.surfaceContainerHigh,
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(store.exercise(e.exId).name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                for (var i = 0; i < e.sets.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      SizedBox(width: 28, child: Text('${i + 1}', style: TextStyle(color: cs.outline))),
                      Text(_set(store.exercise(e.exId), e.sets[i])),
                    ]),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ───────────────────────── Progreso por ejercicio ─────────────────────────

class ExerciseProgressScreen extends StatefulWidget {
  final Store store;
  final bool embedded;
  const ExerciseProgressScreen({super.key, required this.store, this.embedded = false});
  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  String? _id;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    final a = Analysis(store);
    final ids = a.byExercise.keys.toList()
      ..sort((x, y) => a.byExercise[y]!.length.compareTo(a.byExercise[x]!.length));
    if (ids.isNotEmpty && (_id == null || !ids.contains(_id))) _id = ids.first;

    Widget body;
    if (ids.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
              'Aquí verás tus marcas y la evolución de cada ejercicio cuando registres entrenamientos con series (pulsa «Empezar entrenamiento»).',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.outline)),
        ),
      );
    } else {
      final d = store.exercise(_id!);
      final sessions = a.byExercise[_id]!;
      final best = sessions.map((s) => s.score).reduce(max);
      final unit = switch (d.metric) {
        Metric.pesoReps => 'kg',
        Metric.reps => 'reps',
        Metric.tiempo => 's',
        Metric.cardio => sessions.any((s) => s.sets.any((x) => (x.km ?? 0) > 0)) ? 'km' : 'min',
      };
      final maxWeight = d.metric == Metric.pesoReps
          ? sessions.expand((s) => s.sets).map((s) => s.weight ?? 0).reduce(max)
          : null;
      final totalVol = sessions.fold(0.0, (acc, s) =>
          acc + s.sets.fold(0.0, (b, x) => b + (x.weight ?? 0) * (x.reps ?? 0)));
      body = ListView(padding: const EdgeInsets.all(16), children: [
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final id in ids)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(store.exercise(id).name),
                  selected: _id == id,
                  onSelected: (_) => setState(() => _id = id),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          _Stat(d.metric == Metric.pesoReps ? '1RM estimado' : 'Mejor marca',
              '${fmtNum(double.parse(best.toStringAsFixed(1)))} $unit', Icons.emoji_events),
          if (maxWeight != null) _Stat('Peso máximo', '${fmtNum(maxWeight)} kg', Icons.scale_outlined),
          _Stat('Sesiones', '${sessions.length}', Icons.event_repeat),
        ]),
        if (d.metric == Metric.pesoReps && totalVol > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Volumen total levantado: ${totalVol.round()} kg',
                style: TextStyle(fontSize: 12, color: cs.outline)),
          ),
        const SizedBox(height: 16),
        Text(d.metric == Metric.pesoReps ? 'Evolución del 1RM estimado' : 'Evolución de tu mejor marca',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        LineChart(
          unit: unit,
          points: [for (final s in sessions) ChartPoint(s.date, double.parse(s.score.toStringAsFixed(1)))],
        ),
        const SizedBox(height: 16),
        Text('Sesiones', style: Theme.of(context).textTheme.titleSmall),
        for (final s in sessions.reversed.take(12))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(_cap(DateFormat("EEE d MMM y", 'es').format(s.date))),
            subtitle: Text(s.sets.map((x) => switch (d.metric) {
                  Metric.pesoReps => '${x.weight == null ? '—' : fmtNum(x.weight!)}×${x.reps ?? 0}',
                  Metric.reps => '${x.reps ?? 0}',
                  Metric.tiempo => fmtSecs(x.seconds ?? 0),
                  Metric.cardio => '${((x.seconds ?? 0) / 60).round()}′',
                }).join('  ·  ')),
          ),
      ]);
    }
    return Scaffold(
        appBar: widget.embedded ? null : AppBar(title: const Text('Progreso por ejercicio')),
        body: body);
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _Stat(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        color: cs.surfaceContainerHigh,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(label, style: TextStyle(fontSize: 11, color: cs.outline)),
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────── Peso corporal ─────────────────────────

class WeightScreen extends StatelessWidget {
  final Store store;
  final bool embedded;
  const WeightScreen({super.key, required this.store, this.embedded = false});

  Future<void> _add(BuildContext context) async {
    final ctl = TextEditingController(
        text: store.weights.isEmpty ? '' : fmtNum(store.weights.last.kg));
    final kg = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Peso de hoy'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(suffixText: 'kg'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(c, double.tryParse(ctl.text.replaceAll(',', '.'))),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (kg != null && kg > 20 && kg < 400) {
      await store.addWeight(dateOnly(DateTime.now()), kg);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final w = store.weights;
        String? delta;
        if (w.length >= 2) {
          final from = w.lastWhere(
              (e) => DateTime.now().difference(e.date).inDays >= 28,
              orElse: () => w.first);
          final d = w.last.kg - from.kg;
          delta = '${d >= 0 ? '+' : ''}${d.toStringAsFixed(1)} kg desde ${DateFormat('d MMM', 'es').format(from.date)}';
        }
        return Scaffold(
          appBar: embedded ? null : AppBar(title: const Text('Peso corporal')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _add(context),
            icon: const Icon(Icons.add),
            label: const Text('Registrar peso'),
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
            if (w.isNotEmpty) ...[
              Text('${fmtNum(w.last.kg)} kg',
                  style: Theme.of(context).textTheme.displaySmall),
              if (delta != null) Text(delta, style: TextStyle(color: cs.primary)),
              const SizedBox(height: 16),
            ],
            LineChart(
                unit: 'kg',
                points: [for (final e in w) ChartPoint(e.date, e.kg)]),
            const SizedBox(height: 8),
            for (final e in w.reversed.take(30))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${fmtNum(e.kg)} kg'),
                subtitle: Text(_cap(DateFormat("EEEE d 'de' MMMM y", 'es').format(e.date))),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => store.deleteWeight(e),
                ),
              ),
            if (w.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Text('Registra tu peso de vez en cuando (por ejemplo, una vez por semana) para ver la tendencia.',
                    textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
              ),
          ]),
        );
      },
    );
  }
}


// ───────────────────────── Progreso y metas (pestañas deslizables) ─────────────────────────

class ProgressHubScreen extends StatelessWidget {
  final Store store;
  final int initialTab;
  const ProgressHubScreen({super.key, required this.store, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Progreso'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.flag_outlined), text: 'Metas'),
              Tab(icon: Icon(Icons.trending_up), text: 'Ejercicios'),
              Tab(icon: Icon(Icons.monitor_weight_outlined), text: 'Peso'),
              Tab(icon: Icon(Icons.history), text: 'Historial'),
            ],
          ),
        ),
        body: TabBarView(children: [
          GoalsTab(store: store),
          ExerciseProgressScreen(store: store, embedded: true),
          WeightScreen(store: store, embedded: true),
          HistoryScreen(store: store, embedded: true),
        ]),
      ),
    );
  }
}
