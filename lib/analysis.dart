import 'dart:math';

import 'package:flutter/material.dart';

import 'charts.dart' show ChartPoint;
import 'models.dart';
import 'store.dart';
import 'workout.dart';

/// Una sesión de entrenamiento ya realizada (registrada o deducida de la agenda).
class TEvent {
  final DateTime time;
  final String title;
  final int minutes;
  final double rpe;
  final bool strength;
  final Map<Muscle, double> eff; // series efectivas por músculo
  final WorkoutLog? log;
  const TEvent(this.time, this.title, this.minutes, this.rpe, this.strength,
      this.eff, this.log);
}

enum RecState { recovering, almost, recovered, untrained }

class MuscleStatus {
  final Muscle muscle;
  final RecState state;
  final DateTime? last; // última vez trabajado de forma relevante
  final DateTime? readyAt;
  final double fraction; // 0..1
  const MuscleStatus(this.muscle, this.state, this.last, this.readyAt, this.fraction);

  Duration? remaining(DateTime now) =>
      readyAt != null && readyAt!.isAfter(now) ? readyAt!.difference(now) : null;
}

class WeekStats {
  final int minutes;
  final int sessions;
  final int strengthDays;
  final double volume;
  const WeekStats(this.minutes, this.sessions, this.strengthDays, this.volume);
}

class GoalProgress {
  final Goal goal;
  final double current;
  final double fraction; // puede pasar de 1
  final String headline;
  final String detail;
  final String unit;
  final bool done;
  final List<ChartPoint> series;
  final List<(String, double)> bars;
  final DateTime? eta;
  const GoalProgress({
    required this.goal,
    required this.current,
    required this.fraction,
    required this.headline,
    required this.detail,
    required this.unit,
    required this.done,
    this.series = const [],
    this.bars = const [],
    this.eta,
  });
  double get pct => fraction.clamp(0.0, 1.0);
}

class Insight {
  final IconData icon;
  final String title;
  final String body;
  final int level; // 0 info, 1 consejo, 2 aviso, 3 logro
  const Insight(this.icon, this.title, this.body, [this.level = 1]);
}

class ExSession {
  final DateTime date;
  final List<SetLog> sets;
  final double score;
  const ExSession(this.date, this.sets, this.score);
}

double e1rm(double w, int reps) => reps <= 1 ? w : w * (1 + min(reps, 12) / 30);

String _hoursText(Duration d) {
  final h = d.inHours;
  if (h < 1) return 'menos de 1 h';
  if (h < 36) return '$h h';
  return '${(h / 24).round()} días';
}

class Analysis {
  final Store store;
  final DateTime now;
  late final List<TEvent> events;
  late final Map<String, List<ExSession>> byExercise;

  Analysis(this.store, [DateTime? n]) : now = n ?? DateTime.now() {
    events = _buildEvents();
    byExercise = _buildHistory();
  }

  // ── Eventos ──

  static double sessionScore(ExerciseDef d, List<SetLog> sets) {
    final done = sets.where((s) => s.done).toList();
    if (done.isEmpty) return 0;
    switch (d.metric) {
      case Metric.pesoReps:
        return done
            .map((s) => s.weight == null ? 0.0 : e1rm(s.weight!, s.reps ?? 1))
            .reduce(max);
      case Metric.reps:
        return done.map((s) => (s.reps ?? 0).toDouble()).reduce(max);
      case Metric.tiempo:
        return done.map((s) => (s.seconds ?? 0).toDouble()).reduce(max);
      case Metric.cardio:
        final km = done.fold(0.0, (a, s) => a + (s.km ?? 0));
        return km > 0
            ? km
            : done.fold(0.0, (a, s) => a + (s.seconds ?? 0)) / 60;
    }
  }

  Map<Muscle, double> _loadFrom(List<ExerciseLog> exs, {bool planned = false}) {
    final eff = <Muscle, double>{};
    void add(Muscle m, double v) => eff[m] = (eff[m] ?? 0) + v;
    for (final el in exs) {
      final d = store.exercise(el.exId);
      final sets = planned ? el.sets : el.sets.where((s) => s.done).toList();
      if (sets.isEmpty) continue;
      double amount;
      if (d.isCardio) {
        final mins = sets.fold(0.0, (a, s) => a + (s.seconds ?? 0)) / 60;
        amount = mins / 8 * d.cardioK;
      } else if (d.metric == Metric.tiempo) {
        amount = sets.length * .7;
      } else {
        amount = sets.length.toDouble();
      }
      for (final m in d.primary) {
        add(m, amount);
      }
      for (final m in d.secondary) {
        add(m, amount * .5);
      }
    }
    return eff;
  }

