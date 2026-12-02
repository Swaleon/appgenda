import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:record/record.dart';

import 'models.dart';
import 'note.dart';
import 'store.dart';

enum NoteFilter { todo, ideas, objetivos, voz }

const _filterLabels = {
  NoteFilter.todo: 'Todo',
  NoteFilter.ideas: 'Ideas',
  NoteFilter.objetivos: 'Objetivos',
  NoteFilter.voz: 'Voz',
};

String _ago(DateTime d) {
  final now = DateTime.now();
  final diff = now.difference(d);
  if (diff.inMinutes < 1) return 'ahora';
  if (diff.inHours < 1) return 'hace ${diff.inMinutes} min';
  if (dateOnly(d) == dateOnly(now)) return 'hoy ${DateFormat.Hm('es').format(d)}';
  if (dateOnly(d) == dateOnly(now).subtract(const Duration(days: 1))) {
    return 'ayer';
  }
  return DateFormat('d MMM', 'es').format(d);
}

Color? noteBg(BuildContext context, Note n) {
  final c = noteColors[n.color];
  if (c == null) return null;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return Color.alphaBlend(c.withValues(alpha: dark ? .28 : .35),
      Theme.of(context).colorScheme.surface);
}

// ───────────────────────── Acciones compartidas ─────────────────────────

Future<void> openNote(BuildContext context, Store store, Note? note,
    {bool goal = false}) {
  return Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => NoteEditor(store: store, note: note, startAsGoal: goal)),
  );
}

/// Graba una nota de voz en una hoja inferior. Devuelve la nota creada.
Future<Note?> recordVoiceNote(BuildContext context, Store store,
    {bool goal = false}) async {
  final rec = AudioRecorder();
  if (!await rec.hasPermission()) {
    await rec.dispose();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Necesito permiso de micrófono para grabar. Puedes darlo en los ajustes del móvil.')));
    }
    return null;
  }
  if (!context.mounted) return null;
  final result = await showModalBottomSheet<(String, int)?>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _RecorderSheet(recorder: rec, store: store),
  );
  await rec.dispose();
  if (result == null) return null;
  final n = Note(
    id: store.newNoteId(),
    audio: result.$1,
    audioMs: result.$2,
    isGoal: goal,
  );
  await store.saveNote(n);
  return n;
}

/// Convierte la nota en una tarea con fecha.
Future<void> sendToAgenda(BuildContext context, Store store, Note n) async {
  final d = await showDatePicker(
    context: context,
    helpText: '¿Qué día quieres hacerlo?',
    initialDate: DateTime.now(),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (d == null) return;
  final body = [
    n.body.trim(),
    for (final s in n.steps) '${s.done ? '✓' : '•'} ${s.text}',
  ].where((s) => s.isNotEmpty).join('\n');
  await store.save(Entry(
    id: store.newId(),
    title: n.heading,
    notes: n.title.trim().isEmpty && n.body.trim().isNotEmpty
        ? n.body.trim().split('\n').skip(1).join('\n')
        : body,
    date: dateOnly(d),
  ));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Añadido a la agenda: ${DateFormat("EEEE d 'de' MMMM", 'es').format(d)}')));
  }
}

Future<void> deleteNoteWithUndo(
    ScaffoldMessengerState messenger, Store store, Note n) async {
  await store.deleteNote(n);
  messenger.showSnackBar(SnackBar(
    content: const Text('Nota eliminada'),
    action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveNote(n)),
  ));
}

/// Menú de acciones al mantener pulsada una nota.
void noteActions(BuildContext context, Store store, Note n) {
  HapticFeedback.mediumImpact();
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(n.heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(c).textTheme.titleMedium),
        ),
        const SizedBox(height: 8),
        _ColorRow(
          selected: n.color,
          onPick: (i) {
            n.color = i;
            store.saveNote(n);
            Navigator.pop(c);
          },
        ),
        ListTile(
          leading: Icon(n.pinned ? Icons.push_pin : Icons.push_pin_outlined),
          title: Text(n.pinned ? 'Desanclar' : 'Anclar arriba'),
          onTap: () {
            n.pinned = !n.pinned;
            store.saveNote(n);
            Navigator.pop(c);
          },
        ),
        ListTile(
          leading: Icon(n.isGoal ? Icons.lightbulb_outline : Icons.flag_outlined),
          title: Text(n.isGoal ? 'Convertir en idea' : 'Convertir en objetivo'),
          onTap: () {
            n.isGoal = !n.isGoal;
            if (!n.isGoal) n.done = false;
            store.saveNote(n);
            Navigator.pop(c);
          },
        ),
        ListTile(
          leading: const Icon(Icons.event_available),
          title: const Text('Pasar a la agenda'),
          subtitle: const Text('Crea una tarea en el día que elijas'),
          onTap: () {
            Navigator.pop(c);
            sendToAgenda(context, store, n);
          },
        ),
        ListTile(
          leading: Icon(Icons.delete_outline, color: Theme.of(c).colorScheme.error),
          title: Text('Eliminar',
              style: TextStyle(color: Theme.of(c).colorScheme.error)),
          onTap: () {
            Navigator.pop(c);
            deleteNoteWithUndo(ScaffoldMessenger.of(context), store, n);
          },
        ),
      ]),
    ),
  );
}

