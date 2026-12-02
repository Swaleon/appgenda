import 'dart:io';

import 'package:appgenda/body3d.dart';
import 'package:appgenda/analysis.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/training_screen.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Future<void> _settle(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    // deja terminar la E/S real (guardado en disco) entre fotogramas
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Entreno: panel, mapa corporal, sesión completa', (t) async {
    await initializeDateFormatting('es');
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
    final dir = Directory.systemTemp.createTempSync('appgenda_test');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
    messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);

    await t.binding.setSurfaceSize(const Size(380, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));

    final store = Store();
    await t.runAsync(() => store.load());

    final today = dateOnly(DateTime.now());
    final entry = Entry(
      id: store.newId(),
      title: 'Empuje',
      date: today,
      kind: Kind.entrenamiento,
      category: 'Gimnasio',
      times: [18 * 60],
      plan: [
        PlanItem(exId: 'press_banca', sets: 2, reps: 8, weight: 60),
        PlanItem(exId: 'plancha', sets: 1, reps: 1, seconds: 40),
        PlanItem(exId: 'correr', sets: 1, reps: 1, seconds: 600),
      ],
    );
    await t.runAsync(() => store.save(entry));
    await t.runAsync(() => store.addWeight(today, 72.5));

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

    // Panel vacío: botón principal y tarjeta del plan de hoy
    expect(find.text('Empezar entrenamiento'), findsOneWidget);
    expect(find.text('Hoy: Empuje'), findsOneWidget);

    // Tocar el pecho en el cuerpo 3D abre la hoja del músculo
    await t.scrollUntilVisible(find.byType(Body3DView), 250, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byType(Body3DView));
    await _settle(t);
    Offset chestPoint() {
      final r = t.getRect(find.byType(Body3DView));
      final size = Size(r.width, 440);
      const pal = BodyPalette(Color(0xFFDDDDDD), Color(0xFFBBBBBB));
      final frame = BodyRenderer(BodyModel.instance).render(size, .45, .06, 1.0, pal, const {}, null);
      for (var y = 0.0; y < size.height; y += 4) {
        for (var x = 0.0; x < size.width; x += 4) {
          if (frame.hit(Offset(x, y)) == Muscle.pecho) return r.topLeft + Offset(x, y);
        }
      }
      fail('no se encontró el pecho en el modelo');
    }

    await t.tapAt(chestPoint());
    await _settle(t);
    expect(find.text('Pectoral mayor'), findsWidgets);
    expect(find.textContaining('Aún no has trabajado'), findsOneWidget);
    await t.tapAt(const Offset(10, 10)); // cerrar
    await _settle(t);

    // Empezar el entreno planificado de hoy (está arriba del todo)
    for (final st in t.stateList<ScrollableState>(find.byType(Scrollable))) {
      if (st.position.axis == Axis.vertical) st.position.jumpTo(0);
    }
    await _settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Empezar').first);
    await _settle(t);
    for (var i = 0; i < 30 && find.text('Press de banca con barra').evaluate().isEmpty; i++) {
      await _settle(t, 1); // se abre tras guardar en disco
    }
    expect(find.text('Press de banca con barra'), findsOneWidget);
    expect(find.text('Terminar'), findsOneWidget);

    // Marcar la primera serie (repeticiones precargadas desde el plan)
    final checks = find.byIcon(Icons.check_circle_outline);
    expect(checks, findsWidgets);
    await t.tap(checks.first);
    await _settle(t);
    expect(find.text('Descanso'), findsOneWidget); // barra de descanso activa
    expect(store.draft!.exercises.first.sets.first.done, isTrue);

    // Terminar
    await t.tap(find.text('Terminar'));
    await _settle(t);
    expect(find.text('Terminar entrenamiento'), findsOneWidget);
    await t.tap(find.text('Guardar entrenamiento'));
    await _settle(t, 2000);
    expect(find.text('¡Entrenamiento guardado!'), findsOneWidget);
    await t.tap(find.text('Genial'));
    await _settle(t);

    expect(store.draft, isNull);
    expect(store.finishedLogs.length, 1);
    expect(store.finishedLogs.first.doneSets, 1);
    expect(entry.dayDone(today), isTrue);

    // El panel ahora refleja el entreno: el pecho ya no está "sin trabajar"
    await t.scrollUntilVisible(find.byType(Body3DView), 250, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byType(Body3DView));
    await _settle(t);
    await t.tapAt(chestPoint()); // el diseño cambió: se recalcula
    await _settle(t);
    expect(find.textContaining('Aún no has trabajado'), findsNothing);
    expect(find.textContaining('Trabajado hoy'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await _settle(t);

    // Pantallas secundarias
    for (final screen in <Widget>[
      HistoryScreen(store: store),
      ExerciseProgressScreen(store: store),
      WeightScreen(store: store),
    ]) {
      await t.pumpWidget(MaterialApp(
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: screen,
      ));
      await _settle(t);
    }
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), null);
    dir.deleteSync(recursive: true);
  });
}