  List<TEvent> _buildEvents() {
    final out = <TEvent>[];
    final logged = <String>{};
    for (final l in store.logs.where((l) => !l.inProgress)) {
      final eff = _loadFrom(l.exercises);
      final strength = l.exercises.any((e) {
        final m = store.exercise(e.exId).metric;
        return (m == Metric.pesoReps || m == Metric.reps) &&
            e.sets.any((s) => s.done);
      });
      out.add(TEvent(l.end!, l.title, l.minutes, (l.effort ?? 7).toDouble(),
          strength, eff, l));
      if (l.entryId != null) {
        logged.add('${l.entryId}@${dayKey(l.forDay ?? l.start)}');
      }
    }

    final today = dateOnly(now);
    for (final e in store.entries.where((e) => e.kind == Kind.entrenamiento)) {
      for (var i = 0; i < 90; i++) {
        final d = today.subtract(Duration(days: i));
        if (!e.occursOn(d) || !e.dayDone(d)) continue;
        if (logged.contains('${e.id}@${dayKey(d)}')) continue;
        final mins = e.duration ?? 45;
        var t = d.add(Duration(minutes: (e.times.isEmpty ? 12 * 60 : e.times.first) + mins));
        if (t.isAfter(now)) t = now;
        Map<Muscle, double> eff;
        bool strength;
        if (e.plan.isNotEmpty) {
          eff = _loadFrom([
            for (final p in e.plan)
              ExerciseLog(p.exId, sets: [
                for (var s = 0; s < p.sets; s++)
                  SetLog(seconds: p.seconds, reps: p.reps, done: true)
              ])
          ]);
          strength = e.plan.any((p) {
            final m = store.exercise(p.exId).metric;
            return m == Metric.pesoReps || m == Metric.reps;
          });
        } else {
          final c = categoryLoads[e.category] ?? categoryLoads['Otro']!;
          eff = {for (final m in c.muscles) m: mins / 8 * c.k};
          strength = c.strength;
        }
        out.add(TEvent(t, e.title, mins, 6, strength, eff, null));
      }
    }
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }

  Map<String, List<ExSession>> _buildHistory() {
    final map = <String, List<ExSession>>{};
    for (final l in store.finishedLogs) {
      for (final el in l.exercises) {
        final done = el.sets.where((s) => s.done).toList();
        if (done.isEmpty) continue;
        final d = store.exercise(el.exId);
        map.putIfAbsent(el.exId, () => []).add(
            ExSession(l.end!, done, sessionScore(d, done)));
      }
    }
    return map;
  }

  /// Récords que supondría [log] frente al historial anterior.
  List<String> findPRs(WorkoutLog log) {
    final out = <String>[];
    for (final el in log.exercises) {
      final done = el.sets.where((s) => s.done).toList();
      final hist = byExercise[el.exId];
      if (done.isEmpty || hist == null || hist.isEmpty) continue;
      final d = store.exercise(el.exId);
      final score = sessionScore(d, done);
      final best = hist.map((s) => s.score).reduce(max);
      if (score > best + 0.01) {
        final unit = switch (d.metric) {
          Metric.pesoReps => '${fmtNum(score)} kg (1RM estimado)',
          Metric.reps => '${score.round()} repeticiones',
          Metric.tiempo => fmtSecs(score.round()),
          Metric.cardio => '${fmtNum(double.parse(score.toStringAsFixed(1)))} ${done.any((s) => (s.km ?? 0) > 0) ? 'km' : 'min'}',
        };
        out.add('${d.name}: $unit');
      }
    }
    return out;
  }

  // ── Metas ──

  /// Valor que se persigue en un ejercicio: peso máximo, repeticiones, segundos o km.
  static double markValue(ExerciseDef d, List<SetLog> sets) {
    final done = sets.where((s) => s.done).toList();
    if (done.isEmpty) return 0;
    switch (d.metric) {
      case Metric.pesoReps:
        return done.map((s) => s.weight ?? 0).reduce(max);
      case Metric.reps:
        return done.map((s) => (s.reps ?? 0).toDouble()).reduce(max);
      case Metric.tiempo:
        return done.map((s) => (s.seconds ?? 0).toDouble()).reduce(max);
      case Metric.cardio:
        final km = done.map((s) => s.km ?? 0).reduce(max);
        return km > 0 ? km : done.fold(0.0, (a, s) => a + (s.seconds ?? 0)) / 60;
    }
  }

