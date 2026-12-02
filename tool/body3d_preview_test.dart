// Vista previa del cuerpo 3D:  flutter test tool/body3d_preview_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:appgenda/analysis.dart';
import 'package:appgenda/body3d.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cuerpo 3d', (tester) async {
    await tester.runAsync(() async {
      final st = <Muscle, MuscleStatus>{};
      const cycle = [RecState.recovering, RecState.almost, RecState.recovered];
      for (final m in Muscle.values) {
        st[m] = MuscleStatus(m, cycle[m.index % 3], null, null, 1);
      }
      const pal = BodyPalette(Color(0xFFE2E2EA), Color(0xFFB4B8C6));
      const w = 320.0, h = 560.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(const Rect.fromLTWH(0, 0, w * 4, h), Paint()..color = const Color(0xFFFFFFFF));
      final yaws = [0.0, 0.8, 1.5708, 3.1416];
      for (var i = 0; i < 4; i++) {
        c.save();
        c.translate(i * w, 0);
        c.clipRect(const Rect.fromLTWH(0, 0, w, h));
        final f = BodyRenderer(BodyModel.instance).render(const Size(w, h), yaws[i], .05, 1.0, pal, st, null);
        final v = ui.Vertices.raw(ui.VertexMode.triangles, f.positions, colors: f.colors);
        c.drawVertices(v, BlendMode.src, Paint());
        c.restore();
      }
      final img = await rec.endRecording().toImage((w * 4).toInt(), h.toInt());
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('tool/body3d_preview.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('tris=${BodyModel.instance.triangleCount} verts=${BodyModel.instance.pos.length ~/ 3}');
    });
  });
}