// ───────────────────────── Pestaña Notas ─────────────────────────

class NotesTab extends StatefulWidget {
  final Store store;
  const NotesTab({super.key, required this.store});
  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  final _quick = TextEditingController();
  final _focus = FocusNode();
  bool _goal = false;
  NoteFilter _filter = NoteFilter.todo;
  bool _showDone = false;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    _quick.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _quick.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _addQuick() async {
    final t = _quick.text.trim();
    if (t.isEmpty) return;
    HapticFeedback.lightImpact();
    await store.saveNote(Note(id: store.newNoteId(), body: t, isGoal: _goal));
    _quick.clear();
  }

  bool _match(Note n) => switch (_filter) {
        NoteFilter.todo => true,
        NoteFilter.ideas => !n.isGoal,
        NoteFilter.objetivos => n.isGoal,
        NoteFilter.voz => n.isVoice,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = store.sortedNotes().where(_match).toList();
    final open = all.where((n) => !n.done).toList();
    final done = all.where((n) => n.done).toList();

    return Column(children: [
      // Captura rápida
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
          child: Row(children: [
            IconButton(
              tooltip: _goal ? 'Es un objetivo (toca para idea)' : 'Es una idea (toca para objetivo)',
              onPressed: () => setState(() => _goal = !_goal),
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: Icon(
                  _goal ? Icons.flag : Icons.lightbulb,
                  key: ValueKey(_goal),
                  color: _goal ? cs.tertiary : cs.primary,
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _quick,
                focusNode: _focus,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addQuick(),
                decoration: InputDecoration(
                  hintText: _goal ? 'Nuevo objetivo…' : 'Apunta una idea…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4),
              child: _quick.text.trim().isEmpty
                  ? IconButton.filled(
                      tooltip: 'Grabar nota de voz',
                      onPressed: () => recordVoiceNote(context, store, goal: _goal),
                      icon: const Icon(Icons.mic),
                    )
                  : IconButton.filled(
                      tooltip: 'Guardar',
                      onPressed: _addQuick,
                      icon: const Icon(Icons.arrow_upward),
                    ),
            ),
          ]),
        ),
      ),
      // Filtros
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final f in NoteFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(_filterLabels[f]!),
                  selected: _filter == f,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = f),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: all.isEmpty
            ? _emptyState(cs)
            : ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  for (final n in open) NoteCard(store: store, note: n),
                  if (done.isNotEmpty) ...[
                    ListTile(
                      dense: true,
                      leading: Icon(
                          _showDone ? Icons.expand_less : Icons.expand_more),
                      title: Text('Objetivos cumplidos (${done.length})',
                          style: TextStyle(
                              color: cs.primary, fontWeight: FontWeight.bold)),
                      onTap: () => setState(() => _showDone = !_showDone),
                    ),
                    if (_showDone)
                      for (final n in done) NoteCard(store: store, note: n),
                  ],
                ],
              ),
      ),
    ]);
  }

  Widget _emptyState(ColorScheme cs) => SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(children: [
            Icon(Icons.sticky_note_2_outlined,
                size: 64, color: cs.outline.withValues(alpha: .5)),
            const SizedBox(height: 12),
            Text(
              _filter == NoteFilter.todo
                  ? 'Tu espacio para ideas y objetivos sin fecha'
                  : 'Nada por aquí todavía',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _hint(Icons.edit, 'Escribe arriba y pulsa la flecha para guardar al momento.'),
            _hint(Icons.mic, 'Pulsa el micrófono para grabar una nota de voz.'),
            _hint(Icons.lightbulb, 'Toca la bombilla para cambiar entre idea y objetivo 🚩.'),
            _hint(Icons.touch_app, 'Mantén pulsada una nota para colorearla, anclarla o pasarla a la agenda.'),
          ]),
        ),
      );

  Widget _hint(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(i, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(t)),
        ]),
      );
}

