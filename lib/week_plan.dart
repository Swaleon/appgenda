import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'designs_screen.dart';
import 'models.dart';
import 'session_screen.dart';
import 'store.dart';
import 'workout.dart';

/// "lunes 3", "hoy", "mañana", "ayer".
String dayName(DateTime d) {
  final today = dateOnly(DateTime.now());
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (diff == 0) return 'hoy';
  if (diff == 1) return 'mañana';
  if (diff == -1) return 'ayer';
  return DateFormat("EEEE d", 'es').format(d);
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Una sesión de la semana (programada, movida o saltada).
class WeekSlot {
  final Entry entry;
  final DateTime day;
  final bool skipped;
  const WeekSlot(this.entry, this.day, {this.skipped = false});
  bool get done => !skipped && entry.dayDone(day);
  DateTime? get movedFrom => entry.movedFrom(day);
}

/// Sesiones de entrenamiento de la semana de [monday] (incluidas las saltadas, para poder recuperarlas).
List<WeekSlot> weekSlots(Store store, DateTime monday) {
  final out = <WeekSlot>[];
  for (var i = 0; i < 7; i++) {
    final d = DateTime(monday.year, monday.month, monday.day + i);
    for (final e in store.entries.where((e) => e.kind == Kind.entrenamiento)) {
      if (e.occursOn(d)) {
        out.add(WeekSlot(e, d));
      } else if (e.skippedOn(d) && e.occursNormallyOn(d)) {
        out.add(WeekSlot(e, d, skipped: true));
      }
    }
  }
  return out;
}

/// Entrenamiento registrado para una sesión programada (si lo hay).
WorkoutLog? logOf(Store store, Entry e, DateTime day) {
  for (final l in store.finishedLogs) {
    if (l.entryId == e.id && DateUtils.isSameDay(l.forDay ?? l.start, day)) return l;
  }
  return null;
}

/// Elegir qué entrenamiento ya hecho registrar: día y, si había alguno programado, cuál.
Future<void> registerPastWorkout(BuildContext context, Store store) async {
  final today = dateOnly(DateTime.now());
  final days = [for (var i = 0; i < 7; i++) today.subtract(Duration(days: i))];
  final picked = await showModalBottomSheet<(DateTime, Entry?)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      final cs = Theme.of(c).colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .75),
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Text('¿Qué entrenamiento quieres apuntar?', style: Theme.of(c).textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Elige el día. Si tenías uno programado, se marcará como hecho con sus ejercicios.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),
            for (final d in days) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 2),
                child: Text(_cap(dayName(d)),
                    style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
              ),
              for (final o in store.workoutsBetween(d, d))
                ListTile(
                  dense: true,
                  leading: Icon(o.entry.dayDone(d) ? Icons.check_circle : o.entry.icon,
                      color: o.entry.dayDone(d) ? cs.primary : null),
                  title: Text(o.entry.title),
                  subtitle: Text(logOf(store, o.entry, d) != null
                      ? 'Ya registrado: ver o editar'
                      : o.entry.dayDone(d)
                          ? 'Marcado como hecho, sin ejercicios'
                          : 'Programado'),
                  onTap: () => Navigator.pop(c, (d, o.entry)),
                ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.bolt),
                title: const Text('Entrenamiento libre'),
                onTap: () => Navigator.pop(c, (d, null)),
              ),
            ],
            TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: c,
                  initialDate: today.subtract(const Duration(days: 7)),
                  firstDate: today.subtract(const Duration(days: 730)),
                  lastDate: today,
                );
                if (d != null && c.mounted) Navigator.pop(c, (dateOnly(d), null));
              },
              icon: const Icon(Icons.event),
              label: const Text('Otra fecha (entrenamiento libre)'),
            ),
          ]),
        ),
      );
    },
  );
  if (picked == null || !context.mounted) return;
  final (day, entry) = picked;
  WorkoutDesign? design;
  if (entry == null && store.designs.isNotEmpty) {
    final r = await pickDesign(context, store);
    if (r == null || !context.mounted) return;
    design = r.$2;
  }
  await logPastWorkout(context, store,
      entry: entry, day: day, design: design, existing: entry == null ? null : logOf(store, entry, day));
}

// ───────────────────────── Tarjeta «Tu semana» ─────────────────────────

class WeekPlanCard extends StatefulWidget {
  final Store store;
  const WeekPlanCard({super.key, required this.store});
  @override
  State<WeekPlanCard> createState() => _WeekPlanCardState();
}

