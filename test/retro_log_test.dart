import 'dart:io';

import 'package:appgenda/models.dart';
import 'package:appgenda/session_screen.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/training_screen.dart';
import 'package:appgenda/week_plan.dart';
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

/// Espera (como mucho ~5 s) a que aparezca algo que depende de escribir en disco.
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
  final dir = Directory.systemTemp.createTempSync('appgenda_retro');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  await t.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final store = Store();
  await t.runAsync(() => store.load());
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Apuntar ayer un entrenamiento programado con sus ejercicios y luego editarlo', (t) async {
    final store = await _store(t);
    final yesterday = dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    final legs = Entry(
      id: store.newId(),
      title: 'Pierna',
      date: yesterday,
      kind: Kind.entrenamiento,
      category: 'Gimnasio',
      times: [19 * 60],
      plan: [PlanItem(exId: 'sentadilla', sets: 2, reps: 10, weight: 60)],
    );
    await t.runAsync(() => store.save(legs));

    await t.pumpWidget(_app(Scaffold(body: TrainingTab(store: store))));
    await _settle(t);

    // botón para apuntar uno ya hecho → ayer → «Pierna»
    await t.tap(find.text('Apuntar uno que ya hice'));
    await _settle(t);
    expect(find.text('¿Qué entrenamiento quieres apuntar?'), findsOneWidget);
    expect(find.text('Ayer'), findsWidgets); // también puede salir en «Tu semana»
    await t.tap(find.text('Pierna').last);
    await _settle(t);

    // pantalla de registro a posteriori: sin cronómetro, con la fecha de ayer y el plan precargado
    expect(find.text('Registrando un entrenamiento ya hecho'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
    expect(find.text('Sentadilla con barra'), findsOneWidget);
    expect(store.logs, isEmpty, reason: 'nada se guarda hasta pulsar «Guardar»');

    await t.tap(find.text('Guardar'));
    await _settle(t);
    expect(find.text('Guardar entrenamiento'), findsWidgets);
    expect(find.text('¿Cuánto duró? (minutos)'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '¿Cuánto duró? (minutos)'), '50');
    await t.tap(find.widgetWithText(FilledButton, 'Guardar entrenamiento'));
    await _settle(t, 10);
    await _waitFor(t, find.text('¡Entrenamiento guardado!'));
    expect(find.text('¡Entrenamiento guardado!'), findsOneWidget);
    await t.tap(find.text('Genial'));
    await _settle(t);

    final log = store.finishedLogs.single;
    expect(DateUtils.isSameDay(log.start, yesterday), isTrue, reason: 'con la fecha de ayer, no la de hoy');
    expect(log.start.hour, 19, reason: 'a la hora programada');
    expect(log.minutes, 50);
    expect(log.end, log.start.add(const Duration(minutes: 50)));
    expect(log.doneSets, 2, reason: 'las series con datos cuentan como hechas');
    expect(log.entryId, legs.id);
    expect(legs.dayDone(yesterday), isTrue, reason: 'el programado de ayer queda hecho');
    expect(logOf(store, legs, yesterday), isNotNull);

    // editar después: añadir una serie más desde el detalle del historial
    await t.pumpWidget(_app(LogDetailScreen(store: store, log: log)));
    await _settle(t);
    await t.tap(find.byTooltip('Editar: añadir o corregir ejercicios'));
    await _settle(t);
    expect(find.text('Editando un entrenamiento'), findsOneWidget);
    await t.tap(find.text('Añadir serie').first);
    await _settle(t);
    await t.tap(find.text('Guardar'));
    await _settle(t);
    final field = find.widgetWithText(TextField, '¿Cuánto duró? (minutos)');
    expect(t.widget<TextField>(field).controller!.text, '50', reason: 'conserva la duración');
    await t.ensureVisible(find.widgetWithText(FilledButton, 'Guardar entrenamiento'));
    await _settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Guardar entrenamiento'));
    await _settle(t, 15);
    await _waitFor(t, find.text('Cambios guardados'));
    expect(find.text('Cambios guardados'), findsOneWidget);
    await t.tap(find.text('Genial'));
    await _settle(t);
    expect(store.finishedLogs.single.doneSets, 3);
    expect(DateUtils.isSameDay(store.finishedLogs.single.start, yesterday), isTrue);
  });

  testWidgets('Salir sin guardar un registro nuevo no deja nada apuntado', (t) async {
    final store = await _store(t);
    await t.pumpWidget(_app(Builder(
        builder: (c) => Scaffold(
            body: Center(
                child: TextButton(
                    onPressed: () => logPastWorkout(c, store,
                        day: DateTime.now().subtract(const Duration(days: 3))),
                    child: const Text('abrir')))))));
    await t.tap(find.text('abrir'));
    await _settle(t);
    expect(find.text('Añade los ejercicios que hiciste y apunta sus series.'), findsOneWidget);
    // guardar sin ejercicios no se permite: se explica
    await t.tap(find.text('Guardar'));
    await _settle(t);
    expect(find.textContaining('Añade al menos un ejercicio'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await _settle(t);
    expect(store.logs, isEmpty);
    expect(store.draft, isNull);
  });
}