class NoteCard extends StatelessWidget {
  final Store store;
  final Note note;
  const NoteCard({super.key, required this.store, required this.note});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = note;
    final bg = noteBg(context, n) ?? cs.surfaceContainerHigh;
    final hasTitle = n.title.trim().isNotEmpty;
    final preview = hasTitle ? n.body.trim() : n.body.trim().split('\n').skip(1).join('\n');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      color: bg,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openNote(context, store, n),
        onLongPress: () => noteActions(context, store, n),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (n.isGoal)
              Checkbox(
                value: n.done,
                shape: const CircleBorder(),
                onChanged: (v) {
                  HapticFeedback.lightImpact();
                  n.done = v!;
                  store.saveNote(n);
                },
              )
            else
              Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(n.isVoice ? Icons.graphic_eq : Icons.lightbulb_outline,
                    size: 22, color: cs.primary),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        n.heading,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          decoration: n.done ? TextDecoration.lineThrough : null,
                          color: n.done ? cs.outline : null,
                        ),
                      ),
                    ),
                    if (n.pinned) Icon(Icons.push_pin, size: 16, color: cs.primary),
                  ]),
                  if (preview.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(preview,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: cs.onSurfaceVariant)),
                    ),
                  if (n.steps.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: n.stepsDone / n.steps.length,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${n.stepsDone}/${n.steps.length} pasos',
                          style: const TextStyle(fontSize: 12)),
                    ]),
                  ],
                  if (n.isVoice)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: VoicePlayer(
                          path: store.audioPath(n.audio!),
                          knownMs: n.audioMs,
                          compact: true),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_ago(n.updated),
                        style: TextStyle(fontSize: 11, color: cs.outline)),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ColorRow extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onPick;
  const _ColorRow({required this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (var i = 0; i < noteColors.length; i++)
            Padding(
              padding: const EdgeInsets.all(4),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onPick(i),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: noteColors[i] ?? cs.surfaceContainerHighest,
                    border: Border.all(
                        color: selected == i ? cs.onSurface : cs.outlineVariant,
                        width: selected == i ? 3 : 1),
                  ),
                  child: i == 0
                      ? Icon(Icons.format_color_reset, size: 18, color: cs.outline)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Grabación ─────────────────────────

class _RecorderSheet extends StatefulWidget {
  final AudioRecorder recorder;
  final Store store;
  const _RecorderSheet({required this.recorder, required this.store});
  @override
  State<_RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<_RecorderSheet> {
  late final String _name;
  final _sw = Stopwatch();
  Timer? _tick;
  StreamSubscription<Amplitude>? _ampSub;
  double _level = 0; // 0..1
  bool _paused = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _name = 'voz_${DateTime.now().millisecondsSinceEpoch}.m4a';
    _start();
  }

  Future<void> _start() async {
    try {
      await widget.recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1),
        path: widget.store.audioPath(_name),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);
      return;
    }
    HapticFeedback.mediumImpact();
    _sw.start();
    _started = true;
    _tick = Timer.periodic(
        const Duration(milliseconds: 200), (_) => mounted ? setState(() {}) : null);
    _ampSub = widget.recorder
        .onAmplitudeChanged(const Duration(milliseconds: 120))
        .listen((a) {
      // dBFS (-60..0) → 0..1
      final v = ((a.current + 50) / 50).clamp(0.0, 1.0);
      if (mounted) setState(() => _level = v);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ampSub?.cancel();
    super.dispose();
  }

  Future<void> _togglePause() async {
    if (_paused) {
      await widget.recorder.resume();
      _sw.start();
    } else {
      await widget.recorder.pause();
      _sw.stop();
    }
    setState(() => _paused = !_paused);
  }

  Future<void> _finish(bool keep) async {
    _sw.stop();
    _tick?.cancel();
    await _ampSub?.cancel();
    if (keep) {
      await widget.recorder.stop();
    } else {
      await widget.recorder.cancel();
    }
    HapticFeedback.lightImpact();
    if (!mounted) return;
    Navigator.pop(context,
        keep && _sw.elapsedMilliseconds > 500 ? (_name, _sw.elapsedMilliseconds) : null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final double size = 96 + (_paused ? 0.0 : _level * 48);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_paused ? 'En pausa' : (_started ? 'Grabando…' : 'Preparando…'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(fmtDuration(_sw.elapsedMilliseconds),
              style: Theme.of(context)
                  .textTheme
                  .displaySmall
                  ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
          SizedBox(
            height: 150,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (_paused ? cs.outline : cs.error).withValues(alpha: .18),
                ),
                child: Center(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _paused ? cs.outline : cs.error),
                    child: Icon(Icons.mic, size: 40, color: cs.onError),
                  ),
                ),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _RoundAction(
                icon: Icons.close,
                label: 'Descartar',
                onTap: () => _finish(false)),
            _RoundAction(
                icon: _paused ? Icons.play_arrow : Icons.pause,
                label: _paused ? 'Seguir' : 'Pausa',
                onTap: _started ? _togglePause : null),
            _RoundAction(
                icon: Icons.check,
                label: 'Guardar',
                primary: true,
                onTap: _started ? () => _finish(true) : null),
          ]),
        ]),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  const _RoundAction(
      {required this.icon, required this.label, this.onTap, this.primary = false});

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      primary
          ? IconButton.filled(
              iconSize: 32,
              padding: const EdgeInsets.all(16),
              onPressed: onTap,
              icon: Icon(icon))
          : IconButton.filledTonal(
              iconSize: 28,
              padding: const EdgeInsets.all(14),
              onPressed: onTap,
              icon: Icon(icon)),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
  }
}