class _WeekPlanCardState extends State<WeekPlanCard> {
  int _offset = 0; // semanas respecto a la actual

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    final today = dateOnly(DateTime.now());
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1) + 7 * _offset);
    final slots = weekSlots(store, monday);
    final done = slots.where((s) => s.done).length;
    final planned = slots.where((s) => !s.skipped).length;
    final fmt = DateFormat('d MMM', 'es');
    final title = _offset == 0
        ? 'Tu semana'
        : _offset == 1
            ? 'La semana que viene'
            : _offset == -1
                ? 'La semana pasada'
                : '${fmt.format(monday)} – ${fmt.format(monday.add(const Duration(days: 6)))}';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconButton(
              tooltip: 'Semana anterior',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() => _offset--),
            ),
            Expanded(
              child: Column(children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                if (planned > 0)
                  Text('$done de $planned hechos', style: TextStyle(fontSize: 12, color: cs.outline)),
              ]),
            ),
            IconButton(
              tooltip: 'Semana siguiente',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(() => _offset++),
            ),
          ]),
          // tira de días
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _DayDot(
                  day: monday.add(Duration(days: i)),
                  slots: slots.where((s) => DateUtils.isSameDay(s.day, monday.add(Duration(days: i)))).toList(),
                )),
            ]),
          ),
          const SizedBox(height: 6),
          if (slots.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'No hay entrenamientos programados esta semana. Prográmalos con el botón «Programar» y aquí podrás moverlos de día o intercambiarlos.',
                style: TextStyle(fontSize: 12, color: cs.outline),
              ),
            ),
          for (final s in slots)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              onTap: () => showSlotActions(context, store, s),
              leading: Icon(
                s.skipped
                    ? Icons.block
                    : s.done
                        ? Icons.check_circle
                        : s.entry.icon,
                color: s.skipped
                    ? cs.outline
                    : s.done
                        ? cs.primary
                        : (DateUtils.isSameDay(s.day, today) ? cs.tertiary : cs.onSurfaceVariant),
              ),
              title: Text(s.entry.title,
                  style: TextStyle(
                    decoration: s.skipped ? TextDecoration.lineThrough : null,
                    color: s.skipped ? cs.outline : null,
                  )),
              subtitle: Text(
                [
                  _cap(dayName(s.day)),
                  if (s.movedFrom != null) 'movido desde el ${DateFormat('EEEE', 'es').format(s.movedFrom!)}',
                  if (s.skipped) 'saltado',
                  if (s.done) 'hecho',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: s.movedFrom != null ? cs.tertiary : cs.outline),
              ),
              trailing: Icon(Icons.more_horiz, color: cs.outline),
            ),
          if (slots.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: Text('Toca un entrenamiento para cambiarlo de día, intercambiarlo con otro o saltarlo.',
                  style: TextStyle(fontSize: 11, color: cs.outline)),
            ),
        ]),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  final DateTime day;
  final List<WeekSlot> slots;
  const _DayDot({required this.day, required this.slots});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isToday = DateUtils.isSameDay(day, DateTime.now());
    final active = slots.where((s) => !s.skipped).toList();
    final allDone = active.isNotEmpty && active.every((s) => s.done);
    final moved = slots.any((s) => s.movedFrom != null);
    return Column(children: [
      Text(DateFormat('EEEEE', 'es').format(day).toUpperCase(),
          style: TextStyle(fontSize: 11, color: isToday ? cs.primary : cs.outline, fontWeight: isToday ? FontWeight.bold : null)),
      const SizedBox(height: 2),
      Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: allDone
              ? cs.primary
              : active.isNotEmpty
                  ? cs.primaryContainer
                  : Colors.transparent,
          border: isToday ? Border.all(color: cs.primary, width: 2) : null,
        ),
        child: allDone
            ? Icon(Icons.check, size: 16, color: cs.onPrimary)
            : Text('${day.day}',
                style: TextStyle(fontSize: 12, color: active.isNotEmpty ? cs.onPrimaryContainer : cs.onSurfaceVariant)),
      ),
      SizedBox(
        height: 8,
        child: moved ? Icon(Icons.swap_horiz, size: 8, color: cs.tertiary) : null,
      ),
    ]);
  }
}

// ───────────────────────── Acciones de una sesión ─────────────────────────

