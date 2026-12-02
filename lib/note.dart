import 'package:flutter/material.dart';

/// Colores de nota: índice 0 = sin color (usa el tema).
const noteColors = <Color?>[
  null,
  Color(0xFFFFD54F), // amarillo
  Color(0xFFFF8A65), // coral
  Color(0xFFF06292), // rosa
  Color(0xFFBA68C8), // lila
  Color(0xFF64B5F6), // azul
  Color(0xFF4DB6AC), // verde agua
  Color(0xFF81C784), // verde
];

class NoteStep {
  String text;
  bool done;
  NoteStep(this.text, [this.done = false]);
  Map<String, dynamic> toJson() => {'t': text, 'd': done};
  factory NoteStep.fromJson(Map<String, dynamic> j) =>
      NoteStep(j['t'] as String, j['d'] as bool);
}

class Note {
  int id;
  String title;
  String body;
  bool isGoal; // objetivo (sin fecha) o idea
  bool done;
  bool pinned;
  int color;
  String? audio; // nombre del archivo de audio (en la carpeta privada)
  int audioMs;
  List<NoteStep> steps;
  DateTime created;
  DateTime updated;

  Note({
    required this.id,
    this.title = '',
    this.body = '',
    this.isGoal = false,
    this.done = false,
    this.pinned = false,
    this.color = 0,
    this.audio,
    this.audioMs = 0,
    List<NoteStep>? steps,
    DateTime? created,
    DateTime? updated,
  })  : steps = steps ?? [],
        created = created ?? DateTime.now(),
        updated = updated ?? DateTime.now();

  bool get isVoice => audio != null;
  bool get isEmpty =>
      title.trim().isEmpty && body.trim().isEmpty && steps.isEmpty && !isVoice;

  int get stepsDone => steps.where((s) => s.done).length;

  /// Texto para mostrar como título aunque no se haya escrito uno.
  String get heading {
    if (title.trim().isNotEmpty) return title.trim();
    final b = body.trim();
    if (b.isNotEmpty) return b.split('\n').first;
    if (isVoice) return 'Nota de voz';
    return isGoal ? 'Objetivo' : 'Nota';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'goal': isGoal,
        'done': done,
        'pinned': pinned,
        'color': color,
        'audio': audio,
        'audioMs': audioMs,
        'steps': steps.map((s) => s.toJson()).toList(),
        'created': created.toIso8601String(),
        'updated': updated.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: j['id'] as int,
        title: (j['title'] ?? '') as String,
        body: (j['body'] ?? '') as String,
        isGoal: (j['goal'] ?? false) as bool,
        done: (j['done'] ?? false) as bool,
        pinned: (j['pinned'] ?? false) as bool,
        color: (j['color'] ?? 0) as int,
        audio: j['audio'] as String?,
        audioMs: (j['audioMs'] ?? 0) as int,
        steps: [
          for (final s in (j['steps'] ?? []) as List)
            NoteStep.fromJson(s as Map<String, dynamic>)
        ],
        created: DateTime.parse(j['created'] as String),
        updated: DateTime.parse(j['updated'] as String),
      );

  Note copy() => Note.fromJson(toJson());
}

String fmtDuration(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