// ───────────────────────── Reproductor ─────────────────────────

class VoicePlayer extends StatefulWidget {
  final String path;
  final int knownMs;
  final bool compact;
  const VoicePlayer(
      {super.key, required this.path, this.knownMs = 0, this.compact = false});
  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription>[];
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _dur = Duration(milliseconds: widget.knownMs);
    _subs.addAll([
      _player.onPositionChanged.listen((p) => setState(() => _pos = p)),
      _player.onDurationChanged.listen((d) => setState(() => _dur = d)),
      _player.onPlayerStateChanged.listen(
          (s) => setState(() => _playing = s == PlayerState.playing)),
      _player.onPlayerComplete.listen((_) => setState(() => _pos = Duration.zero)),
    ]);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (!File(widget.path).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se encuentra el audio')));
      return;
    }
    if (_playing) {
      await _player.pause();
    } else if (_pos > Duration.zero && _pos < _dur) {
      await _player.resume();
    } else {
      await _player.play(DeviceFileSource(widget.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final max = _dur.inMilliseconds.toDouble();
    return Row(children: [
      IconButton.filledTonal(
        visualDensity: widget.compact ? VisualDensity.compact : null,
        tooltip: _playing ? 'Pausa' : 'Reproducir',
        onPressed: _toggle,
        icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: _pos.inMilliseconds.clamp(0, max <= 0 ? 0 : max).toDouble(),
            max: max <= 0 ? 1 : max,
            onChanged: max <= 0
                ? null
                : (v) => _player.seek(Duration(milliseconds: v.round())),
          ),
        ),
      ),
      Text(
        _playing || _pos > Duration.zero
            ? fmtDuration(_pos.inMilliseconds)
            : fmtDuration(_dur.inMilliseconds),
        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
      ),
    ]);
  }
}

// ───────────────────────── Editor ─────────────────────────

