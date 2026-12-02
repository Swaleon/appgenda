import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'plan_editor.dart';
import 'store.dart';

class EditScreen extends StatefulWidget {
  final Store store;
  final Entry? entry;
  final DateTime initialDate;
  final Kind initialKind;
  const EditScreen({
    super.key,
    required this.store,
    this.entry,
    required this.initialDate,
    this.initialKind = Kind.tarea,
  });

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final TextEditingController _title, _notes, _dose, _stock;
  late Entry _e; // copia de trabajo

  bool get _isNew => widget.entry == null;

  @override
  void initState() {
    super.initState();
    _e = widget.entry?.copy() ??
        Entry(id: -1, title: '', date: dateOnly(widget.initialDate));
    _title = TextEditingController(text: _e.title);
    _notes = TextEditingController(text: _e.notes);
    _dose = TextEditingController(text: _e.dose);
    _stock = TextEditingController(text: _e.stock?.toString() ?? '');
    if (_isNew) _applyDefaults(widget.initialKind);
  }

  void _applyDefaults(Kind k) {
    _e.kind = k;
    switch (k) {
      case Kind.tarea:
        _e
          ..repeat = Repeat.ninguna
          ..times = []
          ..remind = null;
      case Kind.evento:
        _e
          ..repeat = Repeat.ninguna
          ..remind = 60;
      case Kind.entrenamiento:
        _e
          ..repeat = Repeat.dias
          ..weekdays = {1, 3, 5}
          ..times = [18 * 60]
          ..remind = 30
          ..category = _e.category.isEmpty ? 'Gimnasio' : _e.category
          ..duration ??= 60;
      case Kind.medicamento:
        _e
          ..repeat = Repeat.diaria
          ..times = [9 * 60]
          ..remind = 0;
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _notes, _dose, _stock]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

  Future<int?> _pickTime(int? current) async {
    final c = current ?? 9 * 60;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: c ~/ 60, minute: c % 60));
    return t == null ? null : t.hour * 60 + t.minute;
  }

  String _fmtTime(int m) =>
      TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return _snack('Escribe un nombre');
    if (_e.repeat == Repeat.dias && _e.weekdays.isEmpty) {
      return _snack('Elige al menos un día de la semana');
    }
    if (_e.kind == Kind.medicamento && _e.times.isEmpty) {
      return _snack('Añade al menos una hora de toma');
    }
    if (_e.endDate != null && _e.endDate!.isBefore(_e.date)) {
      return _snack('La fecha de fin es anterior al inicio');
    }
    _e
      ..title = title
      ..notes = _notes.text.trim()
      ..dose = _e.kind == Kind.medicamento ? _dose.text.trim() : ''
      ..stock = _e.kind == Kind.medicamento ? int.tryParse(_stock.text) : null
      ..times.sort();
    if (!_e.repeats) _e.endDate = null;
    if (_isNew) _e.id = widget.store.newId();
    await widget.store.save(_e);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Eliminar?'),
        content: Text(widget.entry!.repeats
            ? 'Se borrará "${widget.entry!.title}" y todas sus repeticiones.'
            : 'Se borrará "${widget.entry!.title}".'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    final removed = widget.entry!;
    await widget.store.delete(removed);
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text('"${removed.title}" eliminado'),
      action: SnackBarAction(
          label: 'Deshacer', onPressed: () => widget.store.save(removed)),
    ));
  }

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fmt = DateFormat("EEE d 'de' MMMM y", 'es');
    final k = _e.kind;
    final hint = switch (k) {
      Kind.tarea => 'Ej.: Leer 20 páginas',
      Kind.evento => 'Ej.: Cumpleaños de Ana',
      Kind.entrenamiento => 'Ej.: Pierna y core',
      Kind.medicamento => 'Ej.: Ibuprofeno',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Nuevo: ${kindLabels[k]}' : 'Editar'),
        actions: [
          if (!_isNew)
            IconButton(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Eliminar'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.check),
        label: const Text('Guardar'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          // Tipo
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final kk in Kind.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(kindIcons[kk], size: 18),
                    label: Text(kindLabels[kk]!),
                    selected: k == kk,
                    onSelected: (_) => setState(() {
                      if (_isNew) {
                        _applyDefaults(kk);
                      } else {
                        _e.kind = kk;
                      }
                    }),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            autofocus: _isNew,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: k == Kind.medicamento ? 'Medicamento' : 'Nombre',
                hintText: hint,
                prefixIcon: Icon(_e.icon)),
          ),

          if (k == Kind.medicamento) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _dose,
                  decoration: const InputDecoration(
                      labelText: 'Dosis', hintText: '1 pastilla, 400 mg…'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                      labelText: 'Me quedan', hintText: 'Opcional'),
                ),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                  'Si indicas cuántas te quedan, se descuenta una al marcar cada toma y te avisa cuando queden pocas.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),
          ],

          if (k == Kind.entrenamiento) ...[
            _section('Tipo de entrenamiento'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final w in workoutTypes.entries)
                ChoiceChip(
                  avatar: Icon(w.value, size: 18),
                  label: Text(w.key),
                  selected: _e.category == w.key,
                  onSelected: (_) => setState(() => _e.category = w.key),
                ),
            ]),
            _section('Duración: ${_e.duration ?? 60} min'),
            Slider(
              value: (_e.duration ?? 60).toDouble(),
              min: 10,
              max: 180,
              divisions: 34,
              label: '${_e.duration ?? 60} min',
              onChanged: (v) => setState(() => _e.duration = v.round()),
            ),
            const SizedBox(height: 8),
            PlanEditor(
              store: widget.store,
              plan: _e.plan,
              onChanged: () => setState(() {}),
            ),
          ],

          // Cuándo
          _section(k == Kind.entrenamiento
              ? 'Frecuencia'
              : k == Kind.medicamento
                  ? 'Tomas'
                  : 'Cuándo'),
          if (k == Kind.medicamento) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in _e.times)
                InputChip(
                  avatar: const Icon(Icons.alarm, size: 18),
                  label: Text(_fmtTime(t)),
                  onPressed: () async {
                    final n = await _pickTime(t);
                    if (n != null) {
                      setState(() => _e.times
                        ..remove(t)
                        ..add(n)
                        ..sort());
                    }
                  },
                  onDeleted: () => setState(() => _e.times.remove(t)),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Añadir hora'),
                onPressed: () async {
                  final n = await _pickTime(
                      _e.times.isEmpty ? 9 * 60 : (_e.times.last + 8 * 60) % 1440);
                  if (n != null && !_e.times.contains(n)) {
                    setState(() => _e.times
                      ..add(n)
                      ..sort());
                  }
                },
              ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final p in const [
                ('1 al día', [9 * 60]),
                ('Cada 12 h', [8 * 60, 20 * 60]),
                ('Cada 8 h', [8 * 60, 16 * 60, 0]),
                ('Desayuno/comida/cena', [8 * 60 + 30, 14 * 60, 21 * 60]),
              ])
                ActionChip(
                  label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                  onPressed: () =>
                      setState(() => _e.times = List.of(p.$2)..sort()),
                ),
            ]),
          ],
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(_e.repeats ? 'Empieza' : 'Fecha'),
            subtitle: Text(toBeginningOfSentenceCase(fmt.format(_e.date))),
            onTap: () async {
              final d = await _pickDate(_e.date);
              if (d != null) setState(() => _e.date = d);
            },
          ),
          if (k != Kind.medicamento)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text(_e.times.isEmpty
                  ? 'Todo el día (toca para poner hora)'
                  : 'A las ${_fmtTime(_e.times.first)}'),
              trailing: _e.times.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: 'Quitar hora',
                      onPressed: () => setState(() => _e.times = [])),
              onTap: () async {
                final n = await _pickTime(_e.times.firstOrNull);
                if (n != null) setState(() => _e.times = [n]);
              },
            ),
          DropdownButtonFormField<Repeat>(
            isExpanded: true,
            initialValue: _e.repeat,
            decoration: const InputDecoration(
                labelText: 'Repetir', prefixIcon: Icon(Icons.repeat)),
            items: [
              for (final r in Repeat.values)
                DropdownMenuItem(value: r, child: Text(repeatLabels[r]!)),
            ],
            onChanged: (v) => setState(() {
              _e.repeat = v!;
              if (v == Repeat.dias && _e.weekdays.isEmpty) {
                _e.weekdays = {_e.date.weekday};
              }
            }),
          ),
          if (_e.repeat == Repeat.dias) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var d = 1; d <= 7; d++)
                  _DayToggle(
                    label: weekdayShort[d - 1],
                    selected: _e.weekdays.contains(d),
                    onTap: () => setState(() {
                      if (!_e.weekdays.remove(d)) _e.weekdays.add(d);
                    }),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  '${_e.weekdays.length} ${_e.weekdays.length == 1 ? 'día' : 'días'} por semana',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),
          ],
          if (_e.repeat == Repeat.intervalo)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const SizedBox(width: 12),
                const Text('Cada'),
                IconButton(
                    onPressed: _e.interval > 2
                        ? () => setState(() => _e.interval--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline)),
                Text('${_e.interval}',
                    style: Theme.of(context).textTheme.titleLarge),
                IconButton(
                    onPressed: _e.interval < 60
                        ? () => setState(() => _e.interval++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline)),
                const Text('días'),
              ]),
            ),
          if (_e.repeats)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy),
              title: Text(_e.endDate == null
                  ? (k == Kind.medicamento
                      ? 'Sin fecha de fin (toca para indicar fin del tratamiento)'
                      : 'Sin fecha de fin')
                  : 'Hasta el ${fmt.format(_e.endDate!)}'),
              trailing: _e.endDate == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _e.endDate = null)),
              onTap: () async {
                final d = await _pickDate(
                    _e.endDate ?? _e.date.add(const Duration(days: 7)));
                if (d != null) setState(() => _e.endDate = d);
              },
            ),

          _section('Aviso'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in remindOptions.entries)
              ChoiceChip(
                label: Text(o.value),
                selected: _e.remind == o.key,
                onSelected: (_) => setState(() => _e.remind = o.key),
              ),
          ]),
          if (_e.remind != null && _e.times.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text('Sin hora, el aviso se calcula desde las 09:00.',
                  style: TextStyle(fontSize: 12, color: cs.outline)),
            ),

          _section('Más'),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: 'Notas (opcional)',
                hintText: k == Kind.entrenamiento
                    ? 'Ejercicios, series, pesos…'
                    : k == Kind.medicamento
                        ? 'Con comida, en ayunas…'
                        : null,
                prefixIcon: const Icon(Icons.notes)),
          ),
          if (k == Kind.tarea || k == Kind.evento)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.flag_outlined),
              title: const Text('Prioridad alta'),
              value: _e.priority == 1,
              onChanged: (v) => setState(() => _e.priority = v ? 1 : 0),
            ),
        ],
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DayToggle(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? cs.primary : cs.surfaceContainerHighest,
        ),
        child: Text(label,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? cs.onPrimary : cs.onSurfaceVariant)),
      ),
    );
  }
}
