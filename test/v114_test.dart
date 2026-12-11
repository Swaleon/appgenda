import 'dart:convert';
import 'dart:io';

import 'package:appgenda/analysis.dart';
import 'package:appgenda/cardio.dart';
import 'package:appgenda/catalog.dart';
import 'package:appgenda/exercise_guide.dart';
import 'package:appgenda/exercises_data.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/media_import.dart';
import 'package:appgenda/pictogram.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Future<Store> _store() async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_v114');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  final s = Store();
  await s.load();
  return s;
}

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(child: home)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cardio', () {
    test('tiempos, distancias y ritmos', () {
      expect(parseDuration('30'), 1800);
      expect(parseDuration('29:45'), 1785);
      expect(parseDuration('1:05:30'), 3930);
      expect(parseDuration('12,5'), 750);
      expect(parseDuration(''), isNull);
      expect(parseDuration('abc'), isNull);
      expect(fmtDuration(1785), '29:45');
      expect(fmtDuration(3930), '1:05:30');
      expect(fmtDistance(.4), '400 m');
      expect(fmtDistance(2.5), '2,5 km');
      final t = cardioTotals([SetLog(seconds: 1800, km: 6, done: true)]);
      expect(t.pace, 300); // 5:00 /km
      expect(fmtPace(t.pace!), '5:00 /km');
      expect(t.kmh, closeTo(12, .01));
    });

    test('plan de series → sesión con una serie por repetición y su descanso', () {
      final plan = PlanItem(exId: 'correr', sets: 8, km: .4, rest: 90);
      expect(cardioPlanSummary(plan), 'Series 8 × 400 m · descanso 1:30');
      final ex = cardioFromPlan('correr', plan, null);
      expect(ex.isIntervals, isTrue);
      expect(ex.cardioMode, 'dist');
      expect(ex.sets.length, 8);
      expect(ex.rest, 90);
      for (final s in ex.sets) {
        s
          ..seconds = 95
          ..done = true;
      }
      expect(cardioSummary(ex), startsWith('8 × 400 m · descanso 1:30 · ritmo medio 3:58 /km'));
      // continua
      final c = cardioFromPlan('correr', PlanItem(exId: 'correr', sets: 1, seconds: 1800, km: 6), null);
      expect(c.isIntervals, isFalse);
      expect(c.sets.single.seconds, 1800);
      c.sets.single.done = true;
      expect(cardioSummary(c), '30:00 · 6 km · 5:00 /km');
      // se guarda y se recupera
      final back = ExerciseLog.fromJson(ex.toJson());
      expect(back.cardioMode, 'dist');
      final pBack = PlanItem.fromJson(plan.toJson());
      expect(pBack.km, .4);
    });

    testWidgets('panel de cardio: crear series y marcar; continua muestra el ritmo', (t) async {
      final ex = ExerciseLog('correr', rest: 0, sets: [SetLog()]);
      var restarted = 0;
      await t.pumpWidget(_app(CardioPanel(ex: ex, onSetDone: (d) => d ? restarted++ : null, onChanged: () {})));
      // continua: 30 min y 6 km → ritmo
      await t.enterText(find.widgetWithText(TextField, 'Tiempo'), '30');
      await t.enterText(find.widgetWithText(TextField, 'Distancia'), '6');
      await t.pump();
      expect(find.textContaining('Ritmo 5:00 /km'), findsOneWidget);
      // series
      await t.tap(find.text('Series'));
      await t.pump();
      expect(find.text('¿Cómo son tus series?'), findsOneWidget);
      await t.tap(find.text('Crear 6 series'));
      await t.pump();
      expect(ex.sets.length, 6);
      expect(ex.sets.first.km, .4);
      expect(ex.rest, 90);
      await t.enterText(find.byType(TextField).first, '1:35');
      await t.tap(find.byTooltip('Serie hecha').first);
      await t.pump();
      expect(ex.sets.first.done, isTrue);
      expect(ex.sets.first.seconds, 95);
      expect(restarted, 1, reason: 'empieza el descanso entre series');
    });
  });

  group('Metas de cardio', () {
    test('ritmo (más bajo es mejor) y tiempo en una distancia', () {
      final runs = [
        [SetLog(seconds: 1800, km: 5, done: true)], // 6:00 /km
        [SetLog(seconds: 1650, km: 5, done: true)], // 5:30 /km
        [SetLog(seconds: 300, km: 1, done: true), SetLog(seconds: 290, km: 1, done: true)], // series
      ];
      expect(Analysis.cardioMark(runs[0], 'pace', null), 360);
      expect(Analysis.cardioMark(runs[1], 'pace', null), 330);
      expect(Analysis.cardioMark(runs[2], 'km', null), 2);
      expect(Analysis.cardioMark(runs[2], 'min', null), closeTo(9.83, .01));
      expect(Analysis.cardioMark(runs[1], 'time', 5), 1650);
      expect(Analysis.cardioMark(runs[2], 'time', 5), isNull, reason: 'no llegó a 5 km');
      expect(Analysis.cardioText('pace', 330), '5:30 /km');
      expect(Analysis.cardioText('time', 1500), '25:00');
      expect(lowerIsBetter('pace'), isTrue);
      expect(lowerIsBetter('km'), isFalse);
      final g = Goal(id: 1, type: GoalType.exerciseMark, target: 300, exId: 'correr', measure: 'pace');
      final back = Goal.fromJson(g.toJson());
      expect(back.measure, 'pace');
    });
  });

  group('Ejercicios', () {
    test('muchos más ejercicios y todos con guía de técnica', () {
      expect(builtinExercises.length, greaterThanOrEqualTo(540));
      final ids = builtinExercises.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'sin identificadores repetidos');
      for (final e in builtinExercises) {
        expect(patterns.containsKey(e.pattern), isTrue, reason: '${e.name}: animación');
        final g = guideFor(e);
        expect(g, isNotNull, reason: '${e.name}: guía');
        expect(g!.steps.length, greaterThanOrEqualTo(3), reason: e.name);
        expect(g.mistakes, isNotEmpty, reason: e.name);
        expect(breathFor(e, g), isNotEmpty);
      }
      expect(builtinExercise('remo_kroc')?.name, 'Remo Kroc (mancuerna pesada)');
      expect(builtinExercise('fartlek')?.isCardio, isTrue);
    });

    testWidgets('la animación de la técnica se dibuja, cambia de fase y se puede ralentizar', (t) async {
      await t.pumpWidget(_app(TechniqueAnimation(def: builtinExercise('sentadilla_barra') ?? builtinExercises.first)));
      expect(find.text('Posición inicial'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 900));
      expect(find.textContaining('Movimiento'), findsOneWidget);
      await t.tap(find.text('Lento'));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byTooltip('Ver la posición final'));
      await t.pump();
      expect(find.text('Pausa breve'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Ocio', () {
    test('lista incluida: 1000 películas, enlazadas y con sus marcadas', () async {
      final rows = [
        for (final o in jsonDecode(File('assets/lista_1000.json').readAsStringSync()) as List)
          ImportRow((o as Map)['t'] as String,
              year: o['y'] as int?, tag: o['l'] as String, genres: o['g'] as int, starred: o['h'] == 1, qid: (o['q'] ?? 0) as int),
      ];
      expect(rows.length, 1000);
      expect(rows.where((r) => r.starred).length, 54);
      expect(rows.where((r) => r.qid > 0).length, greaterThan(850));
      final s = await _store();
      final cat = Catalog();
      await cat.loadFromString('f\t1972\tThe Godfather\tEl padrino\tFrancis Ford Coppola\t47703\t80\n');
      final r = await importRows(s, rows, bundledListName, catalog: cat);
      expect(r.added, greaterThan(990));
      expect(s.media.length, r.added);
      final p = s.media.firstWhere((m) => m.title == 'El padrino');
      expect(p.creator, 'Francis Ford Coppola');
      expect(p.starred, isTrue);
      expect(p.list, bundledListName);
      expect(p.status, MediaStatus.pendiente);
      // volver a importar no duplica
      final r2 = await importRows(s, rows, bundledListName, catalog: cat);
      expect(r2.added, 0);
      expect(r2.already, rows.length - (rows.length - r.added - r.already));
    });

    test('reimportar completa las que entraron sin ficha, sin duplicar', () async {
      final s = await _store();
      final cat = Catalog();
      await cat.loadFromString('f\t2007\tAtonement\tExpiación, más allá de la pasión\tJoe Wright\t217010\t80\n');
      final r1 = await importRows(s, const [ImportRow('Expiación', year: 2007, starred: true)], bundledListName, catalog: cat);
      expect(r1.added, 1);
      expect(s.media.single.qid, 0);
      final r2 = await importRows(s, const [ImportRow('Expiación', year: 2007, qid: 217010)], bundledListName, catalog: cat);
      expect(r2.added, 0);
      expect(r2.completed, 1);
      final m = s.media.single;
      expect(m.qid, 217010);
      expect(m.creator, 'Joe Wright');
      expect(m.title, 'Expiación');
      expect(m.starred, isTrue);
      final r3 = await importRows(s, const [ImportRow('Expiación', year: 2007, qid: 217010)], bundledListName, catalog: cat);
      expect(r3.completed, 0);
      expect(s.media.length, 1);
    });

    test('lee tu Excel original (si está en el equipo)', () {
      final f = File('C:/Users/HÉCTOR/.claude/uploads/5bcd18d8-6d7e-488d-bfa3-4b219243d358/dd695663-Mis_1000_pel_culas_pendientes.xlsx');
      if (!f.existsSync()) return;
      final sheets = readXlsx(f.readAsBytesSync());
      expect(sheets.keys, contains('Drama'));
      final rows = rowsFromSheets(sheets);
      expect(rows.length, 1000);
      expect(rows.first.title, isNotEmpty);
      expect(rows.where((r) => r.starred).length, 54);
      expect(rows.firstWhere((r) => r.title == 'Titanic').year, 1997);
      expect(rows.firstWhere((r) => r.title == 'Titanic').genres & genreBitRomance(), isNot(0));
    });

    test('CSV con cabecera o sin ella', () {
      final a = rowsFromCsv('Título;Año;Nota\nOrigen;2010;sí\n"Amélie";2001;\n', 'Mi lista');
      expect(a.map((r) => r.title), ['Origen', 'Amélie']);
      expect(a.first.year, 2010);
      expect(a.first.starred, isTrue);
      final b = rowsFromCsv('Matrix\nAlien\n', 'X');
      expect(b.length, 2);
    });

    test('libros: progreso de lectura por páginas', () {
      final m = MediaItem(id: 1, kind: MediaKind.libro, title: 'x', pages: 400, page: 100);
      expect(m.readFraction, .25);
      final back = MediaItem.fromJson(m.toJson());
      expect(back.pages, 400);
      expect(back.page, 100);
      expect(MediaItem(id: 2, kind: MediaKind.pelicula, title: 'y').readFraction, isNull);
    });
  });
}

int genreBitRomance() => 1 << 11;
