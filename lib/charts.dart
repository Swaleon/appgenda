import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

class ChartPoint {
  final DateTime x;
  final double y;
  const ChartPoint(this.x, this.y);
}

/// Línea simple con puntos y ejes mínimos.
class LineChart extends StatelessWidget {
  final List<ChartPoint> points;
  final String unit;
  final double height;
  final double? target; // línea de meta
  const LineChart(
      {super.key, required this.points, this.unit = '', this.height = 160, this.target});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (points.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
              points.isEmpty
                  ? 'Sin datos todavía'
                  : 'Necesitas al menos 2 registros para ver la evolución',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.outline)),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(points, unit, cs.primary, cs.outlineVariant,
            cs.onSurfaceVariant, cs.surface, target, cs.tertiary),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<ChartPoint> pts;
  final String unit;
  final Color line, grid, text, bg, tcol;
  final double? target;
  _LinePainter(this.pts, this.unit, this.line, this.grid, this.text, this.bg, this.target, this.tcol);

  TextPainter _tp(String s, {bool bold = false}) => TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                fontSize: 11,
                color: text,
                fontWeight: bold ? FontWeight.bold : null)),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const left = 40.0, bottom = 22.0, top = 8.0, right = 12.0;
    final w = size.width - left - right, h = size.height - bottom - top;
    var minY = pts.map((p) => p.y).reduce(min);
    var maxY = pts.map((p) => p.y).reduce(max);
    if (target != null) {
      minY = min(minY, target!);
      maxY = max(maxY, target!);
    }
    if (maxY - minY < 1e-6) {
      maxY += 1;
      minY -= 1;
    }
    final pad = (maxY - minY) * .12;
    minY -= pad;
    maxY += pad;
    final t0 = pts.first.x.millisecondsSinceEpoch.toDouble();
    final t1 = pts.last.x.millisecondsSinceEpoch.toDouble();
    double px(DateTime d) =>
        left + (t1 == t0 ? w / 2 : (d.millisecondsSinceEpoch - t0) / (t1 - t0) * w);
    double py(double v) => top + h - (v - minY) / (maxY - minY) * h;

    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final v = minY + (maxY - minY) * i / 3;
      final y = py(v);
      canvas.drawLine(Offset(left, y), Offset(size.width - right, y), gp);
      final t = _tp(v.abs() >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1));
      t.paint(canvas, Offset(left - t.width - 6, y - t.height / 2));
    }
    if (target != null) {
      final y = py(target!);
      final tp = Paint()
        ..color = tcol
        ..strokeWidth = 1.6;
      for (var x = left; x < size.width - right; x += 9) {
        canvas.drawLine(Offset(x, y), Offset(min(x + 5, size.width - right), y), tp);
      }
      final tt = _tp('Meta ${target!.toStringAsFixed(target! >= 100 ? 0 : 1)}', bold: true);
      tt.paint(canvas, Offset(size.width - right - tt.width, y - tt.height - 1));
    }
    final f = DateFormat('d MMM', 'es');
    final a = _tp(f.format(pts.first.x)), b = _tp(f.format(pts.last.x));
    a.paint(canvas, Offset(left, size.height - a.height));
    b.paint(canvas, Offset(size.width - right - b.width, size.height - b.height));

    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = Offset(px(pts[i].x), py(pts[i].y));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = line);
    for (var i = 0; i < pts.length; i++) {
      final o = Offset(px(pts[i].x), py(pts[i].y));
      canvas.drawCircle(o, 4.5, Paint()..color = bg);
      canvas.drawCircle(o, 3.2, Paint()..color = line);
    }
    final last = pts.last;
    final lt = _tp('${last.y.toStringAsFixed(last.y >= 100 ? 0 : 1)} $unit', bold: true);
    final lo = Offset(px(last.x), py(last.y));
    lt.paint(canvas,
        Offset(min(lo.dx - lt.width / 2, size.width - lt.width), max(0, lo.dy - 22)));
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}

/// Barras con etiqueta inferior (por ejemplo, minutos por semana).
class BarChart extends StatelessWidget {
  final List<(String, double)> bars;
  final double? goal;
  final double height;
  const BarChart({super.key, required this.bars, this.goal, this.height = 130});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = max(bars.map((b) => b.$2).fold(0.0, max), goal ?? 0);
    final m = maxV <= 0 ? 1.0 : maxV;
    return SizedBox(
      height: height,
      child: Stack(children: [
        if (goal != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 20 + (height - 40) * (goal! / m),
            child: Row(children: [
              Expanded(
                  child: Container(height: 1, color: cs.tertiary.withValues(alpha: .6))),
              const SizedBox(width: 4),
              Text('${goal!.round()}',
                  style: TextStyle(fontSize: 10, color: cs.tertiary)),
            ]),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final b in bars)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (b.$2 > 0)
                  Text(b.$2.round().toString(), style: const TextStyle(fontSize: 10)),
                const SizedBox(height: 2),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  height: max(2.0, (height - 40) * b.$2 / m),
                  decoration: BoxDecoration(
                    color: b == bars.last ? cs.primary : cs.primary.withValues(alpha: .45),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(b.$1, style: TextStyle(fontSize: 10, color: cs.outline)),
              ]),
            ),
        ]),
      ]),
    );
  }
}
