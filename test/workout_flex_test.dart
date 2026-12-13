import 'dart:io';

import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/training_screen.dart';
import 'package:appgenda/week_plan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Future<void> _settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Store> _store() async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_flex');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  final store = Store();
  await store.load();
  return store;
}

DateTime _d(int y, int m, int d) => DateTime(y, m, d);

// semana de referencia: lunes 2 de marzo de 2026
final mon = _d(2026, 3, 2), tue = _d(2026, 3, 3), wed = _d(2026, 3, 4), thu = _d(2026, 3, 5);

Entry _weekly(Store s, String title, Set<int> days) => Entry(
      id: s.newId(),
      title: title,
      date: _d(2026, 1, 1),
      kind: Kind.entrenamiento,
      repeat: Repeat.dias,
      weekdays: days,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mover una sesión a otro día, con su marca de hecho, y devolverla', () async {
    final s = await _store();
    final legs = _weekly(s, 'Piernas', {1, 4}); // lunes y jueves
    await s.save(legs);

    await s.moveOccurrence(legs, mon, tue);
    expect(legs.occursOn(mon), isFalse);
    expect(legs.occursOn(tue), isTrue);
    expect(legs.movedFrom(tue), mon);
    expect(legs.occursOn(thu), isTrue, reason: 'el resto de la semana sigue igual');
    expect(legs.occursOn(_d(2026, 3, 9)), isTrue, reason: 'el lunes siguiente no cambia');

    // hecho el martes; si luego se mueve al miércoles, la marca viaja con él
    await s.markEntryDone(legs, tue);
    expect(legs.dayDone(tue), isTrue);
    await s.moveOccurrence(legs, tue, wed);
    expect(legs.dayDone(wed), isTrue);
    expect(legs.moves, {'2026-03-02': '2026-03-04'}, reason: 'sin cadenas: sigue siendo «del lunes»');

    // devolverlo a su día deshace el cambio
    await s.restoreOccurrence(legs, wed);
    expect(legs.moves, isEmpty);
    expect(legs.occursOn(mon), isTrue);
    expect(legs.dayDone(mon), isTrue);

    // se guarda y se recupera
    await s.moveOccurrence(legs, mon, tue);
    await s.skipOccurrence(legs, thu);
    final back = Entry.fromJson(legs.toJson());
    expect(back.occursOn(tue), isTrue);
    expect(back.occursOn(mon), isFalse);
    expect(back.occursOn(thu), isFalse);
    expect(back.skippedOn(thu), isTrue);
  });

  test('intercambiar dos entrenamientos de días distintos', () async {
    final s = await _store();
    final legs = _weekly(s, 'Piernas', {1});
    final chest = _weekly(s, 'Pecho', {3});
    await s.save(legs);
    await s.save(chest);
    await s.swapOccurrences(legs, mon, chest, wed);
    expect(legs.occursOn(wed), isTrue);
    expect(legs.occursOn(mon), isFalse);
    expect(chest.occursOn(mon), isTrue);
    expect(chest.occursOn(wed), isFalse);
    // deshacer el intercambio
    await s.swapOccurrences(legs, wed, chest, mon);
    expect(legs.moves, isEmpty);
    expect(chest.moves, isEmpty);
  });

  test('saltar un día con motivo no rompe la racha', () async {
    final s = await _store();
    final today = dateOnly(DateTime.now());
    final e = Entry(
      id: s.newId(),
      title: 'Correr',
      date: today.subtract(const Duration(days: 10)),
      kind: Kind.entrenamiento,
      repeat: Repeat.diaria,
    );
    for (var i = 1; i <= 4; i++) {
      e.doneDays.add(dayKey(today.subtract(Duration(days: i))));
    }
    await s.save(e);
    expect(e.streak(), 4);
    // el de hace 5 días no se hizo: se salta con motivo y la racha continúa
    await s.skipOccurrence(e, today.subtract(const Duration(days: 5)));
    e.doneDays.add(dayKey(today.subtract(const Duration(days: 6))));
    expect(e.streak(), 5, reason: 'el día saltado no cuenta ni rompe');
  });

  testWidgets('Empezar entrenamiento: ofrece hacer hoy el de mañana y lo cuenta como hecho hoy', (t) async {
    late Store store;
    await t.runAsync(() async => store = await _store());
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final today = dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final legs = Entry(
        id: store.newId(), title: 'Piernas', date: tomorrow, kind: Kind.entrenamiento, category: 'Gimnasio');
    await t.runAsync(() => store.save(legs));

    await t.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: TrainingTab(store: store)),
    ));
    await _settle(t);

    // la tarjeta de la semana lo muestra (mañana), salvo en domingo: mañana ya es otra semana
    expect(find.text('Tu semana'), findsOneWidget);
    if (tomorrow.weekday != DateTime.monday) expect(find.text('Piernas'), findsWidgets);

    await t.tap(find.text('Empezar entrenamiento'));
    await _settle(t);
    expect(find.text('¿Qué vas a entrenar?'), findsOneWidget);
    expect(find.textContaining('se pasa a hoy'), findsOneWidget);
    await t.tap(find.text('Piernas').last);
    await _settle(t, 1200);

    expect(legs.occursOn(today), isTrue, reason: 'se ha movido a hoy');
    expect(legs.occursOn(tomorrow), isFalse);
    expect(store.draft?.entryId, legs.id, reason: 'la sesión cuenta para ese entrenamiento');
    expect(store.draft?.forDay, today);
  });

  testWidgets('Tu semana: cambiar de día un entrenamiento y saltar otro desde el menú', (t) async {
    late Store store;
    await t.runAsync(() async => store = await _store());
    await t.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final today = dateOnly(DateTime.now());
    final plus2 = today.add(const Duration(days: 2));
    final plus3 = today.add(const Duration(days: 3));
    final a = Entry(id: store.newId(), title: 'Espalda', date: plus2, kind: Kind.entrenamiento);
    final b = Entry(id: store.newId(), title: 'Natación', date: plus3, kind: Kind.entrenamiento);
    await t.runAsync(() async {
      await store.save(a);
      await store.save(b);
    });
    await t.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(child: WeekPlanCard(store: store))),
    ));
    await _settle(t);
    // la semana puede no incluir +2/+3 si hoy es sábado o domingo: se avanza una semana
    if (find.text('Espalda').evaluate().isEmpty) {
      await t.tap(find.byTooltip('Semana siguiente'));
      await _settle(t);
    }
    if (find.text('Espalda').evaluate().isEmpty) return; // caso límite de fin de semana

    // Espalda: cambiar de día → al de Natación → intercambiar
    await t.tap(find.text('Espalda'));
    await _settle(t);
    await t.tap(find.text('Cambiar de día'));
    await _settle(t);
    await t.tap(find.textContaining('Tienes: Natación'));
    await _settle(t);
    expect(find.text('Intercambiar'), findsOneWidget);
    await t.tap(find.text('Intercambiar'));
    await _settle(t, 1000);
    expect(a.occursOn(plus3), isTrue);
    expect(b.occursOn(plus2), isTrue);
    await t.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(child: WeekPlanCard(key: UniqueKey(), store: store))),
    ));
    await _settle(t);
    if (find.text('Natación').evaluate().isEmpty) {
      await t.tap(find.byTooltip('Semana siguiente'));
      await _settle(t);
    }
    expect(find.textContaining('movido desde'), findsWidgets);

    // Natación: saltar
    await t.tap(find.text('Natación'));
    await _settle(t);
    await t.tap(find.text('Saltar este día'));
    await _settle(t, 1000);
    expect(b.occursOn(plus2), isFalse);
    expect(b.occursOn(plus3), isFalse, reason: 'se salta la sesión (de su día original)');
  });
}
