import 'package:appgenda/analysis.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog bench(Store s, DateTime end,
    {double w = 60, int reps = 8, int sets = 4, int effort = 7}) {
  return WorkoutLog(
    id: s.newLogId(),
    title: 'Pecho',
    start: end.subtract(const Duration(minutes: 50)),
    end: end,
    minutes: 50,
    effort: effort,
    exercises: [
      ExerciseLog('press_banca', sets: [
        for (var i = 0; i < sets; i++) SetLog(weight: w, reps: reps, done: true)
      ]),
    ],
  );
}

void main() {
  final now = DateTime(2026, 11, 20, 12);

  test('sin datos: consejos de bienvenida y todo sin trabajar', () {
    final s = Store();
    final a = Analysis(s, now);
    expect(a.events, isEmpty);
    expect(a.recovery().values.every((m) => m.state == RecState.untrained), isTrue);
    expect(a.insights().length, 1);
  });

  test('un entreno de pecho reciente deja el pecho recuperándose y luego recuperado', () {
    final s = Store();
    s.logs.add(bench(s, now.subtract(const Duration(hours: 10))));
    final a = Analysis(s, now);
    final rec = a.recovery();
    expect(rec[Muscle.pecho]!.state, RecState.recovering);
    expect(rec[Muscle.triceps]!.state != RecState.untrained, isTrue); // secundario
    expect(rec[Muscle.cuadriceps]!.state, RecState.untrained);
    // pasados 4 días, recuperado
    final later = Analysis(s, now.add(const Duration(days: 4)));
    expect(later.recovery()[Muscle.pecho]!.state, RecState.recovered);
    expect(a.remainingText(rec[Muscle.pecho]!), startsWith('Listo en'));
  });

  test('más esfuerzo y más series piden más descanso', () {
    final s = Store();
    final a = Analysis(s, now);
    final suave = a.requiredHours(Muscle.pecho, 3, 5);
    final duro = a.requiredHours(Muscle.pecho, 10, 9);
    expect(duro, greaterThan(suave));
    expect(a.requiredHours(Muscle.cuadriceps, 5, 7),
        greaterThan(a.requiredHours(Muscle.abdomen, 5, 7)));
  });

  test('un entreno sencillo marcado en la agenda cuenta (correr → piernas)', () {
    final s = Store();
    final today = dateOnly(now);
    final e = Entry(
      id: 1,
      title: 'Salir a correr',
      kind: Kind.entrenamiento,
      date: today.subtract(const Duration(days: 1)),
      repeat: Repeat.diaria,
      category: 'Correr',
      duration: 40,
      times: [8 * 60],
    );
    e.doneDays.add(dayKey(today.subtract(const Duration(days: 1))));
    s.entries.add(e);
    final a = Analysis(s, now);
    expect(a.events.length, 1);
    expect(a.recovery()[Muscle.cuadriceps]!.state != RecState.untrained, isTrue);
    expect(a.recovery()[Muscle.pecho]!.state, RecState.untrained);
  });

  test('detecta récords y sugiere subir peso', () {
    final s = Store();
    s.logs.add(bench(s, now.subtract(const Duration(days: 9)), w: 60, reps: 12));
    s.logs.add(bench(s, now.subtract(const Duration(days: 3)), w: 60, reps: 12));
    final a = Analysis(s, now);
    final nuevo = bench(s, now, w: 65, reps: 10);
    final prs = a.findPRs(nuevo);
    expect(prs.single, contains('Press de banca'));
    final tips = a.insights();
    expect(tips.any((i) => i.title.startsWith('Sube peso')), isTrue);
    // sin mejora no hay récord
    expect(a.findPRs(bench(s, now, w: 50, reps: 8)), isEmpty);
  });

  test('1RM estimado (Epley)', () {
    expect(e1rm(100, 1), 100);
    expect(e1rm(100, 10), closeTo(133.3, 0.1));
  });

  test('semana: minutos y días de fuerza', () {
    final s = Store();
    s.logs.add(bench(s, DateTime(2026, 11, 16, 18)));
    s.logs.add(bench(s, DateTime(2026, 11, 18, 18)));
    final w = Analysis(s, now).week(0);
    expect(w.minutes, 100);
    expect(w.strengthDays, 2);
    expect(w.sessions, 2);
  });

  test('plan y registros sobreviven a JSON; compatibilidad con datos antiguos', () {
    final e = Entry(
      id: 3,
      title: 'Pierna',
      date: DateTime(2026, 11, 20),
      kind: Kind.entrenamiento,
      plan: [PlanItem(exId: 'sentadilla', sets: 4, reps: 8, weight: 80, rest: 120)],
    );
    final back = Entry.fromJson(e.toJson());
    expect(back.plan.single.exId, 'sentadilla');
    expect(back.plan.single.weight, 80);
    final l = bench(Store(), now);
    final lb = WorkoutLog.fromJson(l.toJson());
    expect(lb.exercises.single.sets.length, 4);
    expect(lb.volume, l.volume);
    // entrada guardada por la versión 1.1 (sin 'plan')
    final old = e.toJson()..remove('plan');
    expect(Entry.fromJson(old).plan, isEmpty);
  });

  test('sugerencia de hoy y consejos no fallan con datos variados', () {
    final s = Store();
    for (var d = 1; d <= 12; d += 2) {
      s.logs.add(bench(s, now.subtract(Duration(days: d)), w: 60 + d.toDouble()));
    }
    final a = Analysis(s, now);
    expect(a.nextWorkout().title, isNotEmpty);
    expect(a.insights().length, greaterThan(2));
    // equilibrio empuje/tirón: solo pecho → debe avisar
    expect(a.insights().any((i) => i.title.contains('empuje')), isTrue);
  });
}
