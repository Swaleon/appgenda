import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'analysis.dart';
import 'cardio.dart';
import 'designs_screen.dart';
import 'exercise_library.dart';
import 'pictogram.dart';
import 'models.dart';
import 'notifications.dart';
import 'store.dart';
import 'workout.dart';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

// ───────────────────────── Inicio ─────────────────────────

ExerciseLog _fromDef(Store store, ExerciseDef d,
    {int sets = 3, PlanItem? plan}) {
  final last = store.lastSets(d.id);
  if (d.isCardio) return cardioFromPlan(d.id, plan, last);
  final out = <SetLog>[];
  final n = d.isCardio ? 1 : sets;
  for (var i = 0; i < n; i++) {
    final SetLog? prev = last == null || last.isEmpty
        ? null
        : (i < last.length ? last[i] : last.last);
    out.add(switch (d.metric) {
      Metric.pesoReps => SetLog(
          weight: plan?.weight ?? prev?.weight, reps: plan?.reps ?? prev?.reps),
      Metric.reps => SetLog(reps: plan?.reps ?? prev?.reps),
      Metric.tiempo => SetLog(seconds: plan?.seconds ?? prev?.seconds),
      Metric.cardio => SetLog(seconds: plan?.seconds ?? prev?.seconds),
    });
  }
  return ExerciseLog(d.id, sets: out, rest: d.isCardio ? 0 : (plan?.rest ?? 90));
}

String _relDay(DateTime d, DateTime today) {
  final diff = d.difference(today).inDays;
  if (diff == 1) return 'para mañana';
  if (diff == -1) return 'para ayer';
  final w = DateFormat('EEEE d', 'es').format(d);
  return diff > 0 ? 'para el $w' : 'para el $w (pasado)';
}

/// Empieza (o continúa) un entrenamiento. Con [entry] se carga su plan de ejercicios.
/// Sin [entry] y con [choose], pregunta si es alguno de los programados de estos días
/// (aunque tocara otro día): así cuenta igual como hecho.
Future<void> startWorkout(BuildContext context, Store store,
    {Entry? entry, DateTime? day, bool choose = true, WorkoutDesign? design}) async {
  var log = store.draft;
  if (entry == null && design == null && log == null && choose) {
    final today = dateOnly(DateTime.now());
    final pending = [
      for (final o in store.workoutsBetween(today.subtract(const Duration(days: 3)), today.add(const Duration(days: 6))))
        if (!o.entry.dayDone(o.day)) o
    ]..sort((a, b) {
        int dist(Occurrence o) => (o.day.difference(today).inDays).abs() * 2 + (o.day.isBefore(today) ? 1 : 0);
        return dist(a).compareTo(dist(b));
      });
    if (pending.isNotEmpty || store.designs.isNotEmpty) {
      final picked = await showModalBottomSheet<Object>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
            child: ListView(shrinkWrap: true, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text('¿Qué vas a entrenar?', style: Theme.of(c).textTheme.titleMedium),
              ),
              if (pending.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text('Si haces hoy uno que tocaba otro día, se cambia de día y cuenta igual.',
                      style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.outline)),
                ),
              for (final o in pending)
                ListTile(
                  leading: Icon(o.entry.icon, color: DateUtils.isSameDay(o.day, today) ? Theme.of(c).colorScheme.primary : null),
                  title: Text(o.entry.title),
                  subtitle: Text(DateUtils.isSameDay(o.day, today)
                      ? 'Previsto para hoy'
                      : 'Previsto ${_relDay(o.day, today)} · se pasa a hoy'),
                  onTap: () => Navigator.pop(c, o),
                ),
              if (store.designs.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Text('Mis entrenamientos',
                      style: TextStyle(color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.bold)),
                ),
                for (final d in sortedDesigns(store))
                  ListTile(
                    leading: Icon(workoutTypes[d.category] ?? Icons.fitness_center),
                    title: Text(d.name),
                    subtitle: Text(designSummary(d)),
                    onTap: () => Navigator.pop(c, d),
                  ),
              ],
              ListTile(
                leading: const Icon(Icons.bolt),
                title: const Text('Entrenamiento libre'),
                subtitle: const Text('Eliges los ejercicios sobre la marcha'),
                onTap: () => Navigator.pop(c, 'free'),
              ),
            ]),
          ),
        ),
      );
      if (!context.mounted || picked == null) return;
      if (picked is WorkoutDesign) {
        return startWorkout(context, store, design: picked, choose: false);
      }
      if (picked is Occurrence) {
        final today = dateOnly(DateTime.now());
        if (!DateUtils.isSameDay(picked.day, today)) {
          await store.moveOccurrence(picked.entry, picked.day, today);
        }
        if (!context.mounted) return;
        return startWorkout(context, store, entry: picked.entry, day: today, choose: false);
      }
    }
  }
  if (log != null && !(entry != null && log.entryId == entry.id)) {
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ya tienes un entrenamiento en curso'),
        content: Text('«${log!.title}» está sin terminar.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, 'discard'),
              child: const Text('Descartarlo y empezar otro')),
          FilledButton(
              onPressed: () => Navigator.pop(c, 'resume'),
              child: const Text('Continuar ese')),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'discard') {
      await store.deleteLog(log);
      log = null;
    }
  }
  if (log == null) {
    log = WorkoutLog(
      id: store.newLogId(),
      entryId: entry?.id,
      forDay: entry == null ? null : dateOnly(day ?? DateTime.now()),
      title: entry?.title ?? design?.name ?? 'Entrenamiento libre',
      category: entry?.category ?? design?.category ?? '',
    );
    for (final p in entry?.plan ?? design?.plan ?? const <PlanItem>[]) {
      log.exercises.add(_fromDef(store, store.exercise(p.exId), sets: p.sets, plan: p));
    }
    await store.saveLog(log);
  }
  if (!context.mounted) return;
  await Navigator.push(context,
      MaterialPageRoute(builder: (_) => SessionScreen(store: store, log: log!)));
}

