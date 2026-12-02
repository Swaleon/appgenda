import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'debts.dart';
import 'media.dart' show normalizeText;
import 'store.dart';

/// Verde si te deben, rojo si debes, gris si estáis en paz.
Color debtColor(BuildContext context, int cents) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (cents > 0) return dark ? Colors.green.shade300 : Colors.green.shade700;
  if (cents < 0) return dark ? Colors.red.shade300 : Colors.red.shade700;
  return Theme.of(context).colorScheme.outline;
}

String _balanceText(String person, int cents) => cents > 0
    ? '$person te debe ${fmtMoney(cents)}'
    : cents < 0
        ? 'Le debes ${fmtMoney(cents)} a $person'
        : 'Estáis en paz';

// ───────────────────────── Pestaña Cuentas ─────────────────────────

class DebtsTab extends StatelessWidget {
  final Store store;
  final bool showFab; // en la app el botón lo pone la pantalla principal (así no lo tapan los avisos)
  const DebtsTab({super.key, required this.store, this.showFab = true});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: store, builder: (context, _) => _content(context));
  }

  Widget _content(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = balances(store.debts);
    final pending = all.where((b) => b.cents != 0).toList();
    final settled = all.where((b) => b.cents == 0).toList();
    final owedToMe = pending.where((b) => b.cents > 0).fold(0, (a, b) => a + b.cents);
    final iOwe = pending.where((b) => b.cents < 0).fold(0, (a, b) => a - b.cents);

    void open(String person) => Navigator.push(
        context, MaterialPageRoute(builder: (_) => PersonDebtsScreen(store: store, person: person)));

    return Scaffold(
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              onPressed: () => showDebtSheet(context, store),
              icon: const Icon(Icons.add),
              label: const Text('Apuntar'),
            )
          : null,
      body: all.isEmpty
          ? ListView(padding: const EdgeInsets.fromLTRB(32, 56, 32, 96), children: [
              Icon(Icons.account_balance_wallet_outlined, size: 64, color: cs.outline.withValues(alpha: .5)),
              const SizedBox(height: 12),
              Text(
                'Apunta aquí el dinero que te deben tus amigos y el que debes tú.\n\n'
                'Puedes dividir un gasto entre varios (una cena, unas entradas…) y marcar los pagos cuando te devuelvan el dinero.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.outline),
              ),
              const SizedBox(height: 16),
              Center(
                child: FilledButton.icon(
                  onPressed: () => showDebtSheet(context, store),
                  icon: const Icon(Icons.add),
                  label: const Text('Apuntar una cuenta'),
                ),
              ),
            ])
          : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
              Card(
                color: cs.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  child: Column(children: [
                    Row(children: [
                      _Total(label: 'Te deben', cents: owedToMe, color: debtColor(context, 1)),
                      Container(width: 1, height: 44, color: cs.outlineVariant),
                      _Total(label: 'Debes', cents: iOwe, color: debtColor(context, -1)),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      owedToMe == iOwe
                          ? 'En total estás en paz'
                          : owedToMe > iOwe
                              ? 'En total te deben ${fmtMoney(owedToMe - iOwe)} más de lo que debes'
                              : 'En total debes ${fmtMoney(iOwe - owedToMe)} más de lo que te deben',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ]),
                ),
              ),
              if (pending.isNotEmpty) _header(context, 'Pendientes'),
              for (final b in pending) _PersonTile(balance: b, onTap: () => open(b.person)),
              if (pending.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('No tienes cuentas pendientes con nadie. 🎉',
                      textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
                ),
              if (settled.isNotEmpty) _header(context, 'Al día'),
              for (final b in settled) _PersonTile(balance: b, onTap: () => open(b.person)),
            ]),
    );
  }

  Widget _header(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
        child: Text(text,
            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
      );
}

class _Total extends StatelessWidget {
  final String label;
  final int cents;
  final Color color;
  const _Total({required this.label, required this.cents, required this.color});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(fmtMoney(cents),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          ),
        ]),
      );
}