Future<void> showSlotActions(BuildContext context, Store store, WeekSlot s) async {
  final today = dateOnly(DateTime.now());
  final isToday = DateUtils.isSameDay(s.day, today);
  final e = s.entry;
  final messenger = ScaffoldMessenger.of(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
       child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(children: [
            Text(e.title, style: Theme.of(c).textTheme.titleMedium, textAlign: TextAlign.center),
            Text(
              [
                _cap(dayName(s.day)),
                if (s.movedFrom != null) 'movido desde el ${DateFormat('EEEE d', 'es').format(s.movedFrom!)}',
                if (s.skipped) 'saltado',
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.outline),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        if (s.skipped)
          ListTile(
            leading: const Icon(Icons.undo),
            title: const Text('Recuperarlo'),
            subtitle: const Text('Vuelve a contar como previsto ese día'),
            onTap: () => Navigator.pop(c, 'restore'),
          )
        else ...[
          if (!s.done)
            ListTile(
              leading: const Icon(Icons.play_arrow),
              title: Text(isToday ? 'Empezar ahora' : 'Hacerlo hoy y empezar'),
              subtitle: isToday ? null : Text('Se mueve del ${dayName(s.day)} a hoy'),
              onTap: () => Navigator.pop(c, 'start'),
            ),
          if (!s.day.isAfter(today))
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: Text(logOf(store, e, s.day) != null
                  ? 'Ver o editar los ejercicios que hice'
                  : s.done
                      ? 'Apuntar los ejercicios que hice'
                      : 'Ya lo hice: apuntar los ejercicios'),
              subtitle: logOf(store, e, s.day) != null
                  ? null
                  : const Text('Series, pesos y tiempos, aunque haya pasado tiempo'),
              onTap: () => Navigator.pop(c, 'log'),
            ),
          ListTile(
            leading: Icon(s.done ? Icons.remove_done : Icons.check),
            title: Text(s.done ? 'Desmarcar como hecho' : 'Marcar como hecho (sin detalles)'),
            onTap: () => Navigator.pop(c, 'done'),
          ),
          if (!s.done || s.day.isAfter(today.subtract(const Duration(days: 1))))
            ListTile(
              leading: const Icon(Icons.event_repeat),
              title: const Text('Cambiar de día'),
              subtitle: const Text('Si ese día ya tienes otro, podrás intercambiarlos'),
              onTap: () => Navigator.pop(c, 'move'),
            ),
          if (!s.done)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('Intercambiar con otro entrenamiento'),
              onTap: () => Navigator.pop(c, 'swap'),
            ),
          if (!s.done)
            ListTile(
              leading: const Icon(Icons.block),
              title: const Text('Saltar este día'),
              subtitle: const Text('No cuenta como fallado ni rompe tu racha'),
              onTap: () => Navigator.pop(c, 'skip'),
            ),
          if (s.movedFrom != null)
            ListTile(
              leading: const Icon(Icons.undo),
              title: Text('Devolverlo al ${DateFormat('EEEE d', 'es').format(s.movedFrom!)}'),
              onTap: () => Navigator.pop(c, 'restore'),
            ),
        ],
       ]),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case 'log':
      final existing = logOf(store, e, s.day);
      await logPastWorkout(context, store, entry: e, day: s.day, existing: existing);
    case 'restore':
      await store.restoreOccurrence(e, s.day);
    case 'done':
      for (final o in e.occurrencesOn(s.day)) {
        await store.toggle(o);
      }
    case 'skip':
      await store.skipOccurrence(e, s.day);
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          content: Text('«${e.title}» del ${dayName(s.day)} saltado'),
          action: SnackBarAction(label: 'Deshacer', onPressed: () => store.restoreOccurrence(e, s.day)),
        ));
    case 'start':
      if (!isToday) await moveWorkout(context, store, e, s.day, today, ask: true);
      if (context.mounted) await startWorkout(context, store, entry: e, day: today, choose: false);
    case 'move':
      final to = await pickWorkoutDay(context, store, e, s.day);
      if (to != null && context.mounted) await moveWorkout(context, store, e, s.day, to, ask: true);
    case 'swap':
      final other = await pickOtherWorkout(context, store, s);
      if (other != null && context.mounted) {
        await store.swapOccurrences(e, s.day, other.entry, other.day);
        messenger
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: Text('Intercambiados: «${e.title}» el ${dayName(other.day)} y «${other.entry.title}» el ${dayName(s.day)}'),
            action: SnackBarAction(
                label: 'Deshacer',
                onPressed: () => store.swapOccurrences(e, other.day, other.entry, s.day)),
          ));
      }
  }
}

