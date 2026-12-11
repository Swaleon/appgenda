import 'package:flutter/material.dart';

import 'models.dart' show dayKey;

/// Grupos musculares (30). Un ejercicio puede trabajar varios a la vez.
enum Muscle {
  pecho,
  pechoSup,
  serrato,
  deltoidesAnt,
  deltoidesLat,
  deltoidesPost,
  manguito,
  biceps,
  braquial,
  triceps,
  antebrazos,
  extensores,
  abdomen,
  oblicuos,
  cuello,
  trapecioSup,
  trapecio,
  dorsales,
  espaldaMedia,
  lumbar,
  gluteos,
  gluteoMedio,
  flexoresCadera,
  cuadriceps,
  vastoMedial,
  isquios,
  aductores,
  gemelos,
  soleo,
  tibial,
}

const muscleNames = {
  Muscle.pecho: 'Pectoral mayor',
  Muscle.pechoSup: 'Pectoral superior',
  Muscle.serrato: 'Serrato anterior',
  Muscle.deltoidesAnt: 'Deltoides anterior',
  Muscle.deltoidesLat: 'Deltoides lateral',
  Muscle.deltoidesPost: 'Deltoides posterior',
  Muscle.manguito: 'Manguito rotador',
  Muscle.biceps: 'Bíceps',
  Muscle.braquial: 'Braquial',
  Muscle.triceps: 'Tríceps',
  Muscle.antebrazos: 'Flexores del antebrazo',
  Muscle.extensores: 'Extensores del antebrazo',
  Muscle.abdomen: 'Abdominales',
  Muscle.oblicuos: 'Oblicuos',
  Muscle.cuello: 'Cuello',
  Muscle.trapecioSup: 'Trapecio superior',
  Muscle.trapecio: 'Trapecio medio e inferior',
  Muscle.dorsales: 'Dorsales',
  Muscle.espaldaMedia: 'Romboides y redondos',
  Muscle.lumbar: 'Lumbar',
  Muscle.gluteos: 'Glúteo mayor',
  Muscle.gluteoMedio: 'Glúteo medio',
  Muscle.flexoresCadera: 'Flexores de la cadera',
  Muscle.cuadriceps: 'Cuádriceps',
  Muscle.vastoMedial: 'Vasto medial',
  Muscle.isquios: 'Isquiotibiales',
  Muscle.aductores: 'Aductores',
  Muscle.gemelos: 'Gemelos',
  Muscle.soleo: 'Sóleo',
  Muscle.tibial: 'Tibial anterior',
};

/// Horas de recuperación típicas tras una sesión "normal" (~5 series, esfuerzo 7).
const muscleBaseRecovery = {
  Muscle.pechoSup: 44,
  Muscle.serrato: 30,
  Muscle.manguito: 30,
  Muscle.braquial: 30,
  Muscle.extensores: 24,
  Muscle.cuello: 24,
  Muscle.trapecioSup: 36,
  Muscle.flexoresCadera: 36,
  Muscle.vastoMedial: 54,
  Muscle.tibial: 24,
  Muscle.pecho: 48,
  Muscle.deltoidesAnt: 36,
  Muscle.deltoidesLat: 36,
  Muscle.deltoidesPost: 30,
  Muscle.biceps: 36,
  Muscle.triceps: 36,
  Muscle.antebrazos: 24,
  Muscle.abdomen: 24,
  Muscle.oblicuos: 24,
  Muscle.trapecio: 36,
  Muscle.dorsales: 48,
  Muscle.espaldaMedia: 40,
  Muscle.lumbar: 48,
  Muscle.gluteos: 48,
  Muscle.gluteoMedio: 36,
  Muscle.cuadriceps: 60,
  Muscle.isquios: 60,
  Muscle.aductores: 48,
  Muscle.gemelos: 36,
  Muscle.soleo: 30,
};