class _PersonTile extends StatelessWidget {
  final PersonBalance balance;
  final VoidCallback onTap;
  const _PersonTile({required this.balance, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = balance;
    final color = debtColor(context, b.cents);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: b.cents == 0 ? cs.surfaceContainerLow : cs.surfaceContainerHigh,
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: .15),
          foregroundColor: color,
          child: Text(b.person.isEmpty ? '?' : b.person.characters.first.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        title: Text(b.person, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text.rich(
          TextSpan(children: [
            if (b.cents != 0)
              TextSpan(
                  text: b.cents > 0 ? 'te debe' : 'le debes',
                  style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            if (b.cents != 0) const TextSpan(text: ' · '),
            TextSpan(text: '${b.count} ${b.count == 1 ? 'apunte' : 'apuntes'}'),
          ]),
          style: TextStyle(fontSize: 12, color: cs.outline),
        ),
        trailing: Text(b.cents == 0 ? 'Al día' : fmtMoney(b.cents),
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
      ),
    );
  }
}

// ───────────────────────── Cuentas con una persona ─────────────────────────

class PersonDebtsScreen extends StatefulWidget {
  final Store store;
  final String person;
  const PersonDebtsScreen({super.key, required this.store, required this.person});
  @override
  State<PersonDebtsScreen> createState() => _PersonDebtsScreenState();
}

class _PersonDebtsScreenState extends State<PersonDebtsScreen> {
  late String _person = widget.person;
  Store get store => widget.store;

  Future<void> _pay(int balance) async {
    final amount = TextEditingController(text: (balance.abs() / 100).toStringAsFixed(2).replaceAll('.', ','));
    final theyPay = balance > 0;
    final cents = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.payments_outlined),
        title: Text(theyPay ? '$_person te ha pagado' : 'Le has pagado a $_person'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pendiente: ${fmtMoney(balance)}. Si es un pago parcial, cambia la cantidad.',
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Cantidad', suffixText: '€'),
          ),
        ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, parseMoney(amount.text)), child: const Text('Guardar pago')),
        ],
      ),
    );
    // el diálogo aún se está cerrando: se libera después
    WidgetsBinding.instance.addPostFrameCallback((_) => amount.dispose());
    if (cents == null) return;
    await store.saveDebts([
      Debt(id: store.newDebtId(), person: _person, cents: theyPay ? -cents : cents, concept: 'Pago', payment: true),
    ]);
    if (!mounted) return;
    final left = store.balanceOf(_person);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(left == 0 ? '¡Cuentas saldadas con $_person!' : _balanceText(_person, left))));
  }

  Future<void> _rename() async {
    final c = TextEditingController(text: _person);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Cambiar nombre'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    c.dispose();
    if (name == null || name.isEmpty || name == _person) return;
    await store.renamePerson(_person, name);
    setState(() => _person = name);
  }

  void _delete(Debt d) {
    final messenger = ScaffoldMessenger.of(context);
    store.deleteDebts([d]);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: const Text('Apunte eliminado'),
        action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveDebts([d])),
      ));
  }

  Future<void> _clearHistory(List<Debt> list) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar el historial?'),
        content: Text('Estáis en paz. Se borrarán los ${list.length} apuntes con $_person.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await store.deleteDebts(list);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('Historial con $_person borrado'),
        action: SnackBarAction(label: 'Deshacer', onPressed: () => store.saveDebts(list)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: store, builder: (context, _) => _content(context));
  }

  Widget _content(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = store.debtsOf(_person);
    final balance = list.fold(0, (a, d) => a + d.cents);
    final color = debtColor(context, balance);
    final fmt = DateFormat("d MMM y", 'es');
    return Scaffold(
      appBar: AppBar(
        title: Text(_person),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'rename') _rename();
              if (v == 'clear') _clearHistory(list);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Cambiar nombre')),
              if (balance == 0 && list.isNotEmpty)
                const PopupMenuItem(value: 'clear', child: Text('Borrar historial')),
            ],
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Card(
          color: color.withValues(alpha: .1),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Text(balance == 0 ? 'Al día' : fmtMoney(balance),
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)),
              const SizedBox(height: 4),
              Text(_balanceText(_person, balance), textAlign: TextAlign.center),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          if (balance != 0) ...[
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _pay(balance),
                icon: const Icon(Icons.payments_outlined),
                label: Text(balance > 0 ? 'Me ha pagado' : 'Le he pagado'),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => showDebtSheet(context, store, person: _person),
              icon: const Icon(Icons.add),
              label: const Text('Apuntar más'),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        Text('Historial', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        if (list.isEmpty) Text('Sin apuntes.', style: TextStyle(color: cs.outline)),
        for (final d in list)
          Dismissible(
            key: ValueKey('debt${d.id}'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              color: cs.errorContainer,
              child: Icon(Icons.delete_outline, color: cs.onErrorContainer),
            ),
            onDismissed: (_) => _delete(d),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(
                d.payment ? Icons.payments_outlined : (d.cents > 0 ? Icons.call_received : Icons.call_made),
                color: debtColor(context, d.cents),
              ),
              title: Text(d.concept.isNotEmpty && !(d.payment && d.concept == 'Pago')
                  ? d.concept
                  : d.payment
                      ? (d.cents < 0 ? 'Te pagó' : 'Le pagaste')
                      : (d.cents > 0 ? 'Te debe' : 'Le debes')),
              subtitle: Text(
                  [
                    fmt.format(d.date),
                    if (d.payment) (d.cents < 0 ? 'te pagó' : 'le pagaste') else (d.cents > 0 ? 'te debe' : 'le debes'),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: cs.outline)),
              trailing: Text('${d.cents > 0 ? '+' : '−'}${fmtMoney(d.cents)}',
                  style: TextStyle(fontWeight: FontWeight.bold, color: debtColor(context, d.cents))),
              onLongPress: () => _delete(d),
            ),
          ),
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Desliza un apunte hacia la izquierda para borrarlo.',
                style: TextStyle(fontSize: 11, color: cs.outline)),
          ),
      ]),
    );
  }
}

