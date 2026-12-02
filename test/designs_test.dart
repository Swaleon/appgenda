import 'dart:io';

import 'package:appgenda/designs_screen.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/training_screen.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _waitFor(WidgetTester t, Finder f) async {
  for (var i = 0; i < 50 && f.evaluate().isEmpty; i++) {
    await _settle(t, 1);
  }
}

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

Future<Store> _store(WidgetTester t) async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_designs');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  await t.binding.setSurfaceSize(const Size(400, 1000));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final store = Store();
  await t.runAsync(() => store.load());
  return store;
}

WorkoutDesign _push(Store s) => WorkoutDesign(
      id: s.newDesignId(),
      name: 'Empuje',
      plan: [
        PlanItem(exId: 'press_banca', sets: 3, reps: 8, weight: 60, rest: 120),
        PlanItem(exId: 'plancha', sets: 2, reps: 1, seconds: 40),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('diseño: se guarda y recupera igual, y su copia no cambia el original', () {
    final d = WorkoutDesign(id: 1, name: 'Pierna', category: 'Gimnasio', notes: 'Calentar bien', plan: [
      PlanItem(exId: 'sentadilla', sets: 4, reps: 6, weight: 100, rest: 150),
    ]);
    final back = WorkoutDesign.fromJson(d.toJson());
    expect(back.name, 'Pierna');
    expect(back.notes, 'Calentar bien');
    expect(back.plan.single.weight, 100);
    expect(back.totalSets, 4);
    expect(back.estimatedMinutes, greaterThan(5));
    final copy = d.planCopy();
    copy.first.sets = 10;
    expect(d.plan.first.sets, 4);
  });

  testWidgets('Mis entrenamientos: empezar uno diseñado carga sus ejercicios', (t) async {
    final store = await _store(t);
    await t.runAsync(() => store.saveDesign(_push(store)));
    await t.pumpWidget(_app(Scaffold(body: TrainingTab(store: store))));
    await _settle(t);
    expect(find.text('Mis entrenamientos'), findsOneWidget);
    expect(find.text('Empuje'), findsOneWidget);
    expect(find.textContaining('2 ejercicios · 5 series'), findsOneWidget);

    // «Empezar entrenamiento» lo ofrece también en el selector
    await t.tap(find.text('Empezar entrenamiento'));
    await _settle(t);
    expect(find.text('¿Qué vas a entrenar?'), findsOneWidget);
    await t.tap(find.text('Empuje').last);
    await _waitFor(t, find.text('Press de banca con barra'));
    expect(find.text('Press de banca con barra'), findsOneWidget);
    final log = store.draft!;
    expect(log.title, 'Empuje');
    expect(log.exercises.length, 2);
    expect(log.exercises.first.sets.length, 3);
    expect(log.exercises.first.sets.first.weight, 60, reason: 'con el peso del diseño');
  });

  testWidgets('Apuntar uno ya hecho a partir de un diseño', (t) async {
    final store = await _store(t);
    await t.runAsync(() => store.saveDesign(_push(store)));
    await t.pumpWidget(_app(Scaffold(body: TrainingTab(store: store))));
    await _settle(t);
    await t.tap(find.text('Apuntar uno que ya hice'));
    await _settle(t);
    await t.tap(find.text('Entrenamiento libre').at(1)); // el de ayer
    await _settle(t);
    expect(find.text('¿Cuál hiciste?'), findsOneWidget);
    await t.tap(find.text('Empuje').last);
    await _waitFor(t, find.text('Registrando un entrenamiento ya hecho'));
    expect(find.text('Press de banca con barra'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await _settle(t);
    await t.ensureVisible(find.widgetWithText(FilledButton, 'Guardar entrenamiento'));
    await t.tap(find.widgetWithText(FilledButton, 'Guardar entrenamiento'));
    await _waitFor(t, find.text('¡Entrenamiento guardado!'));
    await t.tap(find.text('Genial'));
    await _settle(t);
    final log = store.finishedLogs.single;
    expect(log.title, 'Empuje');
    expect(log.doneSets, 5);
    expect(DateUtils.isSameDay(log.start, DateTime.now().subtract(const Duration(days: 1))), isTrue);
  });

  testWidgets('Diseñar: guardar exige nombre y ejercicios; guardar una sesión como entrenamiento', (t) async {
    final store = await _store(t);
    final log = WorkoutLog(id: 1, title: 'Entrenamiento libre')
      ..exercises.add(ExerciseLog('sentadilla',
          sets: [SetLog(reps: 8, weight: 80, done: true), SetLog(reps: 8, weight: 80, done: true)], rest: 120));
    await t.pumpWidget(_app(DesignEditorScreen(store: store, initialPlan: planFromLog(log))));
    await _settle(t);
    await t.tap(find.text('Guardar'));
    await _settle(t);
    expect(find.textContaining('Ponle un nombre'), findsOneWidget);
    expect(store.designs, isEmpty);
    await t.enterText(find.widgetWithText(TextField, 'Nombre'), 'Pierna fuerte');
    await t.tap(find.text('Guardar'));
    await _settle(t, 8);
    final d = store.designs.single;
    expect(d.name, 'Pierna fuerte');
    expect(d.plan.single.exId, 'sentadilla');
    expect(d.plan.single.sets, 2);
    expect(d.plan.single.weight, 80);
    expect(d.plan.single.rest, 120);
  });

  test('ningún texto de la app está mal codificado (p. ej. «Ã­» o «ðŸ»)', () {
    final bad = RegExp('[ÂÃâð][\u0080-¿ŒœŠšŸŽžƒˆ˜–—‘’“”†‡•…‰‹›€™]');
    final problems = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (bad.hasMatch(lines[i])) problems.add('${f.path}:${i + 1}');
      }
    }
    expect(problems, isEmpty);
  });
}