/// Grupos de movimiento para sugerir la sesión del día.
const musclesPush = [
  Muscle.pecho,
  Muscle.pechoSup,
  Muscle.deltoidesAnt,
  Muscle.deltoidesLat,
  Muscle.triceps
];
const musclesPull = [
  Muscle.dorsales,
  Muscle.espaldaMedia,
  Muscle.trapecio,
  Muscle.trapecioSup,
  Muscle.deltoidesPost,
  Muscle.biceps
];
const musclesLegs = [
  Muscle.cuadriceps,
  Muscle.vastoMedial,
  Muscle.isquios,
  Muscle.gluteos,
  Muscle.gluteoMedio,
  Muscle.aductores,
  Muscle.gemelos,
  Muscle.soleo
];

/// Músculos pequeños o profundos que no se listan al buscar "descuidados".
const musclesMinor = {
  Muscle.antebrazos,
  Muscle.extensores,
  Muscle.aductores,
  Muscle.cuello,
  Muscle.tibial,
  Muscle.flexoresCadera,
  Muscle.serrato,
  Muscle.manguito,
  Muscle.vastoMedial,
  Muscle.braquial,
  Muscle.pechoSup,
  Muscle.trapecioSup,
};
const musclesCore = [Muscle.abdomen, Muscle.oblicuos, Muscle.lumbar];

/// Compatibilidad con ejercicios propios guardados antes (cuando "hombros" era un solo grupo).
List<Muscle> musclesFromName(String n) {
  if (n == 'hombros') {
    return [Muscle.deltoidesAnt, Muscle.deltoidesLat, Muscle.deltoidesPost];
  }
  for (final m in Muscle.values) {
    if (m.name == n) return [m];
  }
  return const [];
}

enum Metric { pesoReps, reps, tiempo, cardio }

enum ExCat {
  pecho,
  espalda,
  hombros,
  brazos,
  piernas,
  core,
  cardio,
  movilidad,
  funcional,
  personalizado,
}

const exCatNames = {
  ExCat.pecho: 'Pecho',
  ExCat.espalda: 'Espalda',
  ExCat.hombros: 'Hombros',
  ExCat.brazos: 'Brazos',
  ExCat.piernas: 'Piernas y glúteos',
  ExCat.core: 'Core',
  ExCat.cardio: 'Cardio',
  ExCat.movilidad: 'Movilidad y yoga',
  ExCat.funcional: 'Funcional',
  ExCat.personalizado: 'Míos',
};

class ExerciseDef {
  final ExCat cat;
  final String id;
  final String name;
  final Metric metric;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final String equipment;
  final String pattern; // pictograma (ver pictogram.dart)
  final double cardioK; // peso de la carga en cardio
  final bool custom;

  const ExerciseDef(this.cat, this.id, this.name, this.metric, this.primary,
      [this.secondary = const [],
      this.equipment = '',
      this.pattern = '',
      this.cardioK = 1.0,
      this.custom = false]);

  bool get isCardio => metric == Metric.cardio;

  /// Todos los músculos implicados, principales primero.
  List<Muscle> get allMuscles => [...primary, ...secondary];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'metric': metric.name,
        'primary': primary.map((m) => m.name).toList(),
        'secondary': secondary.map((m) => m.name).toList(),
      };

  factory ExerciseDef.fromJson(Map<String, dynamic> j) => ExerciseDef(
        ExCat.personalizado,
        j['id'] as String,
        j['name'] as String,
        Metric.values.byName(j['metric'] as String),
        [for (final m in j['primary'] as List) ...musclesFromName(m as String)],
        [for (final m in j['secondary'] as List) ...musclesFromName(m as String)],
        'Personalizado',
        '',
        1.0,
        true,
      );
}

/// Carga por minuto cuando solo conocemos la categoría del entrenamiento sencillo.
class CategoryLoad {
  final List<Muscle> muscles;
  final double k; // 1.0 = como correr
  final bool strength;
  const CategoryLoad(this.muscles, this.k, this.strength);
}

const _gen = [
  Muscle.pecho,
  Muscle.dorsales,
  Muscle.deltoidesAnt,
  Muscle.cuadriceps,
  Muscle.isquios,
  Muscle.abdomen
];