  /// Valor de una sesión de cardio según lo que mide la meta (null si no se puede medir).
  static double? cardioMark(List<SetLog> sets, String measure, double? dist) {
    final done = sets.where((s) => s.done).toList();
    if (done.isEmpty) return null;
    var km = 0.0, secs = 0, kmT = 0.0, secsT = 0;
    for (final s in done) {
      km += s.km ?? 0;
      secs += s.seconds ?? 0;
      if ((s.km ?? 0) > 0 && (s.seconds ?? 0) > 0) {
        kmT += s.km!;
        secsT += s.seconds!;
      }
    }
    switch (measure) {
      case 'km':
        return km > 0 ? km : null;
      case 'min':
        return secs > 0 ? secs / 60 : null;
      case 'pace':
        return kmT > 0 ? secsT / kmT : null;
      case 'time':
        if (dist == null || dist <= 0 || kmT < dist * .97) return null;
        return secsT / kmT * dist; // tiempo equivalente para esa distancia
    }
    return null;
  }

  /// Texto de un valor de cardio: "10,2 km", "45 min", "5:12 /km", "24:30".
  static String cardioText(String measure, double v) {
    String dur(int s) => s >= 3600
        ? '${s ~/ 3600}:${((s % 3600) ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}'
        : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    return switch (measure) {
      'km' => '${fmtNum(double.parse(v.toStringAsFixed(1))).replaceAll('.', ',')} km',
      'min' => '${v.round()} min',
      'pace' => '${dur(v.round())} /km',
      _ => dur(v.round()),
    };
  }

  static String markUnit(ExerciseDef d, {bool anyKm = false}) => switch (d.metric) {
        Metric.pesoReps => 'kg',
        Metric.reps => 'reps',
        Metric.tiempo => 's',
        Metric.cardio => anyKm ? 'km' : 'min',
      };

  /// Pendiente (unidades/día) por mínimos cuadrados con los últimos puntos.
  static double? _slope(List<ChartPoint> pts) {
    final p = pts.length > 8 ? pts.sublist(pts.length - 8) : pts;
    if (p.length < 3) return null;
    final t0 = p.first.x;
    final xs = [for (final e in p) e.x.difference(t0).inHours / 24.0];
    final ys = [for (final e in p) e.y];
    final n = p.length;
    final mx = xs.reduce((a, b) => a + b) / n, my = ys.reduce((a, b) => a + b) / n;
    var num = 0.0, den = 0.0;
    for (var i = 0; i < n; i++) {
      num += (xs[i] - mx) * (ys[i] - my);
      den += (xs[i] - mx) * (xs[i] - mx);
    }
    return den < 1e-9 ? null : num / den;
  }

  DateTime? _eta(List<ChartPoint> pts, double target, bool up) {
    final s = _slope(pts);
    if (s == null || (up ? s <= 0 : s >= 0)) return null;
    final days = (target - pts.last.y) / s;
    if (days < 0 || days > 3650) return null;
    return pts.last.x.add(Duration(days: days.ceil()));
  }