class NoteEditor extends StatefulWidget {
  final Store store;
  final Note? note;
  final bool startAsGoal;
  const NoteEditor(
      {super.key, required this.store, this.note, this.startAsGoal = false});
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late Note _n;
  late final TextEditingController _title, _body;
  final List<TextEditingController> _steps = [];
  final List<FocusNode> _stepFocus = [];
  bool _deleted = false;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    _n = widget.note?.copy() ??
        Note(id: -1, isGoal: widget.startAsGoal);
    _title = TextEditingController(text: _n.title);
    _body = TextEditingController(text: _n.body);
    for (final s in _n.steps) {
      _steps.add(TextEditingController(text: s.text));
      _stepFocus.add(FocusNode());
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _body, ..._steps]) {
      c.dispose();
    }
    for (final f in _stepFocus) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncFields() {
    _n.title = _title.text;
    _n.body = _body.text;
    for (var i = 0; i < _steps.length; i++) {
      _n.steps[i].text = _steps[i].text;
    }
    _n.steps.removeWhere((s) => s.text.trim().isEmpty);
  }

  /// Guardado automático al salir: sin botón «Guardar».
  Future<void> _persist() async {
    if (_deleted) return;
    _syncFields();
    if (_n.isEmpty) {
      if (widget.note != null) await store.deleteNote(widget.note!);
      return;
    }
    if (_n.id == -1) _n.id = store.newNoteId();
    await store.saveNote(_n);
  }

  void _addStep() {
    setState(() {
      _n.steps.add(NoteStep(''));
      _steps.add(TextEditingController());
      _stepFocus.add(FocusNode());
    });
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _stepFocus.last.requestFocus());
  }

  void _removeStep(int i) {
    setState(() {
      _n.steps.removeAt(i);
      _steps.removeAt(i).dispose();
      _stepFocus.removeAt(i).dispose();
    });
  }

  Future<void> _addVoice() async {
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      await rec.dispose();
      return;
    }
    if (!mounted) return;
    final r = await showModalBottomSheet<(String, int)?>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _RecorderSheet(recorder: rec, store: store),
    );
    await rec.dispose();
    if (r != null) {
      setState(() {
        _n.audio = r.$1;
        _n.audioMs = r.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = noteBg(context, _n);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _persist();
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          actions: [
            IconButton(
              tooltip: _n.pinned ? 'Desanclar' : 'Anclar arriba',
              onPressed: () => setState(() => _n.pinned = !_n.pinned),
              icon: Icon(_n.pinned ? Icons.push_pin : Icons.push_pin_outlined),
            ),
            IconButton(
              tooltip: 'Color',
              icon: const Icon(Icons.palette_outlined),
              onPressed: () => showModalBottomSheet(
                context: context,
                showDragHandle: true,
                builder: (c) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _ColorRow(
                      selected: _n.color,
                      onPick: (i) {
                        setState(() => _n.color = i);
                        Navigator.pop(c);
                      },
                    ),
                  ),
                ),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'agenda') {
                  _syncFields();
                  if (context.mounted) await sendToAgenda(context, store, _n);
                } else if (v == 'delete') {
                  _deleted = true;
                  final original = widget.note;
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  if (original != null) {
                    await deleteNoteWithUndo(messenger, store, original);
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'agenda',
                    child: ListTile(
                        leading: Icon(Icons.event_available),
                        title: Text('Pasar a la agenda'))),
                PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                        leading: Icon(Icons.delete_outline),
                        title: Text('Eliminar'))),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                    value: false,
                    icon: Icon(Icons.lightbulb_outline),
                    label: Text('Idea')),
                ButtonSegment(
                    value: true,
                    icon: Icon(Icons.flag_outlined),
                    label: Text('Objetivo')),
              ],
              selected: {_n.isGoal},
              onSelectionChanged: (s) => setState(() {
                _n.isGoal = s.first;
                if (!_n.isGoal) _n.done = false;
              }),
            ),
            if (_n.isGoal)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _n.done,
                title: const Text('Objetivo cumplido'),
                onChanged: (v) => setState(() => _n.done = v!),
              ),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.headlineSmall,
              decoration: const InputDecoration(
                hintText: 'Título',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
            TextField(
              controller: _body,
              autofocus: widget.note == null,
              minLines: 4,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _n.isGoal
                    ? '¿Qué quieres conseguir? ¿Por qué es importante?'
                    : 'Escribe lo que se te ocurra…',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
            if (_n.isGoal) ...[
              const SizedBox(height: 8),
              Row(children: [
                Text('Pasos',
                    style: TextStyle(
                        color: cs.primary, fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                if (_n.steps.isNotEmpty)
                  Text('${_n.stepsDone}/${_n.steps.length}',
                      style: TextStyle(color: cs.outline)),
              ]),
              for (var i = 0; i < _n.steps.length; i++)
                Row(children: [
                  Checkbox(
                    value: _n.steps[i].done,
                    onChanged: (v) =>
                        setState(() => _n.steps[i].done = v!),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _steps[i],
                      focusNode: _stepFocus[i],
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => _addStep(),
                      style: TextStyle(
                        decoration: _n.steps[i].done
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Paso',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar paso',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => _removeStep(i),
                  ),
                ]),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _addStep,
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir paso'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_n.isVoice)
              Card(
                color: cs.surfaceContainerHighest.withValues(alpha: .6),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                  child: Row(children: [
                    Expanded(
                      child: VoicePlayer(
                          path: store.audioPath(_n.audio!),
                          knownMs: _n.audioMs),
                    ),
                    IconButton(
                      tooltip: 'Quitar audio',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() {
                        _n.audio = null;
                        _n.audioMs = 0;
                      }),
                    ),
                  ]),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: _addVoice,
                icon: const Icon(Icons.mic_none),
                label: const Text('Añadir nota de voz'),
              ),
            const SizedBox(height: 24),
            Text(
              'Se guarda automáticamente al salir.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: cs.outline),
            ),
          ],
        ),
      ),
    );
  }
}