/// Registra a posteriori un entrenamiento ya hecho (hoy más temprano, ayer o cualquier
/// día), o edita uno guardado ([existing]) para añadir o corregir ejercicios.
Future<void> logPastWorkout(BuildContext context, Store store,
    {Entry? entry, DateTime? day, WorkoutLog? existing, WorkoutDesign? design}) async {
  if (existing != null) {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => SessionScreen(store: store, log: existing, retro: true)));
    return;
  }
  final d = dateOnly(day ?? DateTime.now());
  // si ya hay uno registrado para ese entrenamiento y día, se edita ese
  if (entry != null) {
    for (final l in store.logs) {
      if (l.entryId == entry.id && l.forDay != null && DateUtils.isSameDay(l.forDay, d)) {
        await Navigator.push(context,
            MaterialPageRoute(builder: (_) => SessionScreen(store: store, log: l, retro: true)));
        return;
      }
    }
  }
  final minute = entry != null && entry.times.isNotEmpty ? entry.times.first : 18 * 60;
  var start = DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
  if (start.isAfter(DateTime.now())) start = DateTime.now().subtract(const Duration(hours: 1));
  final log = WorkoutLog(
    id: store.newLogId(),
    entryId: entry?.id,
    forDay: entry == null ? null : d,
    title: entry?.title ?? design?.name ?? 'Entrenamiento libre',
    category: entry?.category ?? design?.category ?? '',
    start: start,
    end: start.add(Duration(minutes: entry?.duration ?? design?.estimatedMinutes ?? 60)), // ya terminado
    minutes: 0,
  );
  for (final p in entry?.plan ?? design?.plan ?? const <PlanItem>[]) {
    log.exercises.add(_fromDef(store, store.exercise(p.exId), sets: p.sets, plan: p));
  }
  if (!context.mounted) return;
  await Navigator.push(context,
      MaterialPageRoute(builder: (_) => SessionScreen(store: store, log: log, retro: true, isNew: true)));
}