  GoalProgress goalProgress(Goal g) {
    final today = dateOnly(now);
    switch (g.type) {
      case GoalType.sessionsPerWeek:
      case GoalType.minutesPerWeek:
        final isMin = g.type == GoalType.minutesPerWeek;
        double val(WeekStats w) => (isMin ? w.minutes : w.sessions).toDouble();
        final cur = val(week(0));
        final monday = _monday;
        final bars = [
          for (var i = 7; i >= 0; i--)
            (i == 0 ? 'Esta' : '${monday.subtract(Duration(days: 7 * i)).day}/${monday.subtract(Duration(days: 7 * i)).month}', val(week(i)))
        ];
        var streak = 0;
        for (var i = cur >= g.target ? 0 : 1; i < 26; i++) {
          if (val(week(i)) >= g.target) {
            streak++;
          } else {
            break;
          }
        }
        final unit = isMin ? 'min' : 'sesiones';
        return GoalProgress(
          goal: g,
          current: cur,
          fraction: g.target <= 0 ? 0 : cur / g.target,
          headline: '${fmtNum(cur)} de ${fmtNum(g.target)} $unit esta semana',
          detail: cur >= g.target
              ? '¡Objetivo semanal cumplido!${streak > 1 ? ' Llevas $streak semanas seguidas.' : ''}'
              : 'Te faltan ${fmtNum(g.target - cur)} $unit.${streak > 0 ? ' Racha: $streak semanas.' : ''}',
          unit: unit,
          done: cur >= g.target,
          bars: bars,
        );
      case GoalType.exerciseMark when g.measure.isNotEmpty:
        // cardio: distancia, tiempo, ritmo o tiempo en una distancia
        final d = store.exercise(g.exId ?? '');
        final hist = byExercise[g.exId] ?? const [];
        final low = lowerIsBetter(g.measure);
        final pts = <ChartPoint>[
          for (final s in hist)
            if (cardioMark(s.sets, g.measure, g.dist) case final v?) ChartPoint(s.date, v),
        ];
        final vals = pts.map((p) => p.y);
        final best = pts.isEmpty ? null : (low ? vals.reduce(min) : vals.reduce(max));
        final base = g.baseline > 0 ? g.baseline : (pts.isEmpty ? 0.0 : pts.first.y);
        final done = best != null && (low ? best <= g.target : best >= g.target);
        double frac;
        if (best == null) {
          frac = 0;
        } else if (low) {
          frac = base <= g.target ? (done ? 1 : 0) : (base - best) / (base - g.target);
        } else {
          frac = g.target <= 0 ? 0 : best / g.target;
        }
        final eta = done ? null : _eta(pts, g.target, !low);
        final what = cardioMeasures[g.measure]!.toLowerCase();
        return GoalProgress(
          goal: g,
          current: best ?? 0,
          fraction: frac.clamp(0, 1).toDouble(),
          headline: best == null
              ? 'Objetivo: ${cardioText(g.measure, g.target)}'
              : 'Tu mejor: ${cardioText(g.measure, best)} · objetivo: ${cardioText(g.measure, g.target)}',
          detail: done
              ? '¡Meta conseguida en ${d.name}!'
              : best == null
                  ? switch (g.measure) {
                      'pace' => 'Registra sesiones de ${d.name} con tiempo y distancia para calcular tu ritmo.',
                      'time' => 'Registra una sesión de ${d.name} de al menos ${fmtNum(g.dist ?? 0)} km con su tiempo.',
                      'km' => 'Registra sesiones de ${d.name} con la distancia.',
                      _ => 'Registra sesiones de ${d.name} con el tiempo.',
                    }
                  : _etaText(eta, g.deadline,
                      pts.length < 3 ? 'Registra al menos 3 sesiones para estimar cuándo llegarás ($what).' : 'Sigue registrando para ver tu evolución.'),
          unit: switch (g.measure) { 'km' => 'km', 'min' => 'min', 'pace' => '/km', _ => '' },
          done: done,
          series: pts,
          eta: eta,
        );
      case GoalType.exerciseMark:
        final d = store.exercise(g.exId ?? '');
        final hist = byExercise[g.exId] ?? const [];
        final pts = [for (final s in hist) ChartPoint(s.date, markValue(d, s.sets))];
        final anyKm = hist.any((s) => s.sets.any((x) => (x.km ?? 0) > 0));
        final unit = markUnit(d, anyKm: anyKm);
        final best = pts.isEmpty ? g.baseline : max(g.baseline, pts.map((p) => p.y).reduce(max));
        final span = g.target - g.baseline;
        final frac = span <= 0 ? (best >= g.target ? 1.0 : 0.0) : (best - g.baseline) / span;
        final done = best >= g.target;
        final eta = done ? null : _eta(pts, g.target, true);
        return GoalProgress(
          goal: g,
          current: best,
          fraction: frac,
          headline: '${fmtNum(double.parse(best.toStringAsFixed(1)))} de ${fmtNum(g.target)} $unit',
          detail: done
              ? '¡Meta conseguida en ${d.name}!'
              : _etaText(eta, g.deadline, pts.length < 3 ? 'Registra al menos 3 sesiones para estimar cuándo llegarás.' : 'Con tu ritmo actual no se prevé mejora; prueba a progresar de forma más constante.'),
          unit: unit,
          done: done,
          series: pts,
          eta: eta,
        );
      case GoalType.bodyWeight:
        final w = [for (final e in store.weights) if (!e.date.isBefore(g.start)) ChartPoint(e.date, e.kg)];
        final all = store.weights;
        final cur = all.isEmpty ? g.baseline : all.last.kg;
        final down = g.target < g.baseline;
        final span = (g.baseline - g.target).abs();
        final moved = down ? g.baseline - cur : cur - g.baseline;
        final done = down ? cur <= g.target : cur >= g.target;
        final eta = done ? null : _eta(w, g.target, !down);
        return GoalProgress(
          goal: g,
          current: cur,
          fraction: span <= 0 ? 1 : moved / span,
          headline: '${fmtNum(cur)} kg → ${fmtNum(g.target)} kg',
          detail: done
              ? '¡Peso objetivo alcanzado!'
              : '${down ? 'Te faltan' : 'Te faltan'} ${fmtNum(double.parse((g.target - cur).abs().toStringAsFixed(1)))} kg. ${_etaText(eta, g.deadline, 'Registra tu peso con regularidad para estimar la fecha.')}',
          unit: 'kg',
          done: done,
          series: [ChartPoint(g.start, g.baseline), ...w],
          eta: eta,
        );
      case GoalType.cardioDistance:
        var total = 0.0;
        final pts = <ChartPoint>[];
        for (final l in store.finishedLogs) {
          if (l.end!.isBefore(g.start)) continue;
          if (g.deadline != null && dateOnly(l.end!).isAfter(g.deadline!)) continue;
          var km = 0.0;
          for (final e in l.exercises) {
            if (!store.exercise(e.exId).isCardio) continue;
            km += e.sets.where((s) => s.done).fold(0.0, (a, s) => a + (s.km ?? 0));
          }
          if (km > 0) {
            total += km;
            pts.add(ChartPoint(l.end!, total));
          }
        }
        final days = max(1, today.difference(g.start).inDays);
        DateTime? eta;
        if (total > 0 && total < g.target) {
          eta = today.add(Duration(days: ((g.target - total) / (total / days)).ceil()));
        }
        return GoalProgress(
          goal: g,
          current: total,
          fraction: g.target <= 0 ? 0 : total / g.target,
          headline: '${fmtNum(double.parse(total.toStringAsFixed(1)))} de ${fmtNum(g.target)} km',
          detail: total >= g.target
              ? '¡Distancia conseguida!'
              : total == 0
                  ? 'Registra tus sesiones de cardio con los kilómetros para ver tu avance.'
                  : _etaText(eta, g.deadline, ''),
          unit: 'km',
          done: total >= g.target,
          series: pts,
          eta: eta,
        );
    }
  }

