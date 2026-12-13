import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'debts.dart';
import 'models.dart';
import 'media.dart';
import 'note.dart';
import 'notifications.dart';
import 'exercises_data.dart';
import 'workout.dart';

/// Una copia automática guardada en el móvil.
class BackupFile {
  final File file;
  final DateTime date;
  final int bytes;
  const BackupFile(this.file, this.date, this.bytes);
}

/// Datos en un único JSON dentro del almacenamiento privado de la app.
class Store extends ChangeNotifier {
  final List<Entry> entries = [];
  int _nextId = 1;
  bool summaryOn = false;
  int summaryMinutes = 8 * 60;
  String paletteId = 'cosmos';
  bool gradients = true; // degradados de color en la barra superior y la pestaña activa
  final Set<String> hiddenTabs = {}; // pestañas ocultas por el usuario
  bool welcomeSeen = false;
  ThemeMode themeMode = ThemeMode.system;
  final List<Note> notes = [];
  final List<WorkoutLog> logs = [];
  final List<ExerciseDef> customExercises = [];
  final List<WeightEntry> weights = [];
  final List<Goal> goals = [];
  final List<WorkoutDesign> designs = []; // «Mis entrenamientos»
  int _nextDesignId = 1;
  final List<MediaItem> media = [];
  int _nextMediaId = 1;
  final List<Debt> debts = [];
  int _nextDebtId = 1;
  bool onlineSearch = false; // búsqueda en internet (desactivada por defecto)
  String tmdbKey = '';
  int _nextGoalId = 1;
  int _nextLogId = 1;
  int _nextNoteId = 1;
  late File _file;
  late Directory audioDir;
  late Directory coversDir;
  late Directory backupsDir;
  /// Si al abrir la app los datos estaban dañados y se recuperaron de una copia, su fecha.
  DateTime? recoveredFrom;