// ───────────────────────── Apuntar una cuenta ─────────────────────────

/// Hoja para apuntar dinero que te deben o que debes, con una o varias personas.
Future<List<Debt>?> showDebtSheet(BuildContext context, Store store, {String? person}) async {
  final saved = await showModalBottomSheet<List<Debt>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DebtSheet(store: store, person: person),
  );
  if (saved != null && saved.isNotEmpty && context.mounted) {
    final total = saved.fold(0, (a, d) => a + d.cents);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(saved.length == 1
            ? 'Apuntado: ${_balanceText(saved.first.person, saved.first.cents)}'
            : 'Apuntado: ${saved.length} personas, ${fmtMoney(total)} en total'),
        action: SnackBarAction(label: 'Deshacer', onPressed: () => store.deleteDebts(saved)),
      ));
  }
  return saved;
}

class _DebtSheet extends StatefulWidget {
  final Store store;
  final String? person;
  const _DebtSheet({required this.store, this.person});
  @override
  State<_DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends State<_DebtSheet> {
  bool _owedToMe = true;
  late final List<String> _people = [if (widget.person != null) widget.person!];
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _concept = TextEditingController();
  bool _split = false; // false: cada uno la cantidad; true: dividir el total
  bool _includeMe = true;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _concept.dispose();
    super.dispose();
  }

  void _addPerson(String n) {
    final name = n.trim();
    if (name.isEmpty) return;
    if (!_people.any((p) => normalizeText(p) == normalizeText(name))) _people.add(name);
    _name.clear();
    setState(() {});
  }

  bool get _canSplit => _people.length > 1 || (_owedToMe && _people.isNotEmpty);

  /// Lo que corresponde a cada persona (en céntimos, en positivo).
  List<int>? _shares() {
    final cents = parseMoney(_amount.text);
    if (cents == null || _people.isEmpty) return null;
    if (!_split || !_canSplit) return [for (final _ in _people) cents];
    final me = _owedToMe && _includeMe ? 1 : 0;
    final parts = splitCents(cents, _people.length + me);
    return parts.sublist(me); // si participo, me quedo la primera parte (la del céntimo sobrante)
  }

  String _preview() {
    final s = _shares();
    if (s == null) return '';
    final lines = <String>[
      for (var i = 0; i < _people.length; i++)
        _owedToMe ? '${_people[i]} te debe ${fmtMoney(s[i])}' : 'Le debes ${fmtMoney(s[i])} a ${_people[i]}',
    ];
    return lines.join('\n');
  }