/// ¿La serie tiene datos? (al registrar a posteriori cuenta como hecha)
bool _hasData(SetLog s) => (s.reps ?? 0) > 0 || (s.seconds ?? 0) > 0 || (s.km ?? 0) > 0;

// ───────────────────────── Pantalla ─────────────────────────

class SessionScreen extends StatefulWidget {
  final Store store;
  final WorkoutLog log;
  /// Registro a posteriori o edición: sin cronómetro ni descansos, con fecha y hora elegibles.
  final bool retro;
  /// Registro nuevo a posteriori: si se sale sin guardar, no se guarda nada.
  final bool isNew;
  const SessionScreen(
      {super.key, required this.store, required this.log, this.retro = false, this.isNew = false});
  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime? _restEnd;
  int _restTotal = 0;
  bool _closing = false;

  Store get store => widget.store;
  WorkoutLog get log => widget.log;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.retro) return; // sin cronómetro
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restEnd != null && !DateTime.now().isBefore(_restEnd!)) {
        _restEnd = null;
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 250), HapticFeedback.heavyImpact);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    Notifier.cancelRest();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _persist();
      if (_restEnd != null) {
        final left = _restEnd!.difference(DateTime.now()).inSeconds;
        if (left > 0) Notifier.scheduleRest(left);
      }
    } else if (s == AppLifecycleState.resumed) {
      Notifier.cancelRest();
    }
  }

  /// Durante una sesión en directo se guarda sobre la marcha. Al registrar uno nuevo a
  /// posteriori no se guarda nada hasta pulsar «Guardar».
  Future<void> _persist() async {
    if (widget.retro && widget.isNew && !_closing) return;
    await store.saveLog(log);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: log.start,
      firstDate: DateTime.now().subtract(const Duration(days: 730)),
      lastDate: DateTime.now(),
      helpText: '¿Qué día entrenaste?',
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(log.start),
      helpText: '¿A qué hora empezaste?',
    );
    if (!mounted) return;
    final time = t ?? TimeOfDay.fromDateTime(log.start);
    var start = DateTime(d.year, d.month, d.day, time.hour, time.minute);
    if (start.isAfter(DateTime.now())) start = DateTime.now();
    setState(() {
      final len = log.end?.difference(log.start) ?? const Duration(hours: 1);
      log.start = start;
      log.end = start.add(len);
      if (log.entryId == null) log.forDay = null;
    });
    _persist();
  }

  void _startRest(int secs) {
    if (secs <= 0) return;
    setState(() {
      _restTotal = secs;
      _restEnd = DateTime.now().add(Duration(seconds: secs));
    });
  }

  void _adjustRest(int delta) {
    if (_restEnd == null) return;
    setState(() {
      _restEnd = _restEnd!.add(Duration(seconds: delta));
      _restTotal = max(1, _restTotal + delta);
    });
  }

  Future<void> _addExercises() async {
    final picked = await Navigator.push<List<ExerciseDef>>(
        context,
        MaterialPageRoute(
            builder: (_) => ExerciseLibraryScreen(store: store, pick: true)));
    if (picked == null || picked.isEmpty) return;
    setState(() {
      for (final d in picked) {
        log.exercises.add(_fromDef(store, d));
      }
    });
    _persist();
  }

  /// Añade los ejercicios de uno de «Mis entrenamientos».
  Future<void> _loadDesign() async {
    final r = await pickDesign(context, store, title: 'Cargar uno de mis entrenamientos', blank: 'Cancelar');
    final d = r?.$2;
    if (d == null || !mounted) return;
    setState(() {
      for (final p in d.plan) {
        log.exercises.add(_fromDef(store, store.exercise(p.exId), sets: p.sets, plan: p));
      }
      if (log.title == 'Entrenamiento libre') {
        log.title = d.name;
        log.category = d.category;
      }
    });
    _persist();
  }

  /// Guarda los ejercicios de esta sesión como uno de «Mis entrenamientos».
  void _saveAsDesign() {
    final plan = planFromLog(log);
    if (plan.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Añade antes algún ejercicio')));
      return;
    }
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => DesignEditorScreen(
                store: store,
                initialPlan: plan,
                initialName: log.title == 'Entrenamiento libre' ? '' : log.title,
                initialCategory: log.category.isEmpty ? null : log.category)));
  }

  Future<void> _discard() async {
    if (widget.retro && widget.isNew) {
      _closing = true;
      Navigator.pop(context); // no se había guardado nada
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Descartar este entrenamiento?'),
        content: const Text('Se perderá lo que has registrado en esta sesión.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Seguir entrenando')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Descartar')),
        ],
      ),
    );
    if (ok != true) return;
    _closing = true;
    await Notifier.cancelRest();
    await store.deleteLog(log);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _finish() async {
    FocusScope.of(context).unfocus();
    if (widget.retro) {
      // a posteriori, las series que tienen datos cuentan como hechas
      for (final e in log.exercises) {
        for (final st in e.sets) {
          if (_hasData(st)) st.done = true;
        }
      }
    }
    final done = log.doneSets;
    if (done == 0) {
      if (widget.retro) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(const SnackBar(
              content: Text('Añade al menos un ejercicio con sus repeticiones, tiempo o distancia')));
        return;
      }
      await _discard();
      return;
    }
    final total = log.exercises.fold(0, (a, e) => a + e.sets.length);
    final wall = widget.retro ? 0 : DateTime.now().difference(log.start).inMinutes;
    var cardioMin = 0.0;
    for (final e in log.exercises) {
      if (store.exercise(e.exId).isCardio) {
        cardioMin += e.sets
                .where((s) => s.done)
                .fold(0, (a, s) => a + (s.seconds ?? 0)) /
            60;
      }
    }
    var suggested =
        wall >= 5 ? wall : max(cardioMin.round(), min(done * 3, 90));
    if (widget.retro && log.minutes > 0) suggested = log.minutes; // al editar, lo que ya tenía

    final res = await showModalBottomSheet<_FinishResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FinishSheet(
        minutes: max(1, suggested),
        sets: done,
        pending: total - done,
        volume: log.volume,
        effort: log.effort,
        notes: log.notes,
        retro: widget.retro,
      ),
    );
    if (res == null || !mounted) return;

    final prs = Analysis(store).findPRs(log);
    for (final e in log.exercises) {
      e.sets.removeWhere((s) => !s.done);
    }
    log.exercises.removeWhere((e) => e.sets.isEmpty);
    log
      ..end = widget.retro ? log.start.add(Duration(minutes: res.minutes)) : DateTime.now()
      ..minutes = res.minutes
      ..effort = res.effort
      ..notes = res.notes;
    _closing = true;
    await Notifier.cancelRest();
    await store.saveLog(log);
    if (log.entryId != null) {
      for (final e in store.entries.where((e) => e.id == log.entryId)) {
        await store.markEntryDone(e, log.forDay ?? dateOnly(log.start));
      }
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.emoji_events, size: 40),
        title: Text(widget.retro && !widget.isNew ? 'Cambios guardados' : '¡Entrenamiento guardado!'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            Chip(avatar: const Icon(Icons.timer_outlined, size: 18), label: Text('${log.minutes} min')),
            Chip(avatar: const Icon(Icons.repeat, size: 18), label: Text('${log.doneSets} series')),
            if (log.volume > 0)
              Chip(avatar: const Icon(Icons.scale_outlined, size: 18), label: Text('${log.volume.round()} kg')),
          ]),
          if (prs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('🏆 ${prs.length == 1 ? 'Nuevo récord' : 'Nuevos récords'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (final p in prs) Text(p, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 12),
          const Text('Mira en «Entrenamiento» cómo se recupera cada músculo.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(c), child: const Text('Genial')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  String get _elapsed {
    final d = DateTime.now().difference(log.start);
    final h = d.inHours;
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '${d.inMinutes}:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final resting = _restEnd != null;
    final left = resting ? max(0, _restEnd!.difference(DateTime.now()).inSeconds) : 0;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !_closing) _persist();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(log.title, style: const TextStyle(fontSize: 18)),
            if (widget.retro)
              InkWell(
                onTap: _pickDate,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(_cap(DateFormat("EEE d MMM, HH:mm", 'es').format(log.start)),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: cs.primary)),
                  ),
                  Icon(Icons.edit_calendar, size: 14, color: cs.primary),
                ]),
              )
            else
              Text('$_elapsed · ${log.doneSets} series',
                  style: TextStyle(fontSize: 12, color: cs.primary)),
          ]),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'discard') _discard();
                if (v == 'add') _addExercises();
                if (v == 'date') _pickDate();
                if (v == 'design') _loadDesign();
                if (v == 'save') _saveAsDesign();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'add', child: Text('Añadir ejercicio')),
                if (store.designs.isNotEmpty)
                  const PopupMenuItem(value: 'design', child: Text('Cargar uno de mis entrenamientos')),
                const PopupMenuItem(value: 'save', child: Text('Guardar como mi entrenamiento')),
                if (widget.retro) const PopupMenuItem(value: 'date', child: Text('Cambiar día u hora')),
                PopupMenuItem(
                    value: 'discard',
                    child: Text(widget.retro && widget.isNew
                        ? 'Cancelar sin guardar'
                        : widget.retro
                            ? 'Eliminar este entrenamiento'
                            : 'Descartar entrenamiento')),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(onPressed: _finish, child: Text(widget.retro ? 'Guardar' : 'Terminar')),
            ),
          ],
        ),
        body: log.exercises.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.fitness_center, size: 56, color: cs.outline.withValues(alpha: .5)),
                    const SizedBox(height: 12),
                    Text(
                        widget.retro
                            ? 'Añade los ejercicios que hiciste y apunta sus series.'
                            : 'Añade tu primer ejercicio y empieza a registrar series.',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _addExercises,
                      icon: const Icon(Icons.add),
                      label: const Text('Añadir ejercicio'),
                    ),
                    if (store.designs.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _loadDesign,
                        icon: const Icon(Icons.assignment_outlined),
                        label: const Text('Cargar uno de mis entrenamientos'),
                      ),
                    ],
                  ]),
                ),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  if (widget.retro)
                    Card(
                      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      color: cs.secondaryContainer.withValues(alpha: .6),
                      child: ListTile(
                        leading: const Icon(Icons.history_edu),
                        title: Text(widget.isNew ? 'Registrando un entrenamiento ya hecho' : 'Editando un entrenamiento'),
                        subtitle: const Text(
                            'Apunta lo que hiciste. Las series con repeticiones o tiempo cuentan como hechas al guardar; no hace falta marcarlas.'),
                      ),
                    ),
                  for (var i = 0; i < log.exercises.length; i++)
                    _ExerciseCard(
                      key: ObjectKey(log.exercises[i]),
                      store: store,
                      ex: log.exercises[i],
                      onSetDone: (d) {
                        _persist();
                        if (d && !widget.retro) _startRest(log.exercises[i].rest);
                        setState(() {});
                      },
                      onChanged: () => setState(() {}),
                      onRemove: () {
                        setState(() => log.exercises.removeAt(i));
                        _persist();
                      },
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton.icon(
                      onPressed: _addExercises,
                      icon: const Icon(Icons.add),
                      label: const Text('Añadir ejercicio'),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: resting
            ? Material(
                color: cs.secondaryContainer,
                elevation: 8,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          value: _restTotal == 0 ? 0 : left / _restTotal,
                          strokeWidth: 4,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Descanso', style: TextStyle(fontSize: 12, color: cs.onSecondaryContainer)),
                          Text(fmtSecs(left),
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: cs.onSecondaryContainer)),
                        ]),
                      ),
                      TextButton(
                          style: TextButton.styleFrom(minimumSize: const Size(44, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
                          onPressed: () => _adjustRest(-15),
                          child: const Text('−15')),
                      TextButton(
                          style: TextButton.styleFrom(minimumSize: const Size(44, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
                          onPressed: () => _adjustRest(15),
                          child: const Text('+15')),
                      FilledButton.tonal(
                          style: FilledButton.styleFrom(minimumSize: const Size(44, 40), padding: const EdgeInsets.symmetric(horizontal: 12)),
                          onPressed: () => setState(() => _restEnd = null),
                          child: const Text('Saltar')),
                    ]),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

// ───────────────────────── Tarjeta de ejercicio ─────────────────────────

class _ExerciseCard extends StatefulWidget {
  final Store store;
  final ExerciseLog ex;
  final ValueChanged<bool> onSetDone;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  const _ExerciseCard({
    super.key,
    required this.store,
    required this.ex,
    required this.onSetDone,
    required this.onChanged,
    required this.onRemove,
  });
  @override
  State<_ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<_ExerciseCard> {
  late final List<SetLog>? _prev = widget.store.lastSets(widget.ex.exId);

  String _prevText(ExerciseDef d) {
    final p = _prev;
    if (p == null || p.isEmpty) return '';
    String one(SetLog s) => switch (d.metric) {
          Metric.pesoReps => '${s.weight == null ? '—' : fmtNum(s.weight!)} kg × ${s.reps ?? '—'}',
          Metric.reps => '${s.reps ?? '—'} reps',
          Metric.tiempo => fmtSecs(s.seconds ?? 0),
          Metric.cardio => '',
        };
    if (d.isCardio) {
      final last = widget.store.lastCardio(widget.ex.exId);
      final txt = last == null ? '' : cardioSummary(last);
      return txt.isEmpty ? '' : 'Última vez: $txt';
    }
    return 'Última vez: ${p.take(4).map(one).join('  ·  ')}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ex = widget.ex;
    final d = widget.store.exercise(ex.exId);
    final prevText = _prevText(d);
    final prevSets = _prev;
    final labels = switch (d.metric) {
      Metric.pesoReps => ['KG', 'REPS'],
      Metric.reps => ['REPS'],
      Metric.tiempo => ['SEG'],
      Metric.cardio => ['MIN', 'KM'],
    };

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showExerciseDetail(context, widget.store, d),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.all(3),
                child: ExercisePictogram(def: d, size: 46, color: cs.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () => showExerciseDetail(context, widget.store, d),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(d.primary.map((m) => muscleNames[m]!).join(', '),
                      style: TextStyle(fontSize: 12, color: cs.outline)),
                  Text('Toca para ver cómo se hace',
                      style: TextStyle(fontSize: 10, color: cs.primary)),
                ]),
              ),
            ),
            PopupMenuButton<int>(
              tooltip: 'Más',
              onSelected: (v) {
                if (v == -1) {
                  widget.onRemove();
                } else {
                  setState(() => ex.rest = v);
                }
              },
              itemBuilder: (_) => [
                if (!d.isCardio)
                  for (final s in const [30, 45, 60, 90, 120, 180])
                    CheckedPopupMenuItem(
                        value: s, checked: ex.rest == s, child: Text('Descanso ${fmtSecs(s)}')),
                const PopupMenuItem(value: -1, child: Text('Quitar ejercicio')),
              ],
            ),
          ]),
          if (prevText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(prevText, style: TextStyle(fontSize: 12, color: cs.primary)),
            ),
          const SizedBox(height: 8),
          if (d.isCardio)
            CardioPanel(ex: ex, onSetDone: widget.onSetDone, onChanged: () {
              setState(() {});
              widget.onChanged();
            })
          else ...[
          Row(children: [
            const SizedBox(width: 36, child: Text('SERIE', style: TextStyle(fontSize: 10))),
            for (final l in labels)
              Expanded(
                child: Center(child: Text(l, style: const TextStyle(fontSize: 10))),
              ),
            const SizedBox(width: 48),
          ]),
          for (var i = 0; i < ex.sets.length; i++)
            Dismissible(
              key: ObjectKey(ex.sets[i]),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                color: cs.errorContainer,
                child: Icon(Icons.delete_outline, color: cs.onErrorContainer),
              ),
              onDismissed: (_) {
                setState(() => ex.sets.removeAt(i));
                widget.onChanged();
              },
              child: _SetRow(
                index: i,
                set: ex.sets[i],
                metric: d.metric,
                prev: prevSets == null || prevSets.isEmpty
                    ? null
                    : (i < prevSets.length ? prevSets[i] : prevSets.last),
                onDone: widget.onSetDone,
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  final last = ex.sets.isEmpty ? null : ex.sets.last;
                  ex.sets.add(SetLog(
                    weight: last?.weight,
                    reps: last?.reps,
                    seconds: last?.seconds,
                    km: last?.km,
                  ));
                });
                widget.onChanged();
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Añadir serie'),
            ),
          ),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text('Descanso entre series: ${fmtSecs(ex.rest)}',
                  style: TextStyle(fontSize: 11, color: cs.outline)),
            ),
          ],
        ]),
      ),
    );
  }
}

