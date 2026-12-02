import 'package:intl/intl.dart';

import 'media.dart' show normalizeText;

/// Un apunte de dinero con una persona. [cents] > 0: esa persona te debe;
/// [cents] < 0: tú le debes. Los pagos se apuntan en sentido contrario, de forma
/// que el saldo con alguien es la suma de sus apuntes.
class Debt {
  int id;
  String person;
  int cents;
  String concept;
  DateTime date;
  bool payment; // true = pago (devolución) en vez de deuda nueva
  int group; // apuntes creados juntos al dividir un gasto (0 = ninguno)

  Debt({
    required this.id,
    required this.person,
    required this.cents,
    this.concept = '',
    DateTime? date,
    this.payment = false,
    this.group = 0,
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'person': person,
        'cents': cents,
        if (concept.isNotEmpty) 'concept': concept,
        'date': date.toIso8601String(),
        if (payment) 'payment': true,
        if (group != 0) 'group': group,
      };

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
        id: j['id'] as int,
        person: j['person'] as String,
        cents: j['cents'] as int,
        concept: (j['concept'] ?? '') as String,
        date: DateTime.parse(j['date'] as String),
        payment: (j['payment'] ?? false) as bool,
        group: (j['group'] ?? 0) as int,
      );
}

/// Saldo con una persona.
class PersonBalance {
  final String person;
  final int cents; // > 0 te debe, < 0 le debes
  final int count;
  final DateTime last;
  const PersonBalance(this.person, this.cents, this.count, this.last);
}

/// Mismo nombre aunque cambien mayúsculas, tildes o espacios.
String personKey(String name) => normalizeText(name);

/// Saldos por persona: primero quien tiene cuentas pendientes (mayor importe primero).
List<PersonBalance> balances(Iterable<Debt> debts) {
  final sum = <String, int>{}, count = <String, int>{}, name = <String, String>{};
  final last = <String, DateTime>{};
  for (final d in debts) {
    final k = personKey(d.person);
    sum[k] = (sum[k] ?? 0) + d.cents;
    count[k] = (count[k] ?? 0) + 1;
    name.putIfAbsent(k, () => d.person.trim());
    if (last[k] == null || d.date.isAfter(last[k]!)) last[k] = d.date;
  }
  final out = [for (final k in sum.keys) PersonBalance(name[k]!, sum[k]!, count[k]!, last[k]!)];
  out.sort((a, b) {
    final za = a.cents == 0, zb = b.cents == 0;
    if (za != zb) return za ? 1 : -1;
    if (!za) return b.cents.abs().compareTo(a.cents.abs());
    return b.last.compareTo(a.last);
  });
  return out;
}

/// Reparte [total] céntimos en [n] partes lo más iguales posible (suman exactamente el total).
List<int> splitCents(int total, int n) {
  if (n <= 0) return const [];
  final base = total ~/ n, rest = total - base * n;
  return [for (var i = 0; i < n; i++) base + (i < rest ? 1 : 0)];
}

/// "12,5" / "12.50" / "1.234,56" / "12 €" → céntimos (null si no es válido o es 0).
int? parseMoney(String text) {
  var t = text.replaceAll('€', '').replaceAll(' ', '').trim();
  if (t.isEmpty) return null;
  if (t.contains(',') && t.contains('.')) {
    // el último separador es el decimal
    if (t.lastIndexOf(',') > t.lastIndexOf('.')) {
      t = t.replaceAll('.', '').replaceAll(',', '.');
    } else {
      t = t.replaceAll(',', '');
    }
  } else {
    t = t.replaceAll(',', '.');
  }
  final v = double.tryParse(t);
  if (v == null || v.isNaN || v <= 0 || v > 100000000) return null;
  return (v * 100).round();
}

final _money = NumberFormat.currency(locale: 'es', symbol: '€', decimalDigits: 2);

/// 1250 → "12,50 €" (siempre en positivo).
String fmtMoney(int cents) => _money.format(cents.abs() / 100);
