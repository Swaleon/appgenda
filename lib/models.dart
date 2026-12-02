import 'package:flutter/material.dart';

import 'workout.dart';

enum Kind { tarea, evento, entrenamiento, medicamento }

const kindLabels = {
  Kind.tarea: 'Tarea / objetivo',
  Kind.evento: 'Evento',
  Kind.entrenamiento: 'Entrenamiento',
  Kind.medicamento: 'Medicamento',
};

const kindIcons = {
  Kind.tarea: Icons.check_circle_outline,
  Kind.evento: Icons.event,
  Kind.entrenamiento: Icons.fitness_center,
  Kind.medicamento: Icons.medication_outlined,
};

const kindHints = {
  Kind.tarea: 'Algo que quieres hacer o conseguir',
  Kind.evento: 'Cita, cumpleaños, reunión…',
  Kind.entrenamiento: 'Rutina con la frecuencia que elijas',
  Kind.medicamento: 'Tomas a horas fijas con aviso',
};

/// Tipos de entrenamiento con icono.
const workoutTypes = <String, IconData>{
  'Gimnasio': Icons.fitness_center,
  'Correr': Icons.directions_run,
  'Caminar': Icons.directions_walk,
  'Bici': Icons.directions_bike,
  'Natación': Icons.pool,
  'Yoga': Icons.self_improvement,
  'Deporte': Icons.sports_soccer,
  'Otro': Icons.sports,
};

enum Repeat { ninguna, diaria, dias, intervalo, semanal, mensual, anual }

const repeatLabels = {
  Repeat.ninguna: 'No se repite',
  Repeat.diaria: 'Cada día',
  Repeat.dias: 'Días de la semana',
  Repeat.intervalo: 'Cada X días',
  Repeat.semanal: 'Cada semana',
  Repeat.mensual: 'Cada mes',
  Repeat.anual: 'Cada año',
};

const weekdayShort = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

/// Minutos de antelación del aviso. null = sin aviso.
const remindOptions = <int?, String>{
  null: 'Sin aviso',
  0: 'A la hora',
  5: '5 min antes',
  10: '10 min antes',
  30: '30 min antes',
  60: '1 hora antes',
  1440: '1 día antes',
  10080: '1 semana antes',
};

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

class Entry {
  int id;
  String title;
  String notes;
  DateTime date; // inicio (solo fecha)
  DateTime? endDate; // fin opcional (incluido)
  List<int> times; // minutos desde medianoche; vacío = todo el día
  Kind kind;
  int priority; // 0 normal, 1 alta
  int? remind; // minutos antes; null = sin aviso
  Repeat repeat;
  Set<int> weekdays; // 1=lunes..7=domingo (Repeat.dias)
  int interval; // días (Repeat.intervalo)
  String category; // tipo de entrenamiento
  int? duration; // minutos (entrenamiento)
  String dose; // dosis (medicamento)
  int? stock; // unidades restantes (medicamento)
  Set<String> doneDays;
  List<PlanItem> plan; // ejercicios (modo avanzado de entrenamientos)
  /// Cambios puntuales de día: día previsto → día en que se hace (claves dayKey).
  Map<String, String> moves;
  /// Días previstos que se saltan con motivo (no cuentan ni rompen la racha).
  Set<String> skips;

  Entry({
    required this.id,
    required this.title,
    this.notes = '',
    required this.date,
    this.endDate,
    List<int>? times,
    this.kind = Kind.tarea,
    this.priority = 0,
    this.remind,
    this.repeat = Repeat.ninguna,
    Set<int>? weekdays,
    this.interval = 2,
    this.category = '',
    this.duration,
    this.dose = '',
    this.stock,
    Set<String>? doneDays,
    List<PlanItem>? plan,
    Map<String, String>? moves,
    Set<String>? skips,
  })  : plan = plan ?? [],
        moves = moves ?? {},
        skips = skips ?? {},
        times = (times ?? [])..sort(),
        weekdays = weekdays ?? {},
        doneDays = doneDays ?? {};

  bool get repeats => repeat != Repeat.ninguna;

  IconData get icon => kind == Kind.entrenamiento
      ? (workoutTypes[category] ?? Icons.fitness_center)
      : kindIcons[kind]!;

  /// ¿Toca este día? Tiene en cuenta los cambios de día y los días saltados.
  bool occursOn(DateTime day) {
    if (moves.isEmpty && skips.isEmpty) return occursNormallyOn(day);
    final k = dayKey(day);
    if (moves.containsValue(k)) return true; // se ha movido aquí
    if (moves.containsKey(k) || skips.contains(k)) return false;
    return occursNormallyOn(day);
  }

