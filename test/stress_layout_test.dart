import 'dart:io';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/debts.dart';
import 'package:appgenda/main.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/note.dart';
import 'package:appgenda/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Recorre la app en un móvil pequeño con letra grande y comprueba que no haya
/// desbordamientos ni errores de dibujo.
void main() {
  for (final (w, scale) in [(320.0, 1.3), (360.0, 1.0), (411.0, 1.6)]) {
    testWidgets('Pantallas sin desbordes: ${w.toInt()} px, letra x$scale', (t) async {
      await initializeDateFormatting('es');
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
      final dir = Directory.systemTemp.createTempSync('appgenda_stress');
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
      m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 720);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(() {
        t.view.reset();
        t.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final store = Store();
      await t.runAsync(() async {
        await Catalog.instance.loadFromString('f\t1972\tThe Godfather\tEl padrino\tFrancis Ford Coppola\t47703\t80\n');
        await store.load();
        final today = dateOnly(DateTime.now());
        await store.save(Entry(
            id: store.newId(),
            title: 'Reunión muy importante con un título bastante largo para ver cómo se corta',
            date: today,
            times: [9 * 60, 13 * 60 + 30],
            priority: 1,
            remind: 30,
            notes: 'Notas'));
        await store.save(Entry(
            id: store.newId(),
            title: 'Ibuprofeno',
            date: today,
            kind: Kind.medicamento,
            repeat: Repeat.diaria,
            times: [8 * 60, 20 * 60],
            dose: '600 mg',
            stock: 3));
        await store.save(Entry(
            id: store.newId(),
            title: 'Pierna y glúteo',
            date: today,
            kind: Kind.entrenamiento,
            repeat: Repeat.dias,
            weekdays: {1, 3, 5},
            category: 'Gimnasio',
            duration: 60));
        await store.save(Entry(
            id: store.newId(), title: 'Cumpleaños de Ana', date: today.add(const Duration(days: 3)), kind: Kind.evento));
        await store.saveMedia(MediaItem(
            id: store.newMediaId(),
            kind: MediaKind.pelicula,
            title: 'El señor de los anillos: la comunidad del anillo',
            altTitle: 'The Lord of the Rings: The Fellowship of the Ring',
            year: 2001,
            creator: 'Peter Jackson',
            status: MediaStatus.terminado,
            rating: 9,
            review: 'Una maravilla de principio a fin, con una banda sonora increíble',
            recommendedBy: 'Maximiliano Fernández',
            company: 2,
            watchedWith: 'Ana, Pablo, Luis',
            genres: 3,
            finished: today));
        await store.saveDebts([
          Debt(id: store.newDebtId(), person: 'Maximiliano Fernández de la Torre', cents: 123456, concept: 'Viaje'),
          Debt(id: store.newDebtId(), person: 'Ana', cents: -2050, concept: 'Cena'),
        ]);
        final n = Note(id: store.newNoteId(), title: 'Idea para el verano', body: 'Aprender a tocar la guitarra este verano sin falta', isGoal: true);
        await store.saveNote(n);
      });

      final errors = <String>[];
      Future<void> settle([int n = 6]) async {
        for (var i = 0; i < n; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await t.pump(const Duration(milliseconds: 100));
          final e = t.takeException();
          if (e != null) errors.add('$e'.split('\n').first);
        }
      }

      await t.pumpWidget(AgendaApp(store: store));
      await settle();
      const tabs = ['Hoy', 'Calendario', 'Entrenamiento', 'Rutinas', 'Eventos', 'Ocio', 'Cuentas', 'Notas'];
      for (var i = 0; i < tabs.length; i++) {
        await t.tap(find.bySemanticsLabel(tabs[i]).last);
        await settle(8);
        // baja hasta el final de la pestaña
        final scrollables = find.byType(Scrollable);
        if (scrollables.evaluate().isNotEmpty) {
          for (final st in t.stateList<ScrollableState>(scrollables)) {
            if (st.position.axis == Axis.vertical && st.position.maxScrollExtent > 0) {
              st.position.jumpTo(st.position.maxScrollExtent);
            }
          }
          await settle(2);
        }
        expect(errors, isEmpty, reason: 'pestaña ${tabs[i]}: ${errors.toSet().join(' | ')}');
      }
      // Ajustes
      await t.tap(find.byTooltip('Ajustes'));
      await settle(6);
      for (final st in t.stateList<ScrollableState>(find.byType(Scrollable))) {
        if (st.position.axis == Axis.vertical) st.position.jumpTo(st.position.maxScrollExtent);
      }
      await settle(2);
      expect(errors, isEmpty, reason: 'Ajustes: ${errors.toSet().join(' | ')}');
    });
  }
}
