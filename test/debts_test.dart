import 'dart:io';

import 'package:appgenda/debts.dart';
import 'package:appgenda/debts_screen.dart';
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
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Store> _setup(WidgetTester t) async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  final dir = Directory.systemTemp.createTempSync('appgenda_debts');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
  await t.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final store = Store();
  await t.runAsync(() => store.load());
  return store;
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

void main() {
  test('dividir céntimos: partes casi iguales que suman el total', () {
    expect(splitCents(1000, 3), [334, 333, 333]);
    expect(splitCents(1000, 3).reduce((a, b) => a + b), 1000);
    expect(splitCents(5, 2), [3, 2]);
    expect(splitCents(100, 0), isEmpty);
  });

  test('leer cantidades escritas de muchas formas', () {
    expect(parseMoney('12,5'), 1250);
    expect(parseMoney('12.50'), 1250);
    expect(parseMoney('1.234,56'), 123456);
    expect(parseMoney('1,234.56'), 123456);
    expect(parseMoney('7 €'), 700);
    expect(parseMoney('0'), isNull);
    expect(parseMoney('-3'), isNull);
    expect(parseMoney('abc'), isNull);
    expect(parseMoney(''), isNull);
  });

  test('saldos por persona: suman deudas y pagos, sin importar mayúsculas ni tildes', () {
    final d = [
      Debt(id: 1, person: 'Ana', cents: 1000),
      Debt(id: 2, person: 'ana ', cents: 500),
      Debt(id: 3, person: 'Ána', cents: -1500, payment: true),
      Debt(id: 4, person: 'Pablo', cents: -2000),
      Debt(id: 5, person: 'Luis', cents: 300),
    ];
    final b = balances(d);
    expect(b.map((x) => x.person), ['Pablo', 'Luis', 'Ana'], reason: 'pendientes primero, mayor importe primero');
    expect(b.last.cents, 0);
    expect(b.first.cents, -2000);
    expect(fmtMoney(-2000), contains('20,00'));
  });

  testWidgets('Cuentas: dividir una cena entre varios, cobrar a uno y apuntar lo que debo', (t) async {
    final store = await _setup(t);
    await t.pumpWidget(_app(Scaffold(body: DebtsTab(store: store))));
    await _settle(t);
    expect(find.textContaining('Apunta aquí el dinero'), findsOneWidget);

    // Cena de 30 € que pagué yo, entre Ana, Pablo y yo
    await t.tap(find.text('Apuntar una cuenta'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Nombre'), 'Ana');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Añadir otra persona'), 'Pablo');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Cantidad por persona'), '30');
    await _settle(t);
    await t.tap(find.text('Dividir el total'));
    await _settle(t);
    expect(find.textContaining('Ana te debe 10,00'), findsOneWidget, reason: 'vista previa del reparto');
    await t.enterText(find.widgetWithText(TextField, '¿Por qué? (opcional)'), 'Cena');
    await t.ensureVisible(find.text('Guardar'));
    await t.tap(find.text('Guardar'));
    await _settle(t, 1000);

    expect(store.debts.length, 2);
    expect(store.balanceOf('Ana'), 1000);
    expect(store.balanceOf('Pablo'), 1000);
    expect(find.text('Pendientes'), findsOneWidget);
    expect(find.textContaining('20,00'), findsWidgets); // te deben 20 € en total

    // Ana me paga
    await t.tap(find.text('Ana'));
    await _settle(t);
    expect(find.text('Ana te debe 10,00 €'.replaceAll(' €', ' €')), findsOneWidget);
    await t.tap(find.text('Me ha pagado'));
    await _settle(t);
    await t.tap(find.text('Guardar pago'));
    await _settle(t, 1000);
    expect(store.balanceOf('Ana'), 0);
    expect(find.text('Estáis en paz'), findsOneWidget);
    // volver a la lista (esperando a que la pantalla de Ana se cierre del todo)
    for (var i = 0; i < 20 && find.byType(PersonDebtsScreen).evaluate().isNotEmpty; i++) {
      if (find.byType(BackButton).evaluate().isNotEmpty) await t.tap(find.byType(BackButton), warnIfMissed: false);
      await _settle(t, 3);
    }
    await _settle(t);
    expect(find.text('Al día'), findsWidgets);

    // Le debo 5 € a Luis
    // pantalla limpia (sin avisos pendientes) para el siguiente apunte
    await t.pumpWidget(const SizedBox()); // desmonta la navegación anterior por completo
    await _settle(t, 2);
    await t.pumpWidget(_app(Scaffold(body: DebtsTab(key: UniqueKey(), store: store))));
    await _settle(t);
    await t.tap(find.text('Apuntar'));
    await _settle(t);
    await t.tap(find.text('Debo yo'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Nombre'), 'Luis');
    await t.enterText(find.widgetWithText(TextField, 'Cantidad'), '5');
    await _settle(t);
    await t.ensureVisible(find.text('Guardar'));
    await t.tap(find.text('Guardar'));
    await _settle(t, 1000);
    expect(store.balanceOf('Luis'), -500);
    expect(find.textContaining(RegExp(r'^le debes'), findRichText: true), findsOneWidget);
    expect(find.textContaining(RegExp(r'^te debe '), findRichText: true), findsOneWidget); // Pablo
  });
}