  String _etaText(DateTime? eta, DateTime? deadline, String fallback) {
    if (eta == null) return fallback;
    final f = '${eta.day}/${eta.month}/${eta.year}';
    if (deadline == null) return 'A este ritmo la alcanzarás hacia el $f.';
    return eta.isAfter(deadline)
        ? 'A este ritmo llegarías hacia el $f, después de tu fecha límite: toca acelerar un poco.'
        : 'Vas por buen camino: la alcanzarías hacia el $f.';
  }

  // ── Recuperación ──

  double requiredHours(Muscle m, double eff, double rpe) {
    final base = muscleBaseRecovery[m]!.toDouble();
    final vf = 0.6 + 0.8 * min(eff, 10) / 10;
    final rf = 0.8 + 0.08 * (rpe - 5);
    return (base * vf * rf).clamp(12, 120).toDouble();
  }

  Map<Muscle, MuscleStatus> recovery() {
    final out = <Muscle, MuscleStatus>{};
    for (final m in Muscle.values) {
      DateTime? last, ready;
      double frac = 1;
      for (final e in events) {
        final eff = e.eff[m] ?? 0;
        if (eff < 0.5 || now.difference(e.time).inDays > 10) continue;
        final req = requiredHours(m, eff, e.rpe);
        final r = e.time.add(Duration(minutes: (req * 60).round()));
        if (last == null || e.time.isAfter(last)) last = e.time;
        if (ready == null || r.isAfter(ready)) {
          ready = r;
          frac = (now.difference(e.time).inMinutes / (req * 60)).clamp(0.0, 1.0);
        }
      }
      if (last == null) {
        out[m] = MuscleStatus(m, RecState.untrained, null, null, 1);
      } else if (!ready!.isAfter(now)) {
        out[m] = MuscleStatus(m, RecState.recovered, last, ready, 1);
      } else {
        out[m] = MuscleStatus(
            m, frac < .5 ? RecState.recovering : RecState.almost, last, ready, frac);
      }
    }
    return out;
  }