class _SetRow extends StatefulWidget {
  final int index;
  final SetLog set;
  final Metric metric;
  final SetLog? prev;
  final ValueChanged<bool> onDone;
  const _SetRow({
    required this.index,
    required this.set,
    required this.metric,
    required this.prev,
    required this.onDone,
  });
  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  late final TextEditingController _a, _b;

  SetLog get s => widget.set;

  @override
  void initState() {
    super.initState();
    _a = TextEditingController(text: _initA());
    _b = TextEditingController(text: _initB());
  }

  String _initA() => switch (widget.metric) {
        Metric.pesoReps => s.weight == null ? '' : fmtNum(s.weight!),
        Metric.reps => s.reps?.toString() ?? '',
        Metric.tiempo => s.seconds?.toString() ?? '',
        Metric.cardio => s.seconds == null ? '' : fmtNum(s.seconds! / 60),
      };

  String _initB() => switch (widget.metric) {
        Metric.pesoReps => s.reps?.toString() ?? '',
        Metric.cardio => s.km == null ? '' : fmtNum(s.km!),
        _ => '',
      };

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  double? _d(String t) => double.tryParse(t.trim().replaceAll(',', '.'));
  int? _i(String t) => int.tryParse(t.trim());

  void _readFields() {
    switch (widget.metric) {
      case Metric.pesoReps:
        s.weight = _d(_a.text);
        s.reps = _i(_b.text);
      case Metric.reps:
        s.reps = _i(_a.text);
      case Metric.tiempo:
        s.seconds = _i(_a.text);
      case Metric.cardio:
        final m = _d(_a.text);
        s.seconds = m == null ? null : (m * 60).round();
        s.km = _d(_b.text);
    }
  }

