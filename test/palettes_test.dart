import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:appgenda/main.dart';
import 'package:appgenda/store.dart';
import 'package:appgenda/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

double _lum(Color c) {
  double ch(double v) => v <= .03928 ? v / 12.92 : pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * ch(c.r) + .7152 * ch(c.g) + .0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (max(x, y) + .05) / (min(x, y) + .05);
}

void main() {
  test('paletas: nombres únicos y texto legible sobre cada color (claro y oscuro)', () {
    expect(palettes.map((p) => p.id).toSet().length, palettes.length);
    expect(palettes.length, greaterThanOrEqualTo(30));
    for (final g in PaletteGroup.values) {
      expect(palettes.where((p) => p.group == g).length, greaterThanOrEqualTo(8), reason: '$g');
    }
    for (final p in palettes) {
      for (final b in Brightness.values) {
        final s = p.scheme(b);
        final pairs = {
          'primary': (s.primary, s.onPrimary),
          'secondary': (s.secondary, s.onSecondary),
          'tertiary': (s.tertiary, s.onTertiary),
          'primaryContainer': (s.primaryContainer, s.onPrimaryContainer),
          'secondaryContainer': (s.secondaryContainer, s.onSecondaryContainer),
          'tertiaryContainer': (s.tertiaryContainer, s.onTertiaryContainer),
          'surface': (s.surface, s.onSurface),
        };
        pairs.forEach((name, c) {
          expect(contrast(c.$1, c.$2), greaterThan(4.5), reason: '${p.name} ($b) $name');
        });
      }
    }
    // las combinaciones tienen de verdad tres colores distintos
    for (final p in palettes.where((p) => p.group == PaletteGroup.combinada)) {
      final s = p.scheme(Brightness.light);
      final hues = [s.primary, s.secondary, s.tertiary].map((c) => HSLColor.fromColor(c).hue).toList();
      double d(double a, double b) => min((a - b).abs(), 360 - (a - b).abs());
      expect(d(hues[0], hues[1]) > 20 || d(hues[0], hues[2]) > 20, isTrue, reason: p.name);
    }
    expect(paletteById('no-existe').id, 'cosmos');
  });

  testWidgets('Ajustes: «Sorpréndeme» cambia de paleta y los degradados se pueden quitar', (t) async {
    await initializeDateFormatting('es');
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Madrid'));
    final dir = Directory.systemTemp.createTempSync('appgenda_pal');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => dir.path);
    m.setMockMethodCallHandler(const MethodChannel('dexterous.com/flutter/local_notifications'), (c) async => null);
    await t.binding.setSurfaceSize(const Size(420, 1900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final store = Store();
    await t.runAsync(() => store.load());
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: ListenableBuilder(
        listenable: store,
        builder: (_, _) => MaterialApp(
          theme: buildTheme(paletteById(store.paletteId), Brightness.light),
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SettingsScreen(store: store),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Combinaciones de color'), findsOneWidget);
    expect(find.text('Caribe'), findsOneWidget);

    // imagen para revisar el aspecto (solo si se pide con APPGENDA_SHOT)
    final shot = Platform.environment['APPGENDA_SHOT'];
    if (shot != null) {
      await t.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File(shot).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    final before = store.paletteId;
    await t.tap(find.text('Sorpréndeme'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 300));
    expect(store.paletteId, isNot(before));

    await t.tap(find.text('Retro 80'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 300));
    expect(store.paletteId, 'retro');

    expect(store.gradients, isTrue);
    await t.tap(find.text('Degradados de color'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump(const Duration(milliseconds: 300));
    expect(store.gradients, isFalse);
  });
}