  /// Último día en que se trabajó de verdad cada músculo (sin límite de 10 días).
  DateTime? lastTrained(Muscle m, {double minEff = 1}) {
    for (final e in events.reversed) {
      if ((e.eff[m] ?? 0) >= minEff) return e.time;
    }
    return null;
  }

  List<String> recentExercises(Muscle m, {int days = 6}) {
    final names = <String>{};
    for (final e in events.reversed) {
      if (now.difference(e.time).inDays > days) break;
      if (e.log != null) {
        for (final el in e.log!.exercises) {
          final d = store.exercise(el.exId);
          if ((d.primary.contains(m) || d.secondary.contains(m)) &&
              el.sets.any((s) => s.done)) {
            names.add(d.name);
          }
        }
      } else if ((e.eff[m] ?? 0) > 0.5) {
        names.add(e.title);
      }
    }
    return names.toList();
  }

  // ── Semanas ──

  DateTime get _monday {
    final t = dateOnly(now);
    return t.subtract(Duration(days: t.weekday - 1));
  }

  WeekStats week(int weeksAgo) {
    final start = _monday.subtract(Duration(days: 7 * weeksAgo));
    final end = start.add(const Duration(days: 7));
    var mins = 0, sessions = 0;
    var vol = 0.0;
    final sDays = <String>{};
    for (final e in events) {
      if (e.time.isBefore(start) || !e.time.isBefore(end)) continue;
      mins += e.minutes;
      sessions++;
      if (e.strength) sDays.add(dayKey(e.time));
      vol += e.log?.volume ?? 0;
    }
    return WeekStats(mins, sessions, sDays.length, vol);
  }

  // ── Consejos ──

  static const _push = musclesPush;
  static const _pull = musclesPull;
  static const _legs = musclesLegs;
  static const _core = musclesCore;

  double _sets(Iterable<Muscle> ms, int days) {
    var t = 0.0;
    for (final e in events) {
      if (now.difference(e.time).inDays >= days) continue;
      for (final m in ms) {
        t += e.eff[m] ?? 0;
      }
    }
    return t;
  }

  /// Sugerencia del tipo de sesión para hoy.
  Insight nextWorkout() {
    final rec = recovery();
    final groups = {
      'Empuje (pecho, hombros y tríceps)': _push,
      'Tirón (espalda y bíceps)': _pull,
      'Pierna y glúteo': _legs,
      'Core y zona media': _core,
    };
    String? best;
    double bestScore = -1;
    List<Muscle> bestMs = [];
    groups.forEach((name, ms) {
      final ready = ms.every((m) =>
          rec[m]!.state == RecState.recovered || rec[m]!.state == RecState.untrained);
      if (!ready) return;
      var score = 0.0;
      for (final m in ms) {
        final l = lastTrained(m);
        score += l == null ? 14 : min(14, now.difference(l).inDays).toDouble();
      }
      score /= ms.length;
      if (name.startsWith('Pierna')) score += 1; // los grupos grandes, primero
      if (score > bestScore) {
        bestScore = score;
        best = name;
        bestMs = ms;
      }
    });
    if (best == null) {
      return const Insight(
          Icons.self_improvement,
          'Hoy toca recuperar',
          'Tus grupos principales aún se están recuperando. Un paseo, movilidad o estiramientos suaves ayudan sin cargarlos.',
          1);
    }
    final l = bestMs.map(lastTrained).whereType<DateTime>().toList();
    final detail = l.isEmpty
        ? 'Aún no los has trabajado: buen momento para empezar.'
        : 'Llevan ${now.difference(l.reduce((a, b) => a.isBefore(b) ? a : b)).inDays} días sin trabajarse y están recuperados.';
    return Insight(Icons.flash_on, 'Hoy te toca: $best', detail, 1);
  }