const categoryLoads = <String, CategoryLoad>{
  'Gimnasio': CategoryLoad(_gen, .45, true),
  'Correr': CategoryLoad(
      [Muscle.cuadriceps, Muscle.isquios, Muscle.gemelos, Muscle.soleo, Muscle.gluteos], 1.0, false),
  'Caminar': CategoryLoad([Muscle.gemelos, Muscle.soleo, Muscle.cuadriceps, Muscle.gluteos], .35, false),
  'Bici': CategoryLoad(
      [Muscle.cuadriceps, Muscle.gluteos, Muscle.gemelos, Muscle.isquios], .8, false),
  'Natación': CategoryLoad([
    Muscle.dorsales,
    Muscle.deltoidesAnt,
    Muscle.deltoidesPost,
    Muscle.pecho,
    Muscle.triceps,
    Muscle.abdomen
  ], .8, false),
  'Yoga': CategoryLoad(
      [Muscle.abdomen, Muscle.lumbar, Muscle.isquios, Muscle.deltoidesAnt], .25, false),
  'Deporte': CategoryLoad([
    Muscle.cuadriceps,
    Muscle.gemelos,
    Muscle.gluteos,
    Muscle.deltoidesAnt,
    Muscle.abdomen
  ], .6, false),
  'Otro': CategoryLoad(_gen, .45, true),
};

// ───────────────────────── Plan (modo avanzado) ─────────────────────────

class PlanItem {
  String exId;
  int sets;
  int reps;
  double? weight;
  int? seconds; // tiempo por serie (tiempo) o duración total (cardio)
  int rest; // descanso entre series, en segundos
  double? km; // cardio: distancia total (continua) o de cada serie (series)

  PlanItem({
    required this.exId,
    this.sets = 3,
    this.reps = 10,
    this.weight,
    this.seconds,
    this.rest = 90,
    this.km,
  });

  Map<String, dynamic> toJson() => {
        'ex': exId,
        'sets': sets,
        'reps': reps,
        'weight': weight,
        'secs': seconds,
        'rest': rest,
        if (km != null) 'km': km,
      };

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        exId: j['ex'] as String,
        sets: (j['sets'] ?? 3) as int,
        reps: (j['reps'] ?? 10) as int,
        weight: (j['weight'] as num?)?.toDouble(),
        seconds: j['secs'] as int?,
        rest: (j['rest'] ?? 90) as int,
        km: (j['km'] as num?)?.toDouble(),
      );
}

/// Entrenamiento diseñado por ti: nombre, tipo y ejercicios con sus series.
/// Se carga al empezar una sesión, al apuntar una pasada o al programarlo.
class WorkoutDesign {
  int id;
  String name;
  String category;
  List<PlanItem> plan;
  String notes;
  WorkoutDesign({
    required this.id,
    required this.name,
    this.category = 'Gimnasio',
    List<PlanItem>? plan,
    this.notes = '',
  }) : plan = plan ?? [];

  /// Copia independiente de los ejercicios (para no modificar el diseño al usarlo).
  List<PlanItem> planCopy() => [for (final p in plan) PlanItem.fromJson(p.toJson())];

  int get totalSets => plan.fold(0, (a, p) => a + p.sets);