  Future<void> load() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/agenda.json');
    audioDir = Directory('${dir.path}/audio');
    coversDir = Directory('${dir.path}/covers');
    backupsDir = Directory('${dir.path}/backups');
    await coversDir.create(recursive: true);
    await audioDir.create(recursive: true);
    await backupsDir.create(recursive: true);
    var ok = true;
    try {
      if (await _file.exists()) {
        _apply(jsonDecode(await _file.readAsString()) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('Error leyendo datos: $e');
      ok = false;
      // no se pisa el archivo dañado: se aparta y se recupera la última copia automática
      try {
        await _file.rename('${dir.path}/agenda-danado-${DateTime.now().millisecondsSinceEpoch}.json');
      } catch (_) {}
      for (final b in await listBackups()) {
        try {
          _apply(jsonDecode(await b.file.readAsString()) as Map<String, dynamic>);
          recoveredFrom = b.date;
          await _write();
          break;
        } catch (_) {}
      }
    }
    if (ok) await _dailyBackup();
    await _purgeAudio();
    await _purgeCovers();
    await _reschedule();
  }

  /// Borra audios que ya no pertenecen a ninguna nota.
  Future<void> _purgeAudio() async {
    final used = notes.map((n) => n.audio).whereType<String>().toSet();
    await for (final f in audioDir.list()) {
      final name = f.uri.pathSegments.last;
      if (f is File && !used.contains(name)) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
  }

  String audioPath(String name) => '${audioDir.path}/$name';

  /// Borra carátulas que ya no pertenecen a ningún título.
  Future<void> _purgeCovers() async {
    final used = media.map((m) => m.cover).whereType<String>().toSet();
    await for (final f in coversDir.list()) {
      final name = f.uri.pathSegments.last;
      if (f is File && !used.contains(name)) {
        try {
          await f.delete();
        } catch (_) {}
      }
    }
  }

  String coverPath(String name) => '${coversDir.path}/$name';

  // ── Ocio: libros, películas y series ──
  int newMediaId() => _nextMediaId++;

  Future<void> saveMedia(MediaItem m) async {
    final i = media.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      media[i] = m;
    } else {
      media.add(m);
    }
    await _commit(reschedule: false);
  }

  /// Guarda muchos títulos de una vez (al importar una lista): una sola escritura.
  Future<void> saveMediaBatch(List<MediaItem> list) async {
    if (list.isEmpty) return;
    final byId = {for (var i = 0; i < media.length; i++) media[i].id: i};
    for (final m in list) {
      final i = byId[m.id];
      if (i != null) {
        media[i] = m;
      } else {
        media.add(m);
      }
    }
    await _commit(reschedule: false);
  }

  /// Quita de tu lista los títulos importados de [listName] que no has tocado
  /// (pendientes, sin nota, opinión, progreso ni compañía). Los demás se quedan.
  Future<int> dropUntouchedFromList(String listName) async {
    bool untouched(MediaItem m) =>
        m.list == listName &&
        m.status == MediaStatus.pendiente &&
        m.rating == 0 &&
        m.review.isEmpty &&
        m.recommendedBy.isEmpty &&
        m.progress.isEmpty &&
        m.company == 0 &&
        m.page == 0;
    final gone = media.where(untouched).toList();
    if (gone.isEmpty) return 0;
    for (final m in gone) {
      if (m.cover != null) {
        try {
          File(coverPath(m.cover!)).deleteSync();
        } catch (_) {}
      }
    }
    media.removeWhere(untouched);
    await _commit(reschedule: false);
    return gone.length;
  }

  Future<void> deleteMedia(MediaItem m) async {
    media.removeWhere((x) => x.id == m.id);
    await _commit(reschedule: false);
  }

  /// Guarda la carátula descargada y devuelve su nombre de archivo.
  Future<String?> saveCover(int mediaId, List<int> bytes) async {
    try {
      final name = 'c${mediaId}_${DateTime.now().millisecondsSinceEpoch}.img';
      await File(coverPath(name)).writeAsBytes(bytes, flush: true);
      return name;
    } catch (_) {
      return null;
    }
  }

  Future<void> setOnline(bool on, {String? key}) async {
    onlineSearch = on;
    if (key != null) tmdbKey = key.trim();
    await _commit(reschedule: false);
  }

  /// ¿Ya está en tu lista? (mismo tipo, título y, si se conoce, año)
  MediaItem? findMedia(MediaKind kind, String title, int? year) {
    final n = normalizeText(title);
    for (final m in media) {
      if (m.kind != kind) continue;
      if (normalizeText(m.title) != n && normalizeText(m.altTitle) != n) continue;
      if (year != null && m.year != null && (m.year! - year).abs() > 1) continue;
      return m;
    }
    return null;
  }

  /// Personas con las que has visto películas y series (más frecuentes primero).
  List<String> get companions {
    final c = <String, int>{};
    for (final m in media) {
      if (m.company != 2) continue;
      for (final n in m.withNames) {
        c[n] = (c[n] ?? 0) + 1;
      }
    }
    return c.keys.toList()..sort((a, b) => c[b]!.compareTo(c[a]!));
  }

  /// Personas que te han recomendado cosas (para sugerirlas al apuntar).
  List<String> get recommenders {
    final c = <String, int>{};
    for (final m in media) {
      final r = m.recommendedBy.trim();
      if (r.isNotEmpty) c[r] = (c[r] ?? 0) + 1;
    }
    final l = c.keys.toList()..sort((a, b) => c[b]!.compareTo(c[a]!));
    return l;
  }

  // ── Cuentas con amigos ──
  int newDebtId() => _nextDebtId++;

  /// Guarda uno o varios apuntes de una vez (p. ej. un gasto dividido entre varios).
  Future<void> saveDebts(List<Debt> list) async {
    for (final d in list) {
      final i = debts.indexWhere((x) => x.id == d.id);
      if (i >= 0) {
        debts[i] = d;
      } else {
        debts.add(d);
      }
    }
    await _commit(reschedule: false);
  }

  Future<void> deleteDebts(List<Debt> list) async {
    final ids = list.map((d) => d.id).toSet();
    debts.removeWhere((d) => ids.contains(d.id));
    await _commit(reschedule: false);
  }

  List<Debt> debtsOf(String person) {
    final k = personKey(person);
    return debts.where((d) => personKey(d.person) == k).toList()
      ..sort((a, b) => b.date != a.date ? b.date.compareTo(a.date) : b.id.compareTo(a.id));
  }

  int balanceOf(String person) => debtsOf(person).fold(0, (a, d) => a + d.cents);

  Future<void> renamePerson(String from, String to) async {
    final k = personKey(from);
    for (final d in debts) {
      if (personKey(d.person) == k) d.person = to.trim();
    }
    await _commit(reschedule: false);
  }

  /// Personas de las cuentas (las de saldo pendiente primero) para sugerirlas.
  List<String> get debtPeople => [for (final b in balances(debts)) b.person];

  // ── Entrenamiento ──
  int newLogId() => _nextLogId++;

  WorkoutLog? get draft {
    for (final l in logs) {
      if (l.inProgress) return l;
    }
    return null;
  }

  List<WorkoutLog> get finishedLogs =>
      logs.where((l) => !l.inProgress).toList()
        ..sort((a, b) => a.end!.compareTo(b.end!));

  /// Guarda sin reprogramar avisos (se usa durante el entreno).
  Future<void> saveLog(WorkoutLog l) async {
    final i = logs.indexWhere((x) => x.id == l.id);
    if (i >= 0) {
      logs[i] = l;
    } else {
      logs.add(l);
    }
    await _commit(reschedule: false);
  }

  Future<void> deleteLog(WorkoutLog l) async {
    logs.removeWhere((x) => x.id == l.id);
    await _commit(reschedule: false);
  }

  /// Marca la ocurrencia de una entrada como hecha (si no lo estaba).
  Future<void> markEntryDone(Entry e, DateTime day) async {
    for (final o in e.occurrencesOn(day)) {
      if (!o.done) e.doneDays.add(e.doneKey(day, o.minute));
    }
    await _commit(reschedule: false);
  }

  // ── Cambios de día de los entrenamientos ──

  /// Mueve la sesión de [e] que toca en [from] al día [to]. Si ya estaba hecha, la marca
  /// de hecho se mueve con ella. Volver a su día original deshace el cambio.
  Future<void> moveOccurrence(Entry e, DateTime from, DateTime to, {bool commit = true}) async {
    final fromK = dayKey(from), toK = dayKey(to);
    if (fromK == toK) return;
    final origin = e.movedFrom(from);
    final originK = origin == null ? fromK : dayKey(origin);
    e.moves.remove(originK);
    e.skips.remove(originK);
    if (toK != originK) e.moves[originK] = toK;
    // la marca de «hecho» viaja con la sesión
    for (final k in e.doneDays.where((k) => k == fromK || k.startsWith('$fromK@')).toList()) {
      e.doneDays.remove(k);
      e.doneDays.add(k.replaceFirst(fromK, toK));
    }
    if (commit) await _commit();
  }

  /// Intercambia las sesiones de dos entrenamientos (p. ej. piernas el lunes ↔ pecho el miércoles).
  Future<void> swapOccurrences(Entry a, DateTime dayA, Entry b, DateTime dayB) async {
    if (a.id == b.id) {
      // el mismo entrenamiento en ambos días: no cambia nada
      return;
    }
    await moveOccurrence(a, dayA, dayB, commit: false);
    await moveOccurrence(b, dayB, dayA, commit: false);
    await _commit();
  }

  /// Salta la sesión de un día (con motivo): no cuenta como prevista ni rompe la racha.
  Future<void> skipOccurrence(Entry e, DateTime day) async {
    final origin = e.movedFrom(day);
    if (origin != null) e.moves.remove(dayKey(origin));
    e.skips.add(dayKey(origin ?? day));
    await _commit();
  }

  /// Deshace cualquier cambio de la sesión que se ve en [day] (vuelve a su día).
  Future<void> restoreOccurrence(Entry e, DateTime day) async {
    final origin = e.movedFrom(day);
    if (origin != null) {
      await moveOccurrence(e, day, origin);
    } else {
      e.skips.remove(dayKey(day));
      await _commit();
    }
  }

  /// Sesiones de entrenamiento programadas entre dos días (incluidos), por fecha.
  List<Occurrence> workoutsBetween(DateTime from, DateTime to) {
    final out = <Occurrence>[];
    for (var d = dateOnly(from); !d.isAfter(dateOnly(to)); d = DateTime(d.year, d.month, d.day + 1)) {
      for (final e in entries.where((e) => e.kind == Kind.entrenamiento)) {
        out.addAll(e.occurrencesOn(d).take(1));
      }
    }
    return out;
  }

  ExerciseDef exercise(String id) =>
      builtinExercise(id) ??
      customExercises.firstWhere((e) => e.id == id,
          orElse: () => ExerciseDef(ExCat.personalizado, id, 'Ejercicio eliminado', Metric.reps, const []));

  List<ExerciseDef> get allExercises => [...builtinExercises, ...customExercises];

  Future<void> addCustomExercise(ExerciseDef e) async {
    customExercises.add(e);
    await _commit(reschedule: false);
  }

  Future<void> deleteCustomExercise(ExerciseDef e) async {
    customExercises.removeWhere((x) => x.id == e.id);
    await _commit(reschedule: false);
  }

  Future<void> addWeight(DateTime d, double kg) async {
    weights.removeWhere((w) => w.date == d);
    weights
      ..add(WeightEntry(d, kg))
      ..sort((a, b) => a.date.compareTo(b.date));
    await _commit(reschedule: false);
  }

  int newGoalId() => _nextGoalId++;

  /// Último registro de un ejercicio de cardio (con su modo continua/series).
  ExerciseLog? lastCardio(String exId) {
    for (final l in finishedLogs.reversed) {
      for (final e in l.exercises) {
        if (e.exId == exId && e.sets.any((s) => s.done)) return e;
      }
    }
    return null;
  }

  // ── Mis entrenamientos (diseñados) ──
  int newDesignId() => _nextDesignId++;

  Future<void> saveDesign(WorkoutDesign d) async {
    final i = designs.indexWhere((x) => x.id == d.id);
    if (i >= 0) {
      designs[i] = d;
    } else {
      designs.add(d);
    }
    await _commit(reschedule: false);
  }

  Future<void> deleteDesign(WorkoutDesign d) async {
    designs.removeWhere((x) => x.id == d.id);
    await _commit(reschedule: false);
  }

  /// Veces que has hecho cada diseño (por su nombre), para ordenar por uso.
  int designUses(WorkoutDesign d) => logs.where((l) => l.title == d.name).length;

  Future<void> saveGoal(Goal g) async {
    final i = goals.indexWhere((x) => x.id == g.id);
    if (i >= 0) {
      goals[i] = g;
    } else {
      goals.add(g);
    }
    await _commit(reschedule: false);
  }

  Future<void> deleteGoal(Goal g) async {
    goals.removeWhere((x) => x.id == g.id);
    await _commit(reschedule: false);
  }

  Future<void> deleteWeight(WeightEntry w) async {
    weights.remove(w);
    await _commit(reschedule: false);
  }

  /// Series de la última sesión terminada que incluyó el ejercicio.
  List<SetLog>? lastSets(String exId) {
    for (final l in finishedLogs.reversed) {
      for (final e in l.exercises) {
        if (e.exId == exId && e.sets.any((s) => s.done)) {
          return e.sets.where((s) => s.done).toList();
        }
      }
    }
    return null;
  }

  // ── Notas ──
  int newNoteId() => _nextNoteId++;

  Future<void> saveNote(Note n) async {
    n.updated = DateTime.now();
    final i = notes.indexWhere((x) => x.id == n.id);
    if (i >= 0) {
      notes[i] = n;
    } else {
      notes.add(n);
    }
    await _commit(reschedule: false);
  }

  /// El archivo de audio se conserva hasta el próximo arranque (permite deshacer).
  Future<void> deleteNote(Note n) async {
    notes.removeWhere((x) => x.id == n.id);
    await _commit(reschedule: false);
  }

  /// Pendientes primero, ancladas arriba, más recientes primero.
  List<Note> sortedNotes() => [...notes]..sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updated.compareTo(a.updated);
    });

  void _apply(Map<String, dynamic> j) {
    final list = (j['entries'] as List)
        .map((e) => Entry.fromJson(e as Map<String, dynamic>))
        .toList();
    entries
      ..clear()
      ..addAll(list);
    _nextId = (j['nextId'] ?? 1) as int;
    notes
      ..clear()
      ..addAll(((j['notes'] ?? []) as List)
          .map((n) => Note.fromJson(n as Map<String, dynamic>)));
    _nextNoteId = (j['nextNoteId'] ?? 1) as int;
    logs
      ..clear()
      ..addAll(((j['logs'] ?? []) as List)
          .map((l) => WorkoutLog.fromJson(l as Map<String, dynamic>)));
    _nextLogId = (j['nextLogId'] ?? 1) as int;
    goals
      ..clear()
      ..addAll(((j['goals'] ?? []) as List)
          .map((g) => Goal.fromJson(g as Map<String, dynamic>)));
    _nextGoalId = (j['nextGoalId'] ?? 1) as int;
    designs
      ..clear()
      ..addAll(((j['designs'] ?? const []) as List).map((d) => WorkoutDesign.fromJson(d as Map<String, dynamic>)));
    _nextDesignId = (j['nextDesignId'] ?? 1) as int;
    media
      ..clear()
      ..addAll(((j['media'] ?? []) as List)
          .map((m) => MediaItem.fromJson(m as Map<String, dynamic>)));
    _nextMediaId = (j['nextMediaId'] ?? 1) as int;
    debts
      ..clear()
      ..addAll(((j['debts'] ?? []) as List).map((d) => Debt.fromJson(d as Map<String, dynamic>)));
    _nextDebtId = (j['nextDebtId'] ?? 1) as int;
    onlineSearch = (j['onlineSearch'] ?? false) as bool;
    tmdbKey = (j['tmdbKey'] ?? '') as String;
    customExercises
      ..clear()
      ..addAll(((j['customEx'] ?? []) as List)
          .map((e) => ExerciseDef.fromJson(e as Map<String, dynamic>)));
    weights
      ..clear()
      ..addAll(((j['weights'] ?? []) as List)
          .map((w) => WeightEntry.fromJson(w as Map<String, dynamic>)));
    summaryOn = (j['summaryOn'] ?? false) as bool;
    summaryMinutes = (j['summaryMinutes'] ?? 480) as int;
    paletteId = (j['palette'] ?? 'cosmos') as String;
    gradients = (j['gradients'] ?? true) as bool;
    // quien ya usaba la app (tiene datos) no necesita la bienvenida
    welcomeSeen = (j['welcomeSeen'] ?? (j['entries'] as List? ?? const []).isNotEmpty) as bool;
    hiddenTabs
      ..clear()
      ..addAll(((j['hiddenTabs'] ?? const []) as List).cast<String>());
    themeMode = ThemeMode.values.byName((j['themeMode'] ?? 'system') as String);
  }

  Map<String, dynamic> _toJson() => {
        'version': 2,
        'entries': entries.map((e) => e.toJson()).toList(),
        'nextId': _nextId,
        'notes': notes.map((n) => n.toJson()).toList(),
        'nextNoteId': _nextNoteId,
        'logs': logs.map((l) => l.toJson()).toList(),
        'nextLogId': _nextLogId,
        'goals': goals.map((g) => g.toJson()).toList(),
        'nextGoalId': _nextGoalId,
        'designs': designs.map((d) => d.toJson()).toList(),
        'nextDesignId': _nextDesignId,
        'media': media.map((m) => m.toJson()).toList(),
        'nextMediaId': _nextMediaId,
        'debts': debts.map((d) => d.toJson()).toList(),
        'nextDebtId': _nextDebtId,
        'onlineSearch': onlineSearch,
        'tmdbKey': tmdbKey,
        'customEx': customExercises.map((e) => e.toJson()).toList(),
        'weights': weights.map((w) => w.toJson()).toList(),
        'summaryOn': summaryOn,
        'summaryMinutes': summaryMinutes,
        'palette': paletteId,
        'gradients': gradients,
        'welcomeSeen': welcomeSeen,
        'hiddenTabs': hiddenTabs.toList(),
        'themeMode': themeMode.name,
      };

  /// La clave de TMDB no se incluye en las copias de seguridad.
  String exportJson() => jsonEncode(_toJson()..remove('tmdbKey'));

  // ── Copias de seguridad automáticas (en el propio móvil) ──
  static const keepBackups = 14;

  /// Una copia al día de todos tus datos; se guardan las de los últimos 14 días.
  Future<void> _dailyBackup() async {
    try {
      if (!await _file.exists()) return;
      final name = 'agenda-${dayKey(DateTime.now())}.json';
      final f = File('${backupsDir.path}/$name');
      if (!await f.exists()) await _file.copy(f.path);
      final all = await listBackups();
      for (final b in all.skip(keepBackups)) {
        try {
          await b.file.delete();
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('No se pudo hacer la copia automática: $e');
    }
  }

  /// Copias automáticas, de la más reciente a la más antigua.
  Future<List<BackupFile>> listBackups() async {
    final out = <BackupFile>[];
    try {
      await for (final f in backupsDir.list()) {
        final m = RegExp(r'agenda-(\d{4}-\d{2}-\d{2})\.json$').firstMatch(f.path.replaceAll('\\', '/'));
        if (f is File && m != null) out.add(BackupFile(f, DateTime.parse(m.group(1)!), await f.length()));
      }
    } catch (_) {}
    out.sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  /// Escribe una copia completa en un archivo temporal (para compartirla).
  Future<File> exportFile() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/appgenda-copia-${dayKey(DateTime.now())}.json');
    await f.writeAsString(exportJson(), flush: true);
    return f;
  }

  /// Comprueba que un texto es una copia de Appgenda (sin aplicarla).
  static bool looksLikeBackup(String text) {
    try {
      final j = jsonDecode(text);
      return j is Map<String, dynamic> && (j.containsKey('entries') || j.containsKey('notes'));
    } catch (_) {
      return false;
    }
  }

  Future<void> importJson(String text) async {
    // por si acaso, antes de restaurar se guarda una copia de lo que hay ahora
    try {
      if (await _file.exists()) {
        await _file.copy('${backupsDir.path}/antes-de-restaurar-${DateTime.now().millisecondsSinceEpoch}.json');
      }
    } catch (_) {}
    final keepOnline = onlineSearch, keepKey = tmdbKey;
    _apply(jsonDecode(text) as Map<String, dynamic>);
    onlineSearch = keepOnline; // los ajustes de internet no vienen de la copia
    tmdbKey = keepKey;
    await _commit();
  }

  Future<void>? _writing;
  bool _pendingWrite = false;

  /// Guarda en disco. Las escrituras van en fila (nunca dos a la vez sobre el mismo
  /// archivo) y, si llegan varias seguidas, se agrupan en una con los datos más recientes.
  Future<void> _write() {
    _pendingWrite = true;
    return _writing ??= () async {
      try {
        while (_pendingWrite) {
          _pendingWrite = false;
          await _writeOnce();
        }
      } finally {
        _writing = null;
      }
    }();
  }

  Future<void> _writeOnce() async {
    // escritura atómica: temporal + renombrar
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(_toJson()), flush: true);
    await tmp.rename(_file.path);
  }

  Future<void> _commit({bool reschedule = true}) async {
    notifyListeners();
    await _write();
    if (reschedule) await _reschedule();
  }

  Future<void> _reschedule() => Notifier.rescheduleAll(entries,
      summaryOn: summaryOn, summaryMinutes: summaryMinutes);

  int newId() => _nextId++;

  Future<void> save(Entry e) async {
    final i = entries.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      entries[i] = e;
    } else {
      entries.add(e);
    }
    await _commit();
  }

  Future<void> delete(Entry e) async {
    entries.removeWhere((x) => x.id == e.id);
    await _commit();
  }

  /// Marca/desmarca una ocurrencia. En medicamentos ajusta las existencias.
  Future<void> toggle(Occurrence o) async {
    final e = o.entry;
    final k = e.doneKey(o.day, o.minute);
    final nowDone = !e.doneDays.remove(k);
    if (nowDone) e.doneDays.add(k);
    if (e.kind == Kind.medicamento && e.stock != null) {
      e.stock = (e.stock! + (nowDone ? -1 : 1)).clamp(0, 99999);
    }
    // el texto del aviso de medicamentos muestra existencias bajas
    await _commit(reschedule: e.kind == Kind.medicamento && e.stock != null);
  }

  Future<void> setSummary(bool on, int minutes) async {
    summaryOn = on;
    summaryMinutes = minutes;
    await _commit();
  }

  Future<void> setLook({String? palette, ThemeMode? mode, bool? gradients}) async {
    paletteId = palette ?? paletteId;
    themeMode = mode ?? themeMode;
    this.gradients = gradients ?? this.gradients;
    await _commit(reschedule: false);
  }

  Future<void> dismissWelcome() async {
    welcomeSeen = true;
    await _commit(reschedule: false);
  }

  Future<void> setTabHidden(String id, bool hidden) async {
    if (hidden) {
      hiddenTabs.add(id);
    } else {
      hiddenTabs.remove(id);
    }
    await _commit(reschedule: false);
  }

  /// Ocurrencias de un día: pendientes primero, luego por hora y prioridad.
  List<Occurrence> forDay(DateTime day) {
    final l = [for (final e in entries) ...e.occurrencesOn(day)];
    l.sort((a, b) {
      final d = (a.done ? 1 : 0) - (b.done ? 1 : 0);
      if (d != 0) return d;
      final am = a.minute ?? -1, bm = b.minute ?? -1;
      if (am != bm) return am.compareTo(bm);
      return b.entry.priority.compareTo(a.entry.priority);
    });
    return l;
  }

  /// Tareas puntuales de días anteriores sin completar.
  List<Occurrence> overdue() {
    final today = dateOnly(DateTime.now());
    return [
      for (final e in entries)
        if (e.kind == Kind.tarea && !e.repeats && e.date.isBefore(today))
          ...e.occurrencesOn(e.date).where((o) => !o.done),
    ]..sort((a, b) => a.day.compareTo(b.day));
  }

  /// Próximos eventos en los siguientes [days] días.
  List<Occurrence> upcomingEvents(int days) {
    final today = dateOnly(DateTime.now());
    return [
      for (var i = 0; i <= days; i++)
        ...forDay(today.add(Duration(days: i)))
            .where((o) => o.entry.kind == Kind.evento),
    ];
  }

  /// Medicamentos con pocas unidades.
  List<Entry> lowStock() => entries
      .where((e) =>
          e.kind == Kind.medicamento && e.stock != null && e.stock! <= 5)
      .toList();

  /// Entrenamientos de esta semana (lunes a domingo): (hechos, previstos).
  (int, int) weekWorkouts() {
    final today = dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    var done = 0, planned = 0;
    for (var i = 0; i < 7; i++) {
      for (final o in forDay(monday.add(Duration(days: i)))) {
        if (o.entry.kind != Kind.entrenamiento) continue;
        planned++;
        if (o.done) done++;
      }
    }
    return (done, planned);
  }

  /// Búsqueda en la agenda, sin tildes ni mayúsculas.
  List<Entry> search(String q) {
    final s = normalizeText(q);
    if (s.isEmpty) return const [];
    bool has(String t) => normalizeText(t).contains(s);
    return entries
        .where((e) => has(e.title) || has(e.notes) || has(e.category) || has(e.dose))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Títulos de Ocio que coinciden (título, otro idioma, autor, opinión, quién lo recomendó o con quién lo viste).
  List<MediaItem> searchMedia(String q) {
    final s = normalizeText(q);
    if (s.isEmpty) return const [];
    bool has(String t) => normalizeText(t).contains(s);
    return media
        .where((m) =>
            has(m.title) ||
            has(m.altTitle) ||
            has(m.creator) ||
            has(m.review) ||
            has(m.recommendedBy) ||
            has(m.watchedWith))
        .toList();
  }

  /// Personas de Cuentas cuyo nombre o algún concepto coincide.
  List<String> searchDebtPeople(String q) {
    final s = normalizeText(q);
    if (s.isEmpty) return const [];
    final out = <String>[];
    for (final b in balances(debts)) {
      final k = personKey(b.person);
      if (k.contains(s) ||
          debts.any((d) => personKey(d.person) == k && normalizeText(d.concept).contains(s))) {
        out.add(b.person);
      }
    }
    return out;
  }

  List<Entry> ofKinds(Set<Kind> kinds) =>
      entries.where((e) => kinds.contains(e.kind)).toList()
        ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
}