  /// Si la sesión de [day] viene de otro día, ese día original.
  DateTime? movedFrom(DateTime day) {
    final k = dayKey(day);
    for (final e in moves.entries) {
      if (e.value == k) return DateTime.parse(e.key);
    }
    return null;
  }

  bool skippedOn(DateTime day) => skips.contains(dayKey(day));

  /// ¿Tocaba según la repetición (sin cambios puntuales)?
  bool occursNormallyOn(DateTime day) {
    final d = dateOnly(day);
    if (d.isBefore(date)) return false;
    if (endDate != null && d.isAfter(endDate!)) return false;
    switch (repeat) {
      case Repeat.ninguna:
        return d == date;
      case Repeat.diaria:
        return true;
      case Repeat.dias:
        return weekdays.contains(d.weekday);
      case Repeat.intervalo:
        return _daysBetween(date, d) % (interval < 1 ? 1 : interval) == 0;
      case Repeat.semanal:
        return _daysBetween(date, d) % 7 == 0;
      case Repeat.mensual:
        return d.day == date.day;
      case Repeat.anual:
        return d.day == date.day && d.month == date.month;
    }
  }

  /// Ocurrencias de un día: una por hora (o una sola si es de todo el día).
  List<Occurrence> occurrencesOn(DateTime day) {
    if (!occursOn(day)) return const [];
    final d = dateOnly(day);
    if (times.length <= 1) {
      return [Occurrence(this, d, times.isEmpty ? null : times.first)];
    }
    return [for (final t in times) Occurrence(this, d, t)];
  }

  String doneKey(DateTime day, int? minute) => times.length > 1
      ? '${dayKey(day)}@$minute'
      : dayKey(day);

  /// Un día cuenta como hecho si todas sus tomas/ocurrencias lo están.
  bool dayDone(DateTime day) =>
      occurrencesOn(day).every((o) => o.done) && occursOn(day);

  /// Racha: ocurrencias consecutivas completadas (hoy cuenta si ya está hecho).
  int streak() {
    if (!repeats) return 0;
    var d = dateOnly(DateTime.now());
    if (!(occursOn(d) && dayDone(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    for (var i = 0; i < 400 && !d.isBefore(date); i++) {
      if (occursOn(d)) {
        if (!dayDone(d)) break;
        n++;
      }
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'date': dayKey(date),
        'end': endDate == null ? null : dayKey(endDate!),
        'times': times,
        'kind': kind.name,
        'priority': priority,
        'remind': remind,
        'repeat': repeat.name,
        'weekdays': weekdays.toList(),
        'interval': interval,
        'category': category,
        'duration': duration,
        'dose': dose,
        'stock': stock,
        'done': doneDays.toList(),
        'plan': plan.map((p) => p.toJson()).toList(),
        if (moves.isNotEmpty) 'moves': moves,
        if (skips.isNotEmpty) 'skips': skips.toList(),
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as int,
        title: j['title'] as String,
        notes: (j['notes'] ?? '') as String,
        date: DateTime.parse(j['date'] as String),
        endDate: j['end'] == null ? null : DateTime.parse(j['end'] as String),
        // compatibilidad con la versión 1.0 (campo 'minutes')
        times: j['times'] != null
            ? List<int>.from(j['times'] as List)
            : [if (j['minutes'] != null) j['minutes'] as int],
        kind: Kind.values.byName(j['kind'] as String),
        priority: (j['priority'] ?? 0) as int,
        remind: j['remind'] as int?,
        repeat: Repeat.values.byName(j['repeat'] as String),
        weekdays: Set<int>.from((j['weekdays'] ?? []) as List),
        interval: (j['interval'] ?? 2) as int,
        category: (j['category'] ?? '') as String,
        duration: j['duration'] as int?,
        dose: (j['dose'] ?? '') as String,
        stock: j['stock'] as int?,
        doneDays: Set<String>.from(j['done'] as List),
        plan: [
          for (final p in (j['plan'] ?? []) as List)
            PlanItem.fromJson(p as Map<String, dynamic>)
        ],
        moves: ((j['moves'] ?? const {}) as Map).map((k, v) => MapEntry(k as String, v as String)),
        skips: Set<String>.from((j['skips'] ?? const []) as List),
      );

  Entry copy() => Entry.fromJson(toJson());
}

int _daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;

/// Una aparición concreta de una entrada en un día y hora.
class Occurrence {
  final Entry entry;
  final DateTime day;
  final int? minute;
  const Occurrence(this.entry, this.day, this.minute);

  bool get done => entry.doneDays.contains(entry.doneKey(day, minute));
  String? get timeLabel => minute == null ? null : hhmm(minute!);
}