  /// Minutos aproximados: series × (trabajo + descanso) y el cardio por su duración.
  int get estimatedMinutes {
    var secs = 0;
    for (final p in plan) {
      if (p.rest == 0 && (p.seconds ?? 0) > 0) {
        secs += p.seconds!;
      } else {
        secs += p.sets * ((p.seconds ?? 40) + p.rest);
      }
    }
    return (secs / 60).round().clamp(5, 300);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cat': category,
        'plan': plan.map((p) => p.toJson()).toList(),
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory WorkoutDesign.fromJson(Map<String, dynamic> j) => WorkoutDesign(
        id: j['id'] as int,
        name: j['name'] as String,
        category: (j['cat'] ?? 'Gimnasio') as String,
        plan: [for (final p in (j['plan'] ?? const []) as List) PlanItem.fromJson(p as Map<String, dynamic>)],
        notes: (j['notes'] ?? '') as String,
      );
}

class WorkoutTemplate {
  final String name;
  final IconData icon;
  final List<PlanItem> Function() items;
  const WorkoutTemplate(this.name, this.icon, this.items);
}

PlanItem _pi(String id, int sets, int reps, {int? secs, int rest = 90}) =>
    PlanItem(exId: id, sets: sets, reps: reps, seconds: secs, rest: rest);

final workoutTemplates = <WorkoutTemplate>[
  WorkoutTemplate('Pecho y tríceps', Icons.fitness_center, () => [
        _pi('press_banca', 4, 8, rest: 120),
        _pi('press_inclinado', 3, 10),
        _pi('aperturas', 3, 12, rest: 60),
        _pi('press_frances', 3, 10, rest: 60),
        _pi('ext_polea', 3, 12, rest: 60),
      ]),
  WorkoutTemplate('Espalda y bíceps', Icons.fitness_center, () => [
        _pi('dominadas', 4, 6, rest: 120),
        _pi('remo_barra', 4, 8, rest: 120),
        _pi('jalon', 3, 10),
        _pi('curl_barra', 3, 10, rest: 60),
        _pi('curl_martillo', 3, 12, rest: 60),
      ]),
  WorkoutTemplate('Pierna', Icons.directions_run, () => [
        _pi('sentadilla', 4, 8, rest: 150),
        _pi('prensa', 3, 10, rest: 120),
        _pi('peso_muerto_rumano', 3, 10, rest: 120),
        _pi('zancadas', 3, 12),
        _pi('curl_femoral', 3, 12, rest: 60),
        _pi('elev_gemelos', 4, 15, rest: 45),
      ]),
  WorkoutTemplate('Hombro y core', Icons.accessibility_new, () => [
        _pi('press_militar', 4, 8, rest: 120),
        _pi('elev_laterales', 4, 12, rest: 60),
        _pi('pajaros', 3, 15, rest: 60),
        _pi('plancha', 3, 1, secs: 45, rest: 45),
        _pi('crunch', 3, 15, rest: 45),
      ]),
  WorkoutTemplate('Cuerpo completo', Icons.bolt, () => [
        _pi('sentadilla', 3, 8, rest: 120),
        _pi('press_banca', 3, 8, rest: 120),
        _pi('remo_barra', 3, 8, rest: 120),
        _pi('press_militar', 3, 10),
        _pi('plancha', 3, 1, secs: 40, rest: 45),
      ]),
  WorkoutTemplate('Glúteo y pierna', Icons.directions_run, () => [
        _pi('hip_thrust', 4, 10, rest: 90),
        _pi('sentadilla_sumo', 3, 10, rest: 90),
        _pi('bulgara', 3, 10),
        _pi('patada_gluteo_polea', 3, 12, rest: 60),
        _pi('abduccion_maquina', 3, 15, rest: 45),
      ]),
  WorkoutTemplate('En casa sin material', Icons.home_outlined, () => [
        _pi('sentadilla_peso_corporal', 3, 15, rest: 45),
        _pi('flexiones', 3, 12, rest: 60),
        _pi('zancadas', 3, 12, rest: 45),
        _pi('puente_gluteo', 3, 15, rest: 45),
        _pi('plancha', 3, 1, secs: 40, rest: 45),
        _pi('escaladores', 3, 1, secs: 30, rest: 30),
      ]),
  WorkoutTemplate('Cardio 30 min', Icons.directions_run, () => [
        PlanItem(exId: 'correr', sets: 1, reps: 1, seconds: 30 * 60, rest: 0),
      ]),
  WorkoutTemplate('Movilidad 15 min', Icons.self_improvement, () => [
        PlanItem(exId: 'yoga', sets: 1, reps: 1, seconds: 15 * 60, rest: 0),
      ]),
];

// ───────────────────────── Registro de sesiones ─────────────────────────

class SetLog {
  double? weight;
  int? reps;
  int? seconds;
  double? km;
  bool done;
  SetLog({this.weight, this.reps, this.seconds, this.km, this.done = false});

  SetLog copy() => SetLog(
      weight: weight, reps: reps, seconds: seconds, km: km, done: done);