  bool get _complete => switch (widget.metric) {
        Metric.pesoReps => s.reps != null,
        Metric.reps => s.reps != null,
        Metric.tiempo => s.seconds != null,
        Metric.cardio => s.seconds != null,
      };

  void _toggle() {
    _readFields();
    if (!s.done && !_complete) {
      // si hay referencia de la última vez, la usamos
      final p = widget.prev;
      if (p != null) {
        s.weight ??= p.weight;
        s.reps ??= p.reps;
        s.seconds ??= p.seconds;
        s.km ??= p.km;
        _a.text = _initA();
        _b.text = _initB();
      }
      if (!_complete) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(widget.metric == Metric.tiempo
                ? 'Indica los segundos'
                : widget.metric == Metric.cardio
                    ? 'Indica los minutos'
                    : 'Indica las repeticiones')));
        return;
      }
    }
    HapticFeedback.lightImpact();
    setState(() => s.done = !s.done);
    widget.onDone(s.done);
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        filled: true,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = widget.prev;
    String? hintA, hintB;
    if (p != null) {
      switch (widget.metric) {
        case Metric.pesoReps:
          hintA = p.weight == null ? null : fmtNum(p.weight!);
          hintB = p.reps?.toString();
        case Metric.reps:
          hintA = p.reps?.toString();
        case Metric.tiempo:
          hintA = p.seconds?.toString();
        case Metric.cardio:
          hintA = p.seconds == null ? null : fmtNum(p.seconds! / 60);
          hintB = p.km == null ? null : fmtNum(p.km!);
      }
    }
    Widget field(TextEditingController c, String? hint, bool decimal) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              controller: c,
              enabled: !s.done,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              inputFormatters: [
                FilteringTextInputFormatter.allow(decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]')),
              ],
              onChanged: (_) => _readFields(),
              decoration: _dec(hint ?? ''),
            ),
          ),
        );

    return Container(
      color: s.done ? cs.primaryContainer.withValues(alpha: .35) : cs.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(
          width: 36,
          child: Text('${widget.index + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        switch (widget.metric) {
          Metric.pesoReps => field(_a, hintA, true),
          Metric.reps => field(_a, hintA, false),
          Metric.tiempo => field(_a, hintA, false),
          Metric.cardio => field(_a, hintA, true),
        },
        if (widget.metric == Metric.pesoReps) field(_b, hintB, false),
        if (widget.metric == Metric.cardio) field(_b, hintB, true),
        SizedBox(
          width: 48,
          child: IconButton(
            tooltip: s.done ? 'Desmarcar' : 'Serie hecha',
            onPressed: _toggle,
            icon: Icon(
              s.done ? Icons.check_circle : Icons.check_circle_outline,
              color: s.done ? cs.primary : cs.outline,
            ),
          ),
        ),
      ]),
    );
  }
}

