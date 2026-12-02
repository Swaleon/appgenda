import 'dart:io';

import 'package:appgenda/catalog.dart';
import 'package:appgenda/debts.dart';
import 'package:appgenda/main.dart';
import 'package:appgenda/media.dart';
import 'package:appgenda/models.dart';
import 'package:appgenda/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

late Directory _dir;

Future<void> _mocks() async {
  await initializeDateFormatting('es');
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
  _dir = Directory.systemTemp.createTempSync('appgenda_review');
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => _dir.path);
  m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
}

Future<void> _settle(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('copias automáticas: una al día y, si los datos se dañan, se recuperan sin pisarlos', () async {
    await _mocks();
    final s = Store();
    await s.load();
    await s.save(Entry(id: s.newId(), title: 'Dentista', date: DateTime(2026, 5, 4)));
    // al volver a abrir se hace la copia del día
    final s2 = Store();
    await s2.load();
    final backups = await s2.listBackups();
    expect(backups.length, 1);
    expect(DateUtils.isSameDay(backups.first.date, DateTime.now()), isTrue);

    // el archivo principal se corrompe (p. ej. apagado a mitad de guardar)
    File('${_dir.path}/agenda.json').writeAsStringSync('{"entries": [ {roto');
    final s3 = Store();
    await s3.load();
    expect(s3.entries.single.title, 'Dentista', reason: 'recuperado de la copia automática');
    expect(s3.recoveredFrom, isNotNull);
    final damaged = _dir.listSync().where((f) => f.path.contains('agenda-danado-'));
    expect(damaged, isNotEmpty, reason: 'el archivo dañado se aparta, no se borra');

    expect(Store.looksLikeBackup(s3.exportJson()), isTrue);
    expect(Store.looksLikeBackup('hola'), isFalse);
    expect(Store.looksLikeBackup('{"otra": 1}'), isFalse);
  });

  test('buscar en todo: agenda, ocio y cuentas, sin tildes ni mayúsculas', () async {
    await _mocks();
    final s = Store();
    await s.load();
    await s.save(Entry(id: s.newId(), title: 'Revisión médica', date: DateTime(2026, 5, 4)));
    await s.saveMedia(MediaItem(id: s.newMediaId(), kind: MediaKind.pelicula, title: 'Amélie', recommendedBy: 'Ramón'));
    await s.saveDebts([Debt(id: s.newDebtId(), person: 'Ramón', cents: 500, concept: 'Café')]);
    expect(s.search('medica').single.title, 'Revisión médica');
    expect(s.searchMedia('amelie').single.title, 'Amélie');
    expect(s.searchMedia('ramon').single.title, 'Amélie', reason: 'por quién lo recomendó');
    expect(s.searchDebtPeople('RAMON'), ['Ramón']);
    expect(s.searchDebtPeople('cafe'), ['Ramón'], reason: 'por el concepto');
  });

  testWidgets('pestañas: se ocultan las que no uso y la bienvenida se cierra', (t) async {
    await _mocks();
    final store = Store();
    await t.runAsync(() async {
      await Catalog.instance.loadFromString('f\t1972\tThe Godfather\tEl padrino\tCoppola\t47703\t80\n');
      await store.load();
    });
    await t.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(AgendaApp(store: store));
    await _settle(t);

    expect(find.text('¡Bienvenido a tu agenda!'), findsOneWidget, reason: 'instalación nueva');
    await t.tap(find.text('Entendido'));
    await _settle(t);
    expect(find.text('¡Bienvenido a tu agenda!'), findsNothing);
    expect(store.welcomeSeen, isTrue);

    expect(find.bySemanticsLabel('Ocio'), findsWidgets);
    // como al tocar el interruptor en Ajustes: sin esperar a que termine de guardarse
    store.setTabHidden('ocio', true);
    store.setTabHidden('cuentas', true);
    await _settle(t);
    expect(find.bySemanticsLabel('Ocio'), findsNothing);
    expect(find.bySemanticsLabel('Cuentas'), findsNothing);
    // las demás siguen funcionando: ir a Notas desde la barra
    await t.tap(find.bySemanticsLabel('Notas').last);
    await _settle(t, 8);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Notas')), findsOneWidget);

    // y se pueden volver a mostrar
    store.setTabHidden('ocio', false);
    await _settle(t);
    expect(find.bySemanticsLabel('Ocio'), findsWidgets);
  });

  testWidgets('Hoy: de un vistazo muestra lo que me deben y lo que estoy viendo', (t) async {
    await _mocks();
    final store = Store();
    await t.runAsync(() async {
      await Catalog.instance.loadFromString('f\t1972\tThe Godfather\tEl padrino\tCoppola\t47703\t80\n');
      await store.load();
      await store.dismissWelcome();
      await store.saveDebts([Debt(id: store.newDebtId(), person: 'Ana', cents: 1500)]);
      await store.saveMedia(
          MediaItem(id: store.newMediaId(), kind: MediaKind.serie, title: 'Dark', status: MediaStatus.enCurso));
    });
    await t.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(AgendaApp(store: store));
    await _settle(t);
    expect(find.textContaining('Te deben 15,00'), findsOneWidget);
    expect(find.text('Viendo: Dark'), findsOneWidget);
    await t.tap(find.textContaining('Te deben 15,00'));
    await _settle(t, 8);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Cuentas')), findsOneWidget);
  });
}