  Map<String, dynamic> toJson() =>
      {'w': weight, 'r': reps, 's': seconds, 'k': km, 'd': done};

  factory SetLog.fromJson(Map<String, dynamic> j) => SetLog(
        weight: (j['w'] as num?)?.toDouble(),
        reps: j['r'] as int?,
        seconds: j['s'] as int?,
        km: (j['k'] as num?)?.toDouble(),
        done: (j['d'] ?? false) as bool,
      );
}

class ExerciseLog {
  String exId;
  List<SetLog> sets;
  int rest;
  String note;
  /// Cardio: '' = continua; 'dist' = series por distancia; 'time' = series por tiempo.
  String cardioMode;
  ExerciseLog(this.exId, {List<SetLog>? sets, this.rest = 90, this.note = '', this.cardioMode = ''})
      : sets = sets ?? [];

  bool get isIntervals => cardioMode.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'ex': exId,
        'rest': rest,
        'note': note,
        if (cardioMode.isNotEmpty) 'cm': cardioMode,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  factory ExerciseLog.fromJson(Map<String, dynamic> j) => ExerciseLog(
        j['ex'] as String,
        rest: (j['rest'] ?? 90) as int,
        note: (j['note'] ?? '') as String,
        cardioMode: (j['cm'] ?? '') as String,
        sets: [
          for (final s in j['sets'] as List)
            SetLog.fromJson(s as Map<String, dynamic>)
        ],
      );
}

class WorkoutLog {
  int id;
  int? entryId; // entrada de la agenda de la que procede
  DateTime? forDay; // día de la agenda que cumple
  String title;
  String category;
  DateTime start;
  DateTime? end; // null = entrenamiento en curso
  int minutes;
  int? effort; // 1-10
  String notes;
  List<ExerciseLog> exercises;

  WorkoutLog({
    required this.id,
    this.entryId,
    this.forDay,
    this.title = 'Entrenamiento libre',
    this.category = '',
    DateTime? start,
    this.end,
    this.minutes = 0,
    this.effort,
    this.notes = '',
    List<ExerciseLog>? exercises,
  })  : start = start ?? DateTime.now(),
        exercises = exercises ?? [];

  bool get inProgress => end == null;

  int get doneSets => exercises.fold(
      0, (a, e) => a + e.sets.where((s) => s.done).length);

  double get volume => exercises.fold(0.0, (a, e) {
        return a +
            e.sets.where((s) => s.done).fold(
                0.0, (b, s) => b + (s.weight ?? 0) * (s.reps ?? 0));
      });

  Map<String, dynamic> toJson() => {
        'id': id,
        'entry': entryId,
        'day': forDay == null ? null : dayKey(forDay!),
        'title': title,
        'cat': category,
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'min': minutes,
        'effort': effort,
        'notes': notes,
        'ex': exercises.map((e) => e.toJson()).toList(),
      };

