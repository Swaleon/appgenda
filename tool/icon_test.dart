// Genera los iconos de la app. Ejecutar con:  flutter test tool/icon_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _navy = Color(0xFF0D1B3E);
const _gold = Color(0xFFF2C14E);
const _goldDark = Color(0xFFB8862B);
const _sky = Color(0xFF3E78C2);
const _night = Color(0xFF0A1230);
const _silver = Color(0xFFE6ECF5);

Offset _polar(Offset c, double r, double angleDeg) {
  final a = (angleDeg - 90) * pi / 180;
  return c + Offset(cos(a) * r, sin(a) * r);
}

/// Dibuja el reloj astronómico en un cuadrado de lado [s].
/// [scale] = fracción del lado que ocupa el disco. [mono] = silueta blanca.
void drawClock(Canvas canvas, double s, {double scale = 1, bool mono = false}) {
  final c = Offset(s / 2, s / 2);
  final R = s / 2 * scale;
  final white = Paint()..color = Colors.white;
  Paint stroke(Color col, double w) => Paint()
    ..color = mono ? Colors.white : col
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;
  Paint fill(Color col) => Paint()..color = mono ? Colors.white : col;

  if (!mono) {
    // Disco: cielo arriba, noche abajo
    canvas.drawCircle(
      c,
      R,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(c.dx, c.dy - R),
          Offset(c.dx, c.dy + R),
          [_sky, const Color(0xFF1C3770), _night],
          [0, .5, 1],
        ),
    );
    // Estrellas en la parte nocturna
    final rnd = Random(7);
    for (var i = 0; i < 14; i++) {
      final a = 100 + rnd.nextDouble() * 160;
      final r = R * (.35 + rnd.nextDouble() * .45);
      canvas.drawCircle(_polar(c, r, a), R * (.012 + rnd.nextDouble() * .015),
          white..color = Colors.white.withValues(alpha: .85));
    }
  }

  // Anillo exterior con 24 marcas (horas)
  canvas.drawCircle(c, R * .94, stroke(_gold, R * .07));
  if (!mono) canvas.drawCircle(c, R * .885, stroke(_goldDark, R * .015));
  for (var i = 0; i < 24; i++) {
    final major = i % 6 == 0;
    final p1 = _polar(c, R * (major ? .70 : .76), i * 15.0);
    final p2 = _polar(c, R * .84, i * 15.0);
    canvas.drawLine(p1, p2, stroke(_gold, R * (major ? .045 : .022)));
  }

  // Horizonte (arco) y anillo de la eclíptica descentrado
  final horizon = Rect.fromCircle(center: c.translate(0, R * .55), radius: R * .62);
  canvas.drawArc(horizon, pi * 1.08, pi * .84, false, stroke(_gold, R * .025));
  canvas.drawCircle(c.translate(0, -R * .16), R * .46, stroke(_gold, R * .035));

  // Aguja del sol
  final sunAngle = -55.0;
  final sunPos = _polar(c, R * .56, sunAngle);
  canvas.drawLine(c, _polar(c, R * .68, sunAngle), stroke(_gold, R * .045));
  for (var i = 0; i < 12; i++) {
    canvas.drawLine(_polar(sunPos, R * .13, i * 30.0),
        _polar(sunPos, R * .18, i * 30.0), stroke(_gold, R * .025));
  }
  canvas.drawCircle(sunPos, R * .1, fill(_gold));

  // Aguja de la luna
  final moonAngle = 140.0;
  final moonPos = _polar(c, R * .5, moonAngle);
  canvas.drawLine(c, _polar(c, R * .6, moonAngle), stroke(_silver, R * .035));
  canvas.saveLayer(Rect.fromCircle(center: moonPos, radius: R * .2), Paint());
  canvas.drawCircle(moonPos, R * .1, fill(_silver));
  canvas.drawCircle(moonPos.translate(R * .05, -R * .03), R * .085,
      Paint()..blendMode = BlendMode.clear);
  canvas.restore();

  // Estrella guía en la punta superior
  final star = Path();
  final sc = _polar(c, R * .6, 0);
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? R * .075 : R * .03;
    final p = _polar(sc, r, i * 36.0);
    i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
  }
  star.close();
  canvas.drawPath(star, fill(Colors.white));

  // Eje central
  canvas.drawCircle(c, R * .07, fill(_gold));
  if (!mono) canvas.drawCircle(c, R * .03, fill(_navy));
}

Future<void> _render(String path, int px,
    {double scale = 1, bool mono = false, Color? bg}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final s = px.toDouble();
  if (bg != null) canvas.drawRect(Offset.zero & Size(s, s), Paint()..color = bg);
  drawClock(canvas, s, scale: scale, mono: mono);
  final img = await rec.endRecording().toImage(px, px);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File(path)..createSync(recursive: true);
  f.writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  testWidgets('generar iconos', (tester) async {
    await tester.runAsync(() async {
      const res = 'android/app/src/main/res';
      const dens = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
      for (final d in dens.entries) {
        // Icono clásico (Android < 8)
        await _render('$res/mipmap-${d.key}/ic_launcher.png', (48 * d.value).round(),
            scale: .92);
        // Primer plano del icono adaptativo (108dp, zona segura ~66dp)
        await _render('$res/mipmap-${d.key}/ic_launcher_foreground.png',
            (108 * d.value).round(), scale: .64);
        // Icono monocromo de notificación (24dp)
        await _render('$res/drawable-${d.key}/ic_stat_clock.png',
            (24 * d.value).round(), scale: .95, mono: true);
      }
      // Vista previa grande
      await _render('tool/icon_preview.png', 512, scale: .92);
    });
  });
}
