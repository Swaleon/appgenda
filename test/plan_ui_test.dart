import 'dart:io';

import 'package:appgenda/edit_screen.dart';
import 'package:appgenda/main.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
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
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump(const Duration(milliseconds: 100));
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

Future<Store> _setup(WidgetTester t) async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_test');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  await t.binding.setSurfaceSize(const Size(380, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final store = Store();
  await t.runAsync(() => store.load());
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Editar entrenamiento: ejercicios, plantilla y guardar', (t) async {
    final store = await _setup(t);
    await t.pumpWidget(_app(EditScreen(
        store: store,
        initialDate: dateOnly(DateTime.now()),
        initialKind: Kind.entrenamiento)));
    await _settle(t);

    // Añadir un ejercicio desde la biblioteca
    final add = find.text('Añadir ejercicios');
    await t.ensureVisible(add);
    await t.tap(add);
    await _settle(t);
    await t.enterText(find.byType(TextField).first, 'sentadilla');
    await _settle(t);
    await t.tap(find.text('Sentadilla con barra').first);
    await _settle(t);
    await t.tap(find.text('Añadir 1'));
    await _settle(t);
    expect(find.text('Sentadilla con barra'), findsOneWidget);
    expect(find.textContaining('3 × 10'), findsOneWidget);

    // Cargar plantilla (sustituye el plan)
    final tpl = find.text('Plantillas');
    await t.ensureVisible(tpl);
    await t.tap(tpl);
    await _settle(t);
    await t.tap(find.text('Pierna').first);
    await _settle(t);
    await t.tap(find.text('Sustituir'));
    await _settle(t);
    expect(find.text('Prensa de piernas'), findsOneWidget);

    // Editar series de un ejercicio
    await t.drag(find.text('Plantillas'), const Offset(0, 300)); // baja la vista
    await _settle(t);
    await t.tap(find.text('Prensa de piernas'));
    await _settle(t);
    expect(find.text('Series'), findsOneWidget);
    await t.tap(find.text('Listo'));
    await _settle(t);

    // Guardar (hace falta un nombre)
    await t.drag(find.text('Plantillas'), const Offset(0, 1500)); // arriba del todo
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Nombre'), 'Pierna lunes');
    await t.tap(find.text('Guardar'));
    await _settle(t, 1500);
    expect(store.entries.length, 1);
    final e = store.entries.single;
    expect(e.kind, Kind.entrenamiento);
    expect(e.plan.length, 6);
    expect(e.plan.first.exId, 'sentadilla');
  });

  testWidgets('Deslizar entre las 8 pestañas', (t) async {
    final store = await _setup(t);
    await t.pumpWidget(AgendaApp(store: store));
    await _settle(t);

    Finder title(String s) =>
        find.descendant(of: find.byType(AppBar), matching: find.text(s));
    Future<void> swipe(double dx, {bool wait = false}) async {
      await t.drag(find.byType(PageView).first, Offset(dx, 0));
      await _settle(t);
      // espera a que la página termine de encajar (mientras se mueve no acepta toques)
      for (var i = 0; wait && i < 15; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    String shown() => t
        .widgetList<Text>(find.descendant(of: find.byType(AppBar), matching: find.byType(Text)))
        .map((e) => e.data)
        .join(', ');
    expect(title('Hoy'), findsOneWidget);
    for (final s in ['Calendario', 'Entrenamiento', 'Rutinas', 'Eventos', 'Ocio']) {
      await swipe(-300);
      expect(title(s), findsOneWidget, reason: 'debería estar en $s; AppBar muestra ${shown()}');
    }
    // «Ocio» tiene 4 secciones deslizables: se recorren y después llega «Cuentas»
    var n = 0;
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    while (title('Cuentas').evaluate().isEmpty && n < 6) {
      await swipe(-300, wait: true);
      n++;
    }
    expect(n, greaterThanOrEqualTo(3), reason: 'antes hay que recorrer las secciones de Ocio');
    expect(title('Cuentas'), findsOneWidget, reason: shown());
    expect(find.text('Apuntar'), findsOneWidget); // su botón
    await swipe(-300);
    expect(title('Notas'), findsOneWidget, reason: shown());
    // y volver atrás
    await swipe(300);
    expect(title('Cuentas'), findsOneWidget, reason: shown());
    await swipe(300);
    expect(title('Ocio'), findsOneWidget, reason: shown());
  });
}