  List<Insight> insights() {
    final out = <Insight>[];
    if (events.isEmpty) {
      return const [
        Insight(Icons.rocket_launch, 'Empieza hoy',
            'Registra tu primer entrenamiento (pulsa «Empezar entrenamiento») y aquí verás tu progreso, descansos y consejos personalizados.', 1),
      ];
    }
    final cur = week(0), prev = week(1);
    final daysSince = dateOnly(now).difference(dateOnly(events.last.time)).inDays;
    final rec = recovery();

    out.add(nextWorkout());

    // Inactividad
    if (daysSince >= 14) {
      out.add(Insight(Icons.restart_alt, 'Retoma con calma',
          'Llevas $daysSince días sin entrenar. Vuelve con 2 sesiones suaves esta semana (al ~60 % de tus cargas) para que el cuerpo se readapte sin lesiones.', 2));
    } else if (daysSince >= 5) {
      out.add(Insight(Icons.notifications_active_outlined, 'Llevas $daysSince días sin entrenar',
          'Mantener la regularidad importa más que la intensidad: una sesión corta de 20-30 min hoy ya cuenta.', 2));
    }

    // Días seguidos
    var run = 0;
    var d = dateOnly(now);
    if (!events.any((e) => dateOnly(e.time) == d)) d = d.subtract(const Duration(days: 1));
    while (events.any((e) => dateOnly(e.time) == d)) {
      run++;
      d = d.subtract(const Duration(days: 1));
    }
    if (run >= 6) {
      out.add(Insight(Icons.hotel, 'Necesitas un día de descanso',
          'Llevas $run días seguidos entrenando. El músculo crece y se repara durante el descanso: planifica al menos 1-2 días libres por semana.', 2));
    }

    // Subida brusca de carga
    if (prev.minutes >= 60 && cur.minutes > prev.minutes * 1.3) {
      out.add(const Insight(Icons.trending_up, 'Cuidado con subir de golpe',
          'Esta semana llevas bastante más actividad que la anterior. Subir más de un 10-20 % semanal aumenta el riesgo de lesión; mantén el ritmo.', 2));
    }

    // Objetivos OMS
    const goal = 150;
    if (cur.minutes >= goal) {
      out.add(Insight(Icons.emoji_events, 'Objetivo semanal cumplido',
          '${cur.minutes} min de actividad esta semana: superas los 150 min que recomienda la OMS. ¡Sigue así!', 3));
    } else if (now.weekday >= 4 && cur.minutes < goal * .5) {
      out.add(Insight(Icons.directions_walk, 'Te faltan ${goal - cur.minutes} min esta semana',
          'La OMS recomienda 150 min de actividad moderada a la semana. Un paseo rápido de 30 min en los días que quedan te acerca.', 1));
    }
    if (now.weekday >= 4 && cur.strengthDays < 2) {
      out.add(Insight(Icons.fitness_center, 'Fuerza: ${cur.strengthDays}/2 días',
          'Se recomiendan 2 o más días de fuerza a la semana para músculo, huesos y metabolismo.', 1));
    }

    // Grupos descuidados
    if (store.weeklySessionsLast14(events) >= 3) {
      final neglected = <String>[];
      for (final m in Muscle.values) {
        if (musclesMinor.contains(m)) continue;
        final l = lastTrained(m);
        if (l == null || now.difference(l).inDays >= 14) neglected.add(muscleNames[m]!.toLowerCase());
      }
      if (neglected.isNotEmpty) {
        final legs = neglected.any((n) => n.contains('cuádriceps') || n.contains('glúteos') || n.contains('isquio'));
        out.add(Insight(Icons.accessibility_new, 'Músculos sin trabajar',
            '${neglected.take(4).join(', ')} llevan 2 semanas sin estímulo.${legs ? ' Las piernas son tu mayor masa muscular: entrenarlas mejora fuerza y metabolismo.' : ''}', 1));
      }
    }

    // Empuje / tirón
    final push = _sets(_push, 14), pull = _sets(_pull, 14);
    if (push >= 6 && push > pull * 1.5) {
      out.add(const Insight(Icons.balance, 'Equilibra empuje y tirón',
          'Trabajas mucho más pecho/hombro que espalda. Añade remos, jalones o face pulls: protege los hombros y mejora la postura.', 1));
    } else if (pull >= 6 && pull > push * 1.8) {
      out.add(const Insight(Icons.balance, 'Equilibra empuje y tirón',
          'Tu espalda recibe mucho más trabajo que el pecho y los hombros. Añade algo de press o flexiones para compensar.', 1));
    }

    // Progresión por ejercicio
    var tips = 0;
    byExercise.forEach((id, sessions) {
      if (tips >= 2 || sessions.length < 2) return;
      final def = store.exercise(id);
      if (def.metric != Metric.pesoReps) return;
      final last = sessions.last;
      final topReps = _planTopReps(id) ?? 12;
      final w = last.sets.map((s) => s.weight ?? 0).reduce(max);
      final atTop = last.sets.where((s) => (s.weight ?? 0) == w).toList();
      if (w > 0 &&
          atTop.length >= 2 &&
          atTop.every((s) => (s.reps ?? 0) >= topReps) &&
          now.difference(last.date).inDays <= 21) {
        final inc = def.primary.any((m) => _legs.contains(m)) ? 5.0 : 2.5;
        out.add(Insight(Icons.trending_up, 'Sube peso en ${def.name}',
            'Completaste todas las series con $topReps repeticiones a ${fmtNum(w)} kg. Prueba ${fmtNum(w + inc)} kg y baja a 8-10 repeticiones (sobrecarga progresiva).', 1));
        tips++;
      }
    });

    // Estancamiento
    byExercise.forEach((id, sessions) {
      if (out.where((i) => i.title.startsWith('Estancado')).isNotEmpty) return;
      if (sessions.length < 4) return;
      final lastFour = sessions.sublist(sessions.length - 4);
      final bestBefore = lastFour.first.score;
      if (lastFour.skip(1).every((s) => s.score <= bestBefore + 0.01) &&
          lastFour.last.date.difference(lastFour.first.date).inDays >= 14) {
        final def = store.exercise(id);
        out.add(Insight(Icons.pause_circle_outline, 'Estancado en ${def.name}',
            'No mejoras en 4 sesiones. Prueba una semana de descarga (−10 % de peso), cambia el rango de repeticiones o revisa el descanso y el sueño.', 1));
      }
    });

    // Récords recientes
    var prs = 0;
    byExercise.forEach((id, sessions) {
      if (prs >= 2 || sessions.length < 2) return;
      final last = sessions.last;
      if (now.difference(last.date).inDays > 7) return;
      final before = sessions.sublist(0, sessions.length - 1).map((s) => s.score).reduce(max);
      if (last.score > before + 0.01) {
        out.add(Insight(Icons.emoji_events, 'Récord en ${store.exercise(id).name}',
            'Has superado tu mejor marca. La constancia da resultados.', 3));
        prs++;
      }
    });

    // Todo recuperándose
    final ready = rec.values.where((s) => s.state == RecState.recovered || s.state == RecState.untrained).length;
    if (ready <= 3 && daysSince == 0) {
      out.add(const Insight(Icons.bedtime_outlined, 'Prioriza dormir y comer bien',
          'Hoy has cargado bastante. Dormir 7-9 h y tomar proteína (≈1,6 g por kg de peso) acelera la recuperación.', 0));
    }

    // Consejo general del día
    const wellness = [
      (Icons.local_drink_outlined, 'Hidrátate', 'Bebe agua antes, durante y después de entrenar: perder un 2 % de agua ya reduce el rendimiento.'),
      (Icons.bedtime_outlined, 'El sueño también entrena', 'Dormir 7-9 horas es cuando mejor se recupera y crece el músculo.'),
      (Icons.local_fire_department_outlined, 'Calienta siempre', '5-10 minutos de movilidad y series de aproximación reducen el riesgo de lesión.'),
      (Icons.restaurant_outlined, 'Proteína repartida', 'Repartir la proteína en 3-4 comidas al día ayuda a mantener y construir músculo.'),
      (Icons.self_improvement, 'Movilidad diaria', '10 minutos de estiramientos o yoga mejoran el rango de movimiento y la postura.'),
      (Icons.directions_walk, 'Muévete entre sesiones', 'Caminar a diario (7.000-10.000 pasos) complementa tu entrenamiento y mejora la salud del corazón.'),
      (Icons.speed, 'Técnica antes que peso', 'Sube la carga solo cuando controles todo el recorrido del ejercicio.'),
      (Icons.monitor_heart_outlined, 'Escucha a tu cuerpo', 'El cansancio muscular es normal; el dolor agudo o articular es una señal para parar y consultar.'),
    ];
    final w = wellness[now.difference(DateTime(now.year)).inDays % wellness.length];
    out.add(Insight(w.$1, w.$2, w.$3, 0));
    return out;
  }

  int? _planTopReps(String exId) {
    for (final e in store.entries) {
      for (final p in e.plan) {
        if (p.exId == exId) return p.reps;
      }
    }
    return null;
  }

  String remainingText(MuscleStatus s) {
    final r = s.remaining(now);
    return r == null ? 'Recuperado' : 'Listo en ${_hoursText(r)}';
  }
}

extension on Store {
  /// Número de sesiones en los últimos 14 días.
  int weeklySessionsLast14(List<TEvent> events) =>
      events.where((e) => DateTime.now().difference(e.time).inDays < 14).length;
}