// ───────────────────────── Cierre ─────────────────────────

class _FinishResult {
  final int minutes;
  final int effort;
  final String notes;
  const _FinishResult(this.minutes, this.effort, this.notes);
}

const _effortLabels = [
  '',
  'Muy suave',
  'Suave',
  'Ligero',
  'Moderado',
  'Algo duro',
  'Duro',
  'Muy duro',
  'Intenso',
  'Casi al límite',
  'Máximo',
];

class _FinishSheet extends StatefulWidget {
  final int minutes;
  final int sets;
  final int pending;
  final double volume;
  final int? effort;
  final String notes;
  final bool retro;
  const _FinishSheet({
    required this.minutes,
    required this.sets,
    required this.pending,
    required this.volume,
    this.effort,
    this.notes = '',
    this.retro = false,
  });
  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  late final TextEditingController _min =
      TextEditingController(text: widget.minutes.toString());
  late final _notes = TextEditingController(text: widget.notes);
  late double _effort = (widget.effort ?? 7).toDouble();

  @override
  void dispose() {
    _min.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.retro ? 'Guardar entrenamiento' : 'Terminar entrenamiento',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
              '${widget.sets} series completadas${widget.volume > 0 ? ' · ${widget.volume.round()} kg de volumen' : ''}',
              style: TextStyle(color: cs.outline)),
          if (widget.pending > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  widget.retro
                      ? 'Las ${widget.pending} series vacías (sin repeticiones ni tiempo) no se guardarán.'
                      : 'Las ${widget.pending} series sin marcar no se guardarán.',
                  style: TextStyle(fontSize: 12, color: cs.error)),
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _min,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
                labelText: widget.retro ? '¿Cuánto duró? (minutos)' : 'Duración (minutos)',
                prefixIcon: const Icon(Icons.timer_outlined)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text(widget.retro ? '¿Qué tal fue?' : '¿Qué tal ha ido?')),
            Flexible(
              child: Text('${_effort.round()}/10 · ${_effortLabels[_effort.round()]}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
            ),
          ]),
          Slider(
            value: _effort,
            min: 1,
            max: 10,
            divisions: 9,
            onChanged: (v) => setState(() => _effort = v),
          ),
          Text('Esfuerzo percibido: ayuda a calcular cuánto descanso necesitas.',
              style: TextStyle(fontSize: 12, color: cs.outline)),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Notas (opcional)', prefixIcon: Icon(Icons.notes)),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(
                  context,
                  _FinishResult(max(1, int.tryParse(_min.text) ?? widget.minutes),
                      _effort.round(), _notes.text.trim())),
              icon: const Icon(Icons.check),
              label: const Text('Guardar entrenamiento'),
            ),
          ),
        ]),
      ),
    );
  }
}