  factory WorkoutLog.fromJson(Map<String, dynamic> j) => WorkoutLog(
        id: j['id'] as int,
        entryId: j['entry'] as int?,
        forDay: j['day'] == null ? null : DateTime.parse(j['day'] as String),
        title: (j['title'] ?? 'Entrenamiento') as String,
        category: (j['cat'] ?? '') as String,
        start: DateTime.parse(j['start'] as String),
        end: j['end'] == null ? null : DateTime.parse(j['end'] as String),
        minutes: (j['min'] ?? 0) as int,
        effort: j['effort'] as int?,
        notes: (j['notes'] ?? '') as String,
        exercises: [
          for (final e in j['ex'] as List)
            ExerciseLog.fromJson(e as Map<String, dynamic>)
        ],
      );
}

class WeightEntry {
  final DateTime date;
  final double kg;
  const WeightEntry(this.date, this.kg);
  Map<String, dynamic> toJson() => {'d': dayKey(date), 'kg': kg};
  factory WeightEntry.fromJson(Map<String, dynamic> j) =>
      WeightEntry(DateTime.parse(j['d'] as String), (j['kg'] as num).toDouble());
}

// ───────────────────────── Metas ─────────────────────────

enum GoalType { sessionsPerWeek, minutesPerWeek, exerciseMark, bodyWeight, cardioDistance }

const goalTypeNames = {
  GoalType.sessionsPerWeek: 'Sesiones por semana',
  GoalType.minutesPerWeek: 'Minutos por semana',
  GoalType.exerciseMark: 'Marca en un ejercicio',
  GoalType.bodyWeight: 'Peso corporal',
  GoalType.cardioDistance: 'Kilómetros acumulados',
};

/// Qué se mide en una meta de un ejercicio de cardio.
const cardioMeasures = {
  'km': 'Distancia en una sesión',
  'min': 'Tiempo seguido',
  'pace': 'Ritmo',
  'time': 'Tiempo en una distancia',
};

const cardioMeasureHints = {
  'km': 'Ej.: correr 10 km en una sesión. Cuenta la distancia total de ese ejercicio en el día.',
  'min': 'Ej.: aguantar 45 minutos seguidos. Cuenta el tiempo total de ese ejercicio en el día.',
  'pace': 'Ej.: bajar de 5:30 min por km. Necesita sesiones con tiempo y distancia. Cuanto más bajo, mejor.',
  'time': 'Ej.: hacer 5 km en menos de 25:00. Cuenta las sesiones en las que hiciste al menos esa distancia.',
};

/// ¿En esta medida es mejor un valor más bajo? (ritmo y tiempo en una distancia)
bool lowerIsBetter(String measure) => measure == 'pace' || measure == 'time';

const goalTypeHints = {
  GoalType.sessionsPerWeek: 'Ej.: entrenar 4 días a la semana',
  GoalType.minutesPerWeek: 'Ej.: 150 min de entrenamiento a la semana (de cualquier tipo: fuerza, cardio, yoga…)',
  GoalType.exerciseMark: 'Ej.: llegar a 100 kg en press de banca',
  GoalType.bodyWeight: 'Ej.: bajar a 70 kg o subir a 80 kg',
  GoalType.cardioDistance: 'Ej.: sumar 100 km entre todas tus sesiones de cardio (correr, bici, caminar…) desde hoy',
};

const goalTypeIcons = {
  GoalType.sessionsPerWeek: Icons.event_repeat,
  GoalType.minutesPerWeek: Icons.timer_outlined,
  GoalType.exerciseMark: Icons.emoji_events_outlined,
  GoalType.bodyWeight: Icons.monitor_weight_outlined,
  GoalType.cardioDistance: Icons.route_outlined,
};

class Goal {
  int id;
  GoalType type;
  String title;
  double target;
  double baseline; // valor de partida (marca, peso…)
  DateTime start;
  DateTime? deadline;
  String? exId;
  /// Metas de cardio de un ejercicio: 'km', 'min', 'pace' (s/km) o 'time' (s en [dist] km).
  /// Vacío en las metas antiguas.
  String measure;
  double? dist;

  Goal({
    required this.id,
    required this.type,
    this.title = '',
    required this.target,
    this.baseline = 0,
    DateTime? start,
    this.deadline,
    this.exId,
    this.measure = '',
    this.dist,
  }) : start = start ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'target': target,
        'baseline': baseline,
        'start': dayKey(start),
        'deadline': deadline == null ? null : dayKey(deadline!),
        'ex': exId,
        if (measure.isNotEmpty) 'measure': measure,
        if (dist != null) 'dist': dist,
      };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] as int,
        type: GoalType.values.byName(j['type'] as String),
        title: (j['title'] ?? '') as String,
        target: (j['target'] as num).toDouble(),
        baseline: ((j['baseline'] ?? 0) as num).toDouble(),
        start: DateTime.parse(j['start'] as String),
        deadline: j['deadline'] == null ? null : DateTime.parse(j['deadline'] as String),
        exId: j['ex'] as String?,
        measure: (j['measure'] ?? '') as String,
        dist: (j['dist'] as num?)?.toDouble(),
      );
}

String fmtNum(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String fmtSecs(int s) => s >= 60
    ? '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}'
    : '$s s';
