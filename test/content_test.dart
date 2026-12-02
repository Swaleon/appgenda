import 'package:appgenda/analysis.dart';
import 'package:appgenda/exercises_data.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/pictogram.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog log(Store s, DateTime end, String ex, double w, int reps, {int sets = 3}) => WorkoutLog(
      id: s.newLogId(),
      title: 'T',
      start: end.subtract(const Duration(minutes: 40)),
      end: end,
      minutes: 40,
      exercises: [
        ExerciseLog(ex, sets: [for (var i = 0; i < sets; i++) SetLog(weight: w, reps: reps, done: true)]),
      ],
    );

void main() {
  final now = DateTime(2026, 11, 20, 12);

  group('biblioteca de ejercicios', () {
    test('hay más de 300, con ids únicos', () {
      expect(builtinExercises.length, greaterThan(300));
      final ids = builtinExercises.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'ids repetidos');
    });

    test('todos tienen músculo principal y pictograma con instrucciones', () {
      for (final e in builtinExercises) {
        expect(e.primary, isNotEmpty, reason: e.id);
        expect(e.primary.toSet().intersection(e.secondary.toSet()), isEmpty, reason: '${e.id} repite músculos');
        expect(patterns.containsKey(e.pattern), isTrue, reason: '${e.id}: sin patrón "${e.pattern}"');
        expect(patternTips.containsKey(e.pattern), isTrue, reason: '${e.id}: sin texto para "${e.pattern}"');
      }
    });

    test('hay ejercicios que trabajan varios grupos musculares', () {
      final multi = builtinExercises.where((e) => e.allMuscles.length >= 3).length;
      expect(multi, greaterThan(150));
      final squat = builtinExercises.firstWhere((e) => e.id == 'sentadilla');
      expect(squat.primary, containsAll([Muscle.cuadriceps, Muscle.gluteos]));
      expect(squat.secondary, contains(Muscle.isquios));
    });

    test('las plantillas y ejercicios antiguos siguen existiendo', () {
      for (final t in workoutTemplates) {
        for (final p in t.items()) {
          expect(builtinExercise(p.exId), isNotNull, reason: '${t.name}: ${p.exId}');
        }
      }
      for (final id in ['press_banca', 'sentadilla', 'correr', 'yoga', 'plancha', 'hip_thrust']) {
        expect(builtinExercise(id), isNotNull, reason: id);
      }
    });

    test('todos los grupos musculares se trabajan en algún ejercicio', () {
      for (final m in Muscle.values) {
        expect(builtinExercises.any((e) => e.primary.contains(m)), isTrue, reason: m.name);
      }
    });

    test('ejercicios propios guardados con "hombros" se migran', () {
      final d = ExerciseDef.fromJson({
        'id': 'c1',
        'name': 'Mío',
        'metric': 'pesoReps',
        'primary': ['hombros'],
        'secondary': ['triceps'],
      });
      expect(d.primary, containsAll([Muscle.deltoidesAnt, Muscle.deltoidesLat, Muscle.deltoidesPost]));
    });
  });

  group('metas', () {
    test('sesiones por semana: progreso y racha', () {
      final s = Store();
      s.logs.add(log(s, DateTime(2026, 11, 16, 18), 'press_banca', 60, 8));
      s.logs.add(log(s, DateTime(2026, 11, 18, 18), 'press_banca', 60, 8));
      final a = Analysis(s, now);
      final p = a.goalProgress(Goal(id: 1, type: GoalType.sessionsPerWeek, target: 4));
      expect(p.current, 2);
      expect(p.pct, closeTo(.5, .001));
      expect(p.done, isFalse);
      expect(p.bars.length, 8);
      final done = a.goalProgress(Goal(id: 2, type: GoalType.sessionsPerWeek, target: 2));
      expect(done.done, isTrue);
    });

    test('marca en un ejercicio: avance respecto al punto de partida y fecha estimada', () {
      final s = Store();
      for (var i = 0; i < 5; i++) {
        s.logs.add(log(s, now.subtract(Duration(days: 28 - i * 7)), 'press_banca', 60 + i * 2.5, 8));
      }
      final a = Analysis(s, now);
      final g = Goal(id: 1, type: GoalType.exerciseMark, exId: 'press_banca', target: 80, baseline: 60);
      final p = a.goalProgress(g);
      expect(p.current, 70);
      expect(p.pct, closeTo(.5, .001));
      expect(p.eta, isNotNull);
      expect(p.eta!.isAfter(now), isTrue);
      expect(p.series.length, 5);
      final done = a.goalProgress(Goal(id: 2, type: GoalType.exerciseMark, exId: 'press_banca', target: 65, baseline: 60));
      expect(done.done, isTrue);
    });

    test('peso corporal: bajar de peso', () {
      final s = Store();
      final start = DateTime(2026, 10, 1);
      for (var i = 0; i < 6; i++) {
        s.weights.add(WeightEntry(start.add(Duration(days: i * 7)), 80 - i * .5));
      }
      final a = Analysis(s, now);
      final p = a.goalProgress(Goal(id: 1, type: GoalType.bodyWeight, target: 75, baseline: 80, start: start));
      expect(p.current, 77.5);
      expect(p.pct, closeTo(.5, .001));
      expect(p.eta, isNotNull);
      // subir de peso
      final up = a.goalProgress(Goal(id: 2, type: GoalType.bodyWeight, target: 85, baseline: 80, start: start));
      expect(up.pct, 0);
    });

    test('distancia acumulada', () {
      final s = Store();
      for (var i = 0; i < 3; i++) {
        s.logs.add(WorkoutLog(
          id: s.newLogId(),
          start: now.subtract(Duration(days: 9 - i * 3)),
          end: now.subtract(Duration(days: 9 - i * 3)).add(const Duration(minutes: 30)),
          minutes: 30,
          exercises: [
            ExerciseLog('correr', sets: [SetLog(seconds: 1800, km: 5, done: true)]),
          ],
        ));
      }
      final p = Analysis(s, now).goalProgress(
          Goal(id: 1, type: GoalType.cardioDistance, target: 30, start: now.subtract(const Duration(days: 14))));
      expect(p.current, 15);
      expect(p.pct, closeTo(.5, .001));
    });

    test('las metas sobreviven a JSON', () {
      final g = Goal(id: 5, type: GoalType.exerciseMark, exId: 'sentadilla', target: 100, baseline: 80, deadline: DateTime(2027, 3, 1));
      final back = Goal.fromJson(g.toJson());
      expect(back.exId, 'sentadilla');
      expect(back.target, 100);
      expect(back.deadline, DateTime(2027, 3, 1));
    });
  });

  group('recuperación con los músculos nuevos', () {
    test('el press de banca trabaja pecho (principal) y deltoides anterior/tríceps (secundarios)', () {
      final s = Store();
      s.logs.add(log(s, now.subtract(const Duration(hours: 6)), 'press_banca', 80, 6, sets: 5));
      final rec = Analysis(s, now).recovery();
      expect(rec[Muscle.pecho]!.state, RecState.recovering);
      expect(rec[Muscle.triceps]!.state, isNot(RecState.untrained));
      expect(rec[Muscle.deltoidesAnt]!.state, isNot(RecState.untrained));
      expect(rec[Muscle.deltoidesPost]!.state, RecState.untrained);
      expect(rec[Muscle.cuadriceps]!.state, RecState.untrained);
    });
  });
}
