// Hoja de contactos de pictogramas:  flutter test tool/pictogram_sheet_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:appgenda/exercises_data.dart';
import 'package:appgenda/pictogram.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('hoja', (tester) async {
    await tester.runAsync(() async {
      final ids = patterns.keys.toList();
      final equip = <String, String>{};
      for (final e in builtinExercises) {
        equip.putIfAbsent(e.pattern, () => e.equipment);
      }
      final missing = {for (final e in builtinExercises) e.pattern}.where((p) => !patterns.containsKey(p) && p.isNotEmpty);
      // ignore: avoid_print
      print('SIN PATRON: $missing');
      const cols = 12, cell = 140.0;
      final rows = (ids.length / cols).ceil();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(Rect.fromLTWH(0, 0, cols * cell, rows * cell), Paint()..color = Colors.white);
      for (var i = 0; i < ids.length; i++) {
        c.save();
        c.translate((i % cols) * cell, (i ~/ cols) * cell);
        c.clipRect(const Rect.fromLTWH(0, 0, cell, cell));
        c.drawRect(const Rect.fromLTWH(0, 0, cell, cell), Paint()..color = const Color(0xFFF4F4FA)..style = PaintingStyle.stroke);
        PictogramPainter(ids[i], 0, const Color(0xFF3F51B5), equipment: equip[ids[i]] ?? '')
            .paint(c, const Size(cell, cell));
        c.restore();
      }
      final img = await rec.endRecording().toImage((cols * cell).toInt(), (rows * cell).toInt());
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('tool/pictogram_sheet.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      for (var r = 0; r < rows; r++) {
        // ignore: avoid_print
        print('fila ${r + 1}: ${ids.skip(r * cols).take(cols).join(', ')}');
      }
    });
  });
}