  void _save() {
    if (_name.text.trim().isNotEmpty) _addPerson(_name.text);
    final messenger = ScaffoldMessenger.of(context);
    if (_people.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Escribe con quién es la cuenta')));
      return;
    }
    final s = _shares();
    if (s == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Escribe una cantidad válida, por ejemplo 12,50')));
      return;
    }
    final store = widget.store;
    final list = <Debt>[];
    for (var i = 0; i < _people.length; i++) {
      if (s[i] == 0) continue;
      list.add(Debt(
        id: store.newDebtId(),
        person: _people[i],
        cents: _owedToMe ? s[i] : -s[i],
        concept: _concept.text.trim(),
        date: _date,
      ));
    }
    if (list.length > 1) {
      for (final d in list) {
        d.group = list.first.id;
      }
    }
    store.saveDebts(list);
    Navigator.pop(context, list);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final store = widget.store;
    final known = <String>[];
    for (final n in [...store.debtPeople, ...store.recommenders, ...store.companions]) {
      if (!known.any((k) => normalizeText(k) == normalizeText(n)) &&
          !_people.any((p) => normalizeText(p) == normalizeText(n))) {
        known.add(n);
      }
    }
    final preview = _preview();
    final fmt = DateFormat("d 'de' MMMM", 'es');
    final today = DateUtils.isSameDay(_date, DateTime.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Apuntar una cuenta', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, icon: Icon(Icons.call_received), label: Text('Me deben')),
                ButtonSegment(value: false, icon: Icon(Icons.call_made), label: Text('Debo yo')),
              ],
              selected: {_owedToMe},
              onSelectionChanged: (v) => setState(() => _owedToMe = v.first),
            ),
          ),
          const SizedBox(height: 14),
          Text(_owedToMe ? '¿Quién te debe?' : '¿A quién le debes?',
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          if (_people.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 0, children: [
              for (final p in _people)
                InputChip(
                  label: Text(p),
                  avatar: const Icon(Icons.person, size: 16),
                  onDeleted: () => setState(() => _people.remove(p)),
                ),
            ]),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: _addPerson,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: _people.isEmpty ? 'Nombre' : 'Añadir otra persona',
              prefixIcon: const Icon(Icons.person_add_alt),
              suffixIcon: _name.text.trim().isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Añadir persona',
                      icon: const Icon(Icons.add_circle),
                      onPressed: () => _addPerson(_name.text)),
            ),
          ),
          if (known.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 0, children: [
                for (final n in known.take(8))
                  ActionChip(
                    label: Text(n, style: const TextStyle(fontSize: 12)),
                    avatar: const Icon(Icons.add, size: 14),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _addPerson(n),
                  ),
              ]),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _split && _canSplit ? 'Total del gasto' : (_people.length > 1 ? 'Cantidad por persona' : 'Cantidad'),
              suffixText: '€',
              prefixIcon: const Icon(Icons.euro),
            ),
          ),
          if (_canSplit) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              ChoiceChip(
                label: Text(_people.length > 1 ? 'Cada uno' : 'Todo'),
                selected: !_split,
                onSelected: (_) => setState(() => _split = false),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.call_split, size: 16),
                label: const Text('Dividir el total'),
                selected: _split,
                onSelected: (_) => setState(() => _split = true),
              ),
            ]),
            if (_split && _owedToMe)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Yo también participo en el gasto'),
                subtitle: const Text('Pagaste tú y te toca tu parte'),
                value: _includeMe,
                onChanged: (v) => setState(() => _includeMe = v),
              ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _concept,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: '¿Por qué? (opcional)',
              hintText: 'Cena, entradas de cine, préstamo…',
              prefixIcon: Icon(Icons.notes),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (d != null) setState(() => _date = d);
              },
              icon: const Icon(Icons.event, size: 18),
              label: Text(today ? 'Hoy' : fmt.format(_date)),
            ),
          ),
          if (preview.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: debtColor(context, _owedToMe ? 1 : -1).withValues(alpha: .1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(preview, style: TextStyle(color: debtColor(context, _owedToMe ? 1 : -1))),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check), label: const Text('Guardar')),
          ),
        ]),
      ),
    );
  }
}