/// Mueve una sesión a otro día. Si ese día hay otro entrenamiento pendiente y [ask],
/// pregunta si se intercambian.
Future<void> moveWorkout(BuildContext context, Store store, Entry e, DateTime from, DateTime to,
    {bool ask = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  final others = [
    for (final o in store.workoutsBetween(to, to))
      if (o.entry.id != e.id && !o.entry.dayDone(to)) o
  ];
  if (ask && others.isNotEmpty) {
    final other = others.first;
    final swap = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.swap_horiz),
        title: Text('El ${dayName(to)} ya tienes «${other.entry.title}»'),
        content: Text('¿Lo pasas al ${dayName(from)} (intercambiarlos) o dejas los dos el ${dayName(to)}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Dejar los dos')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Intercambiar')),
        ],
      ),
    );
    if (swap == null) return;
    if (swap) {
      await store.swapOccurrences(e, from, other.entry, to);
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          content: Text('Intercambiados: «${e.title}» el ${dayName(to)} y «${other.entry.title}» el ${dayName(from)}'),
          action: SnackBarAction(label: 'Deshacer', onPressed: () => store.swapOccurrences(e, to, other.entry, from)),
        ));
      return;
    }
  }
  await store.moveOccurrence(e, from, to);
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text('«${e.title}» movido al ${dayName(to)}'),
      action: SnackBarAction(label: 'Deshacer', onPressed: () => store.moveOccurrence(e, to, from)),
    ));
}

/// Elegir un día (esta semana y la siguiente) para mover una sesión.
Future<DateTime?> pickWorkoutDay(BuildContext context, Store store, Entry e, DateTime from) {
  final today = dateOnly(DateTime.now());
  // unos días antes (para registrar algo que ya hiciste) y casi dos semanas después
  var start = DateTime(from.year, from.month, from.day - 3);
  final earliest = today.subtract(const Duration(days: 7));
  if (start.isBefore(earliest)) start = earliest;
  final days = [for (var i = 0; i < 14; i++) DateTime(start.year, start.month, start.day + i)];
  return showModalBottomSheet<DateTime>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      final cs = Theme.of(c).colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('¿A qué día pasas «${e.title}»?', style: Theme.of(c).textTheme.titleMedium),
            ),
            for (final d in days)
              if (!DateUtils.isSameDay(d, from))
                Builder(builder: (_) {
                  final already = e.occursOn(d);
                  final there = [
                    for (final o in store.workoutsBetween(d, d))
                      if (o.entry.id != e.id) o.entry.title
                  ];
                  return ListTile(
                    dense: true,
                    enabled: !already,
                    leading: Icon(DateUtils.isSameDay(d, today) ? Icons.today : Icons.calendar_today_outlined,
                        color: DateUtils.isSameDay(d, today) ? cs.primary : null),
                    title: Text(_cap(dayName(d))),
                    subtitle: Text(already
                        ? 'Ya toca ese día'
                        : there.isEmpty
                            ? 'Libre'
                            : 'Tienes: ${there.join(', ')}'),
                    onTap: () => Navigator.pop(c, d),
                  );
                }),
            TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: c,
                  initialDate: from,
                  firstDate: today.subtract(const Duration(days: 60)),
                  lastDate: today.add(const Duration(days: 365)),
                );
                if (d != null && c.mounted) Navigator.pop(c, dateOnly(d));
              },
              icon: const Icon(Icons.event),
              label: const Text('Otra fecha'),
            ),
          ]),
        ),
      );
    },
  );
}

/// Elegir con qué otra sesión (±7 días) intercambiar.
Future<WeekSlot?> pickOtherWorkout(BuildContext context, Store store, WeekSlot s) {
  final from = s.day.subtract(const Duration(days: 7));
  final to = s.day.add(const Duration(days: 7));
  final options = [
    for (final o in store.workoutsBetween(from, to))
      if (!(o.entry.id == s.entry.id) && !o.entry.dayDone(o.day) && !DateUtils.isSameDay(o.day, s.day)) WeekSlot(o.entry, o.day)
  ];
  return showModalBottomSheet<WeekSlot>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text('Intercambiar «${s.entry.title}» (${dayName(s.day)}) con…',
              style: Theme.of(c).textTheme.titleMedium),
        ),
        if (options.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No hay otros entrenamientos pendientes cerca de ese día.'),
          ),
        for (final o in options)
          ListTile(
            leading: Icon(o.entry.icon),
            title: Text(o.entry.title),
            subtitle: Text(_cap(dayName(o.day))),
            onTap: () => Navigator.pop(c, o),
          ),
      ]),
    ),
  );
}
