import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'analysis.dart';
import 'workout.dart';

const stateColors = {
  RecState.recovering: Color(0xFFE53935),
  RecState.almost: Color(0xFFFFA000),
  RecState.recovered: Color(0xFF43A047),
};

const stateLabels = {
  RecState.recovering: 'Recuperándose',
  RecState.almost: 'Casi listo',
  RecState.recovered: 'Recuperado',
  RecState.untrained: 'Sin trabajar',
};

// ═════════════════════ Geometría básica ═════════════════════

class _V {
  final double x, y, z;
  const _V(this.x, this.y, this.z);
  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V operator *(double k) => _V(x * k, y * k, z * k);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get len => math.sqrt(x * x + y * y + z * z);
  _V get unit {
    final l = len;
    return l < 1e-9 ? const _V(0, 1, 0) : _V(x / l, y / l, z / l);
  }

  static _V lerp(_V a, _V b, double t) => a + (b - a) * t;
}

/// Sección elíptica: centro, radio lateral y radios delantero / trasero.
class _St {
  final _V c;
  final double rs, rf, rb;
  const _St(this.c, this.rs, this.rf, this.rb);
}

double _cr(double p0, double p1, double p2, double p3, double t) =>
    0.5 *
    ((2 * p1) +
        (-p0 + p2) * t +
        (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t +
        (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t);

/// Suaviza una lista de secciones (Catmull-Rom) insertando [k]-1 intermedias.
List<_St> _smooth(List<_St> s, int k) {
  if (k <= 1 || s.length < 3) return s;
  final out = <_St>[];
  for (var i = 0; i < s.length - 1; i++) {
    final a = s[math.max(0, i - 1)], b = s[i], c = s[i + 1], d = s[math.min(s.length - 1, i + 2)];
    for (var j = 0; j < k; j++) {
      final t = j / k;
      out.add(_St(
        _V(_cr(a.c.x, b.c.x, c.c.x, d.c.x, t), _cr(a.c.y, b.c.y, c.c.y, d.c.y, t),
            _cr(a.c.z, b.c.z, c.c.z, d.c.z, t)),
        math.max(0.003, _cr(a.rs, b.rs, c.rs, d.rs, t)),
        math.max(0.003, _cr(a.rf, b.rf, c.rf, d.rf, t)),
        math.max(0.003, _cr(a.rb, b.rb, c.rb, d.rb, t)),
      ));
    }
  }
  out.add(s.last);
  return out;
}

// ═════════════════════ Anatomía: qué músculo cubre cada zona ═════════════════════
// u: 0→1 a lo largo de la pieza; th: ángulo en grados (0 delante, ±180 detrás,
// positivo hacia el lado +x). Cada regla devuelve (músculo, máscara 0..1, sub-región).
// La máscara da forma al relieve; la sub-región dibuja divisiones internas
// (cabezas del bíceps, vastos, gemelo interno/externo…).

typedef _R = (int, double, int);
typedef _Region = _R Function(double u, double th);

const _skin = -1;
const _R _none = (_skin, 0.0, 0);
int _m(Muscle m) => m.index;

double _d(double a, double ca, double ra, double u, double cu, double ru) {
  final x = (a - ca) / ra, y = (u - cu) / ru;
  return math.sqrt(x * x + y * y);
}

double _soft(double d) => d >= 1 ? 0 : ((1 - d) / .42).clamp(0.0, 1.0);

_R _best(List<(Muscle, double, int)> c) {
  var id = _skin;
  var mk = 0.0;
  var sub = 0;
  for (final e in c) {
    if (e.$2 > mk) {
      mk = e.$2;
      id = _m(e.$1);
      sub = e.$3;
    }
  }
  return mk > 0 ? (id, mk, sub) : _none;
}

_R _rTorso(double u, double th) {
  final a = th.abs(), d = 180 - a;
  // recto abdominal: 3 pares de bloques separados por inscripciones tendinosas
  var ab = 0.0;
  var abRow = 0;
  if (a > 1.6) {
    final sd = math.pow(math.pow(a / 15.5, 4) + math.pow((u - .27) / .235, 4), .25).toDouble();
    ab = _soft(sd);
    const lines = [.115, .20, .285, .37, .455];
    for (var i = 0; i < lines.length; i++) {
      if (u > lines[i]) abRow = i + 1;
      if ((u - lines[i]).abs() < .010) ab = 0;
    }
  }
  final pec = a < 3.5 ? 0.0 : _soft(_d(a, 36, 31, u, .655, .165));
  final pecSup = _soft(_d(a, 30, 30, u, .835, .075));
  // serrato anterior: digitaciones sobre las costillas
  var ser = _soft(_d(a, 76, 13, u, .43, .155));
  if (math.sin(u * 84) < -.45) ser = 0;
  final trapSup = math.max(_soft(_d(a, 112, 70, u, .985, .13)), _soft(_d(d, 52, 40, u, .93, .10)));
  final teres = _soft(_d(d, 60, 9, u, .64, .07));
  return _best([
    (Muscle.pecho, pec, 0),
    (Muscle.pechoSup, pecSup, 0),
    (Muscle.serrato, ser, 0),
    (Muscle.abdomen, ab, abRow),
    (Muscle.oblicuos, _soft(_d(a, 50, 22, u, .27, .25)), 0),
    (Muscle.dorsales, _soft(_d(d, 52, 32, u, .33, .27)), 0),
    (Muscle.trapecioSup, trapSup, 0),
    (Muscle.trapecio, _soft(_d(d, 0, 40, u, .62, .28)), d < 90 ? 0 : 1),
    (Muscle.espaldaMedia, math.max(_soft(_d(d, 26, 14, u, .72, .10)), teres), teres > 0 ? 1 : 0),
    (Muscle.manguito, _soft(_d(d, 44, 15, u, .73, .10)), 0),
    (Muscle.lumbar, _soft(_d(d, 14, 8, u, .24, .26)), 0),
  ]);
}

_R _rPelvis(double u, double th) {
  final a = th.abs(), d = 180 - a;
  final gl = d < 3.5 ? 0.0 : _soft(_d(d, 48, 46, u, .46, .36));
  return _best([
    (Muscle.gluteos, gl, 0),
    (Muscle.gluteoMedio, _soft(_d(a, 100, 28, u, .76, .28)), 0),
    (Muscle.flexoresCadera, _soft(_d(a, 38, 24, u, .56, .16)), 0),
  ]);
}

_R _rNeck(double u, double th) {
  final a = th.abs();
  if (a >= 105 && u < .88) return (_m(Muscle.trapecioSup), .6, 0);
  if (a >= 12 && a < 105) {
    final m = _soft(_d(a, 55, 36, u, .48, .5));
    if (m > 0) return (_m(Muscle.cuello), m, 0);
  }
  return _none;
}

_R _rUpperArm(double u, double th) {
  final a = th.abs(), d = 180 - a;
  return _best([
    (Muscle.biceps, _soft(_d(a, 0, 42, u, .46, .36)), th < 0 ? 0 : 1),
    (Muscle.braquial, _soft(_d(th, 50, 24, u, .74, .17)), 0),
    (Muscle.triceps, _soft(_d(d, 0, 60, u, .46, .42)), th > 0 ? 0 : 1),
  ]);
}

_R _rDeltoid(double u, double th) {
  final a = th.abs();
  final k = math.sin(math.pi * (u * .85 + .08)).clamp(0.2, 1.0).toDouble();
  if (a < 50) return (_m(Muscle.deltoidesAnt), k, 0);
  if (th >= 50 && th < 130) return (_m(Muscle.deltoidesLat), k, 0);
  if (a >= 130) return (_m(Muscle.deltoidesPost), k, 0);
  return _none;
}

_R _rForearm(double u, double th) {
  if (u < .03 || u > .97) return _none;
  final k = math.sin(math.pi * u).clamp(.15, 1.0).toDouble();
  return th.abs() < 78 ? (_m(Muscle.antebrazos), k, 0) : (_m(Muscle.extensores), k, 0);
}

_R _rThigh(double u, double th) {
  final a = th.abs(), d = 180 - a;
  final quad = _soft(_d(a, 0, 72, u, .5, .47));
  final rectus = th.abs() < 14 ? 0 : 1; // recto femoral | vasto lateral
  return _best([
    (Muscle.cuadriceps, quad, th < -14 ? 2 : rectus),
    (Muscle.vastoMedial, _soft(_d(th, -38, 26, u, .80, .21)), 0),
    (Muscle.aductores, _soft(_d(th, -96, 32, u, .28, .34)), 0),
    (Muscle.isquios, d < 3 ? 0.0 : _soft(_d(d, 0, 64, u, .5, .47)), th > 0 ? 0 : 1),
  ]);
}

_R _rCalf(double u, double th) {
  final a = th.abs(), d = 180 - a;
  final gem = d < 4 ? 0.0 : _soft(_d(d, 0, 72, u, .27, .30));
  return _best([
    (Muscle.gemelos, gem, th > 0 ? 0 : 1),
    (Muscle.soleo, _soft(_d(d, 0, 62, u, .72, .22)), 0),
    (Muscle.tibial, _soft(_d(a, 8, 40, u, .42, .34)), 0),
  ]);
}

_R _rNone(double u, double th) => _none;

/// Altura del relieve (metros) por músculo.
const _relief = {
  Muscle.pecho: .013,
  Muscle.pechoSup: .009,
  Muscle.serrato: .005,
  Muscle.abdomen: .009,
  Muscle.oblicuos: .006,
  Muscle.dorsales: .010,
  Muscle.trapecio: .010,
  Muscle.trapecioSup: .008,
  Muscle.espaldaMedia: .006,
  Muscle.manguito: .006,
  Muscle.lumbar: .008,
  Muscle.gluteos: .018,
  Muscle.gluteoMedio: .009,
  Muscle.flexoresCadera: .004,
  Muscle.biceps: .010,
  Muscle.braquial: .005,
  Muscle.triceps: .010,
  Muscle.deltoidesAnt: .007,
  Muscle.deltoidesLat: .007,
  Muscle.deltoidesPost: .007,
  Muscle.antebrazos: .006,
  Muscle.extensores: .006,
  Muscle.cuello: .005,
  Muscle.cuadriceps: .012,
  Muscle.vastoMedial: .011,
  Muscle.aductores: .006,
  Muscle.isquios: .009,
  Muscle.gemelos: .011,
  Muscle.soleo: .006,
  Muscle.tibial: .005,
};

// ═════════════════════ Construcción de la malla ═════════════════════

class _Builder {
  final List<double> pos = [];
  final List<double> nor = [];
  final List<int> tri = [];
  final List<int> triMuscle = [];
  final List<int> vMuscle = [];
  final List<int> vEdge = [];

  void loft(List<_St> raw, _Region region,
      {bool mirror = false, int smooth = 3, int seg = 36}) {
    _loftOne(raw, region, false, smooth, seg);
    if (mirror) _loftOne(raw, region, true, smooth, seg);
  }

  void _loftOne(List<_St> raw, _Region region, bool mir, int smooth, int seg) {
    final core = _smooth(raw, smooth);
    final n = core.length;
    List<_St> cap(_St s, _V axisOut) {
      final r = math.max(s.rs, math.max(s.rf, s.rb));
      return [
        _St(s.c + axisOut * (r * .30), s.rs * .62, s.rf * .62, s.rb * .62),
        _St(s.c + axisOut * (r * .46), s.rs * .22, s.rf * .22, s.rb * .22),
      ];
    }

    _V axisAt(int i) {
      final a = core[math.max(0, i - 1)].c, b = core[math.min(n - 1, i + 1)].c;
      return (b - a).unit;
    }

    final startCap = cap(core.first, axisAt(0) * -1);
    final endCap = cap(core.last, axisAt(n - 1));
    final st = <_St>[...startCap.reversed, ...core, ...endCap];
    final nCapS = startCap.length;
    final m = st.length;

    final base = pos.length ~/ 3;
    final pts = List<_V>.filled(m * seg, const _V(0, 0, 0));
    final ana = List<_V>.filled(m * seg, const _V(0, 0, 0));
    final vid = List<int>.filled(m * seg, _skin);
    final vsub = List<int>.filled(m * seg, 0);
    for (var k = 0; k < m; k++) {
      final s = st[k];
      final isCore = k >= nCapS && k < nCapS + n;
      final u = isCore ? (k - nCapS) / (n - 1) : (k < nCapS ? 0.0 : 1.0);
      final a = axisAt(math.min(n - 1, math.max(0, k - nCapS)));
      var f = (const _V(0, 0, 1) - a * a.z).unit;
      if ((const _V(0, 0, 1) - a * a.z).len < 0.2) f = (const _V(0, 1, 0) - a * a.y).unit;
      final sd = (const _V(1, 0, 0) - a * a.x - f * f.x).unit;
      for (var j = 0; j < seg; j++) {
        final th = -math.pi + j * 2 * math.pi / seg;
        final sn = math.sin(th), cs = math.cos(th);
        var delta = 0.0;
        if (isCore) {
          final r = region(u, th * 180 / math.pi);
          if (r.$1 >= 0) {
            delta = (_relief[Muscle.values[r.$1]] ?? 0) * r.$2;
            vid[k * seg + j] = r.$1;
            vsub[k * seg + j] = r.$3;
          }
        }
        final depth = (cs >= 0 ? s.rf : s.rb) + delta;
        pts[k * seg + j] = s.c + sd * ((s.rs + delta) * sn) + f * (depth * cs);
        ana[k * seg + j] = (sd * (sn / s.rs) + f * (cs / depth)).unit;
      }
    }
    for (var k = 0; k < m; k++) {
      for (var j = 0; j < seg; j++) {
        final up = pts[math.min(m - 1, k + 1) * seg + j] - pts[math.max(0, k - 1) * seg + j];
        final rt = pts[k * seg + (j + 1) % seg] - pts[k * seg + (j + seg - 1) % seg];
        var nrm = rt.cross(up).unit;
        final an = ana[k * seg + j];
        if (nrm.dot(an) < 0) nrm = nrm * -1;
        if (k < nCapS || k >= nCapS + n) nrm = (nrm + an * 1.2).unit;
        var p = pts[k * seg + j];
        if (mir) {
          p = _V(-p.x, p.y, p.z);
          nrm = _V(-nrm.x, nrm.y, nrm.z);
        }
        pos..add(p.x)..add(p.y)..add(p.z);
        nor..add(nrm.x)..add(nrm.y)..add(nrm.z);
        // marca de borde: algún vecino pertenece a otra región
        final key = vid[k * seg + j] * 16 + vsub[k * seg + j];
        var edge = 0;
        for (final nb in [
          if (k > 0) (k - 1) * seg + j,
          if (k < m - 1) (k + 1) * seg + j,
          k * seg + (j + 1) % seg,
          k * seg + (j + seg - 1) % seg,
        ]) {
          if (vid[nb] * 16 + vsub[nb] != key) edge = 1;
        }
        vMuscle.add(vid[k * seg + j]);
        vEdge.add(edge);
      }
    }

    for (var k = 0; k < m - 1; k++) {
      for (var j = 0; j < seg; j++) {
        final j1 = (j + 1) % seg;
        final a = base + k * seg + j, b = base + (k + 1) * seg + j;
        final c = base + (k + 1) * seg + j1, d = base + k * seg + j1;
        var r = _skin;
        if (k >= nCapS && k < nCapS + n - 1) {
          final u = (k - nCapS + .5) / (n - 1);
          final th = (-math.pi + (j + .5) * 2 * math.pi / seg) * 180 / math.pi;
          r = region(u, th).$1;
        }
        tri..add(a)..add(b)..add(c);
        triMuscle.add(r);
        tri..add(a)..add(c)..add(d);
        triMuscle.add(r);
      }
    }
  }
}

_St _st(double y, double rs, double rf, double rb, {double x = 0, double z = 0}) =>
    _St(_V(x, y, z), rs, rf, rb);

List<_St> _bone(_V a, _V b, List<List<double>> rows) => [
      for (final r in rows) _St(_V.lerp(a, b, r[0]), r[1], r[2], r[3]),
    ];

class BodyModel {
  final Float32List pos, nor;
  final Int32List tri;
  final Int8List triMuscle, vMuscle;
  final Uint8List vEdge;
  final Map<int, _V> _centroids;
  BodyModel._(this.pos, this.nor, this.tri, this.triMuscle, this.vMuscle, this.vEdge, this._centroids);

  static final BodyModel instance = _build();

  int get triangleCount => tri.length ~/ 3;

  static BodyModel _build() {
    final b = _Builder();

    // Pelvis y tronco
    b.loft([
      _st(.76, .090, .070, .078),
      _st(.80, .128, .088, .108),
      _st(.85, .160, .098, .130),
      _st(.90, .172, .102, .142),
      _st(.95, .166, .098, .118),
      _st(1.00, .150, .092, .090),
    ], _rPelvis, smooth: 3, seg: 56);
    b.loft([
      _st(1.00, .150, .092, .090),
      _st(1.05, .150, .092, .086),
      _st(1.10, .152, .096, .090),
      _st(1.16, .160, .102, .096),
      _st(1.22, .171, .112, .100),
      _st(1.28, .184, .126, .104),
      _st(1.34, .195, .136, .108),
      _st(1.40, .200, .130, .108),
      _st(1.45, .192, .110, .102),
      _st(1.50, .160, .088, .090),
      _st(1.54, .105, .072, .078),
    ], _rTorso, smooth: 3, seg: 80);
    // Cuello y cabeza
    b.loft([
      _st(1.49, .062, .060, .064, z: .004),
      _st(1.55, .052, .050, .057, z: .006),
      _st(1.62, .050, .050, .055, z: .010),
    ], _rNeck, seg: 32);
    b.loft([
      _st(1.560, .040, .048, .045, z: .012),
      _st(1.590, .062, .070, .066, z: .012),
      _st(1.625, .076, .082, .082, z: .012),
      _st(1.665, .082, .090, .092, z: .012),
      _st(1.715, .085, .094, .097, z: .012),
      _st(1.765, .075, .084, .086, z: .012),
      _st(1.800, .035, .045, .045, z: .012),
    ], _rNone, seg: 32);

    // Brazo (lado +x y su reflejo)
    const sh = _V(.198, 1.425, 0), el = _V(.262, 1.145, 0), wr = _V(.298, .905, .025), hd = _V(.314, .795, .045);
    b.loft(_bone(sh, el, [
      [0, .060, .060, .060],
      [.18, .057, .061, .056],
      [.35, .054, .060, .052],
      [.55, .050, .056, .050],
      [.78, .044, .047, .046],
      [1, .038, .038, .040],
    ]), _rUpperArm, mirror: true, seg: 40);
    final dir = (el - sh).unit;
    final d0 = sh + const _V(.004, .046, 0), d1 = sh + dir * .13;
    b.loft(_bone(d0, d1, [
      [0, .050, .048, .048],
      [.2, .074, .070, .068],
      [.5, .078, .072, .070],
      [.8, .066, .060, .060],
      [1, .050, .048, .048],
    ]), _rDeltoid, mirror: true, seg: 36);
    b.loft(_bone(el, wr, [
      [0, .040, .042, .042],
      [.15, .046, .046, .048],
      [.4, .043, .041, .043],
      [.75, .032, .030, .031],
      [1, .026, .024, .025],
    ]), _rForearm, mirror: true, seg: 36);
    b.loft(_bone(wr, hd, [
      [0, .028, .018, .028],
      [.3, .034, .015, .034],
      [.7, .032, .013, .032],
      [1, .016, .009, .016],
    ]), _rNone, mirror: true, seg: 24);

    // Pierna
    const hip = _V(.095, .905, 0), kn = _V(.100, .505, .012), an = _V(.103, .092, 0);
    b.loft(_bone(hip, kn, [
      [0, .102, .098, .102],
      [.12, .104, .102, .103],
      [.3, .096, .100, .094],
      [.55, .082, .088, .080],
      [.8, .064, .066, .062],
      [.97, .054, .060, .054],
    ]), _rThigh, mirror: true, seg: 48);
    b.loft(_bone(kn, an, [
      [0, .056, .056, .056],
      [.12, .060, .056, .062],
      [.26, .060, .052, .068],
      [.5, .048, .046, .054],
      [.75, .036, .036, .040],
      [.92, .028, .030, .032],
      [1, .030, .030, .030],
    ]), _rCalf, mirror: true, seg: 40);
    b.loft(_bone(const _V(.103, .052, -.045), const _V(.108, .032, .165), [
      [0, .036, .040, .034],
      [.3, .042, .036, .030],
      [.8, .042, .026, .022],
      [1, .030, .020, .018],
    ]), _rNone, mirror: true, seg: 24);

    // centroides por músculo
    final sum = <int, List<double>>{};
    for (var t = 0; t < b.triMuscle.length; t++) {
      final mi = b.triMuscle[t];
      if (mi < 0) continue;
      final s = sum.putIfAbsent(mi, () => [0, 0, 0, 0]);
      for (var v = 0; v < 3; v++) {
        final idx = b.tri[t * 3 + v] * 3;
        s[0] += b.pos[idx];
        s[1] += b.pos[idx + 1];
        s[2] += b.pos[idx + 2];
        s[3] += 1;
      }
    }
    final cen = {
      for (final e in sum.entries) e.key: _V(e.value[0] / e.value[3], e.value[1] / e.value[3], e.value[2] / e.value[3])
    };
    return BodyModel._(
      Float32List.fromList(b.pos),
      Float32List.fromList(b.nor),
      Int32List.fromList(b.tri),
      Int8List.fromList(b.triMuscle),
      Int8List.fromList(b.vMuscle),
      Uint8List.fromList(b.vEdge),
      cen,
    );
  }

  /// Posición en pantalla del centro de un músculo (para pruebas).
  Offset? anchor(Muscle m, Size size, double yaw, double pitch, double zoom) {
    final c = _centroids[m.index];
    if (c == null) return null;
    final scale = size.height * .93 / 1.9 * zoom;
    final x = c.x, y = c.y - .93, z = c.z;
    final x1 = x * math.cos(yaw) + z * math.sin(yaw), z1 = -x * math.sin(yaw) + z * math.cos(yaw);
    final y2 = y * math.cos(pitch) - z1 * math.sin(pitch);
    return Offset(size.width / 2 + x1 * scale, size.height * .50 - y2 * scale);
  }
}

class BodyPalette {
  final Color skin, untrained;
  const BodyPalette(this.skin, this.untrained);
}

class BodyFrame {
  final Float32List positions;
  final Int32List colors;
  final Int32List order; // triángulos visibles, de atrás hacia delante
  final BodyModel model;
  final Float32List sx, sy;
  final Offset floorCenter;
  final double scale;
  BodyFrame(this.positions, this.colors, this.order, this.model, this.sx, this.sy,
      this.floorCenter, this.scale);

  /// Músculo bajo un punto (el triángulo más cercano).
  Muscle? hit(Offset p) {
    final m = model;
    for (var i = order.length - 1; i >= 0; i--) {
      final t = order[i];
      final a = m.tri[t * 3], b = m.tri[t * 3 + 1], c = m.tri[t * 3 + 2];
      final x1 = sx[a], y1 = sy[a], x2 = sx[b], y2 = sy[b], x3 = sx[c], y3 = sy[c];
      final d = (y2 - y3) * (x1 - x3) + (x3 - x2) * (y1 - y3);
      if (d.abs() < 1e-6) continue;
      final l1 = ((y2 - y3) * (p.dx - x3) + (x3 - x2) * (p.dy - y3)) / d;
      final l2 = ((y3 - y1) * (p.dx - x3) + (x1 - x3) * (p.dy - y3)) / d;
      if (l1 >= 0 && l2 >= 0 && l1 + l2 <= 1) {
        final mi = m.triMuscle[t];
        return mi < 0 ? null : Muscle.values[mi];
      }
    }
    return null;
  }
}

/// Proyecta el modelo reutilizando memoria (un renderizador por pantalla).
class BodyRenderer {
  final BodyModel m;
  late final int _nv = m.pos.length ~/ 3;
  late final int _nt = m.tri.length ~/ 3;
  late final Float32List _sx = Float32List(_nv), _sy = Float32List(_nv), _sz = Float32List(_nv);
  late final Float32List _nzv = Float32List(_nv);
  late final Int32List _vcol = Int32List(_nv);
  late final Int32List _vis = Int32List(_nt), _bucket = Int32List(_nt), _order = Int32List(_nt);
  late final Float32List _key = Float32List(_nt);
  late final Float32List _outPos = Float32List(_nt * 6);
  late final Int32List _outCol = Int32List(_nt * 3);
  static const _nb = 2048;
  final _counts = Int32List(_nb + 1);

  BodyRenderer(this.m);

  BodyFrame render(Size size, double yaw, double pitch, double zoom, BodyPalette pal,
      Map<Muscle, MuscleStatus> status, Muscle? selected,
      {Offset pan = Offset.zero}) {
    final pos = m.pos, nor = m.nor, tri = m.tri;
    final cy = math.cos(yaw), sy = math.sin(yaw), cp = math.cos(pitch), sp = math.sin(pitch);
    final scale = size.height * .93 / 1.9 * zoom;
    final ox = size.width / 2 + pan.dx, oy = size.height * .50 + pan.dy;
    const lx = -.35, ly = .55, lz = .75;
    final ll = math.sqrt(lx * lx + ly * ly + lz * lz);

    // color base por músculo (la última posición es la piel)
    final nm = Muscle.values.length;
    final baseR = List<double>.filled(nm + 1, 0), baseG = List<double>.filled(nm + 1, 0), baseB = List<double>.filled(nm + 1, 0);
    for (var i = 0; i <= nm; i++) {
      Color c = pal.skin;
      if (i < nm) {
        final mu = Muscle.values[i];
        c = stateColors[status[mu]?.state ?? RecState.untrained] ?? pal.untrained;
        if (mu == selected) c = Color.lerp(c, Colors.white, .40)!;
      }
      baseR[i] = c.r * 255;
      baseG[i] = c.g * 255;
      baseB[i] = c.b * 255;
    }

    for (var i = 0; i < _nv; i++) {
      final x = pos[i * 3], y = pos[i * 3 + 1] - .93, z = pos[i * 3 + 2];
      final x1 = x * cy + z * sy, z1 = -x * sy + z * cy;
      final y2 = y * cp - z1 * sp, z2 = y * sp + z1 * cp;
      _sx[i] = ox + x1 * scale;
      _sy[i] = oy - y2 * scale;
      _sz[i] = z2;
      final nx = nor[i * 3], ny = nor[i * 3 + 1], nz = nor[i * 3 + 2];
      final nx1 = nx * cy + nz * sy, nz1 = -nx * sy + nz * cy;
      final ny2 = ny * cp - nz1 * sp, nz2 = ny * sp + nz1 * cp;
      _nzv[i] = nz2;
      final d = (nx1 * lx + ny2 * ly + nz2 * lz) / ll;
      final rim = math.pow(1 - nz2.abs().clamp(0.0, 1.0), 3).toDouble() * .10;
      final sh = .44 + .60 * math.max(0.0, d) + rim;
      final mi = m.vMuscle[i];
      final idx = mi < 0 ? nm : mi;
      final k = sh * (m.vEdge[i] == 1 ? (mi < 0 ? .93 : .78) : 1.0);
      final r = (baseR[idx] * k).clamp(0, 255).toInt();
      final g = (baseG[idx] * k).clamp(0, 255).toInt();
      final b = (baseB[idx] * k).clamp(0, 255).toInt();
      _vcol[i] = (0xFF << 24) | (r << 16) | (g << 8) | b;
    }

    var nvis = 0;
    var zmin = 1e9, zmax = -1e9;
    for (var t = 0; t < _nt; t++) {
      final a = tri[t * 3], b = tri[t * 3 + 1], c = tri[t * 3 + 2];
      if (_nzv[a] + _nzv[b] + _nzv[c] < -.06) continue;
      _vis[nvis] = t;
      final z = _key[nvis] = (_sz[a] + _sz[b] + _sz[c]) / 3; // usa el valor ya redondeado
      nvis++;
      if (z < zmin) zmin = z;
      if (z > zmax) zmax = z;
    }
    for (var i = 0; i <= _nb; i++) {
      _counts[i] = 0;
    }
    final span = (zmax - zmin) < 1e-6 ? 1.0 : (zmax - zmin);
    for (var i = 0; i < nvis; i++) {
      final bi = ((_key[i] - zmin) / span * (_nb - 1)).floor().clamp(0, _nb - 1);
      _bucket[i] = bi;
      _counts[bi + 1]++;
    }
    for (var i = 0; i < _nb; i++) {
      _counts[i + 1] += _counts[i];
    }
    for (var i = 0; i < nvis; i++) {
      _order[_counts[_bucket[i]]++] = _vis[i];
    }
    for (var i = 0; i < nvis; i++) {
      final t = _order[i];
      for (var v = 0; v < 3; v++) {
        final vi = tri[t * 3 + v];
        _outPos[i * 6 + v * 2] = _sx[vi];
        _outPos[i * 6 + v * 2 + 1] = _sy[vi];
        _outCol[i * 3 + v] = _vcol[vi];
      }
    }
    return BodyFrame(
      Float32List.sublistView(_outPos, 0, nvis * 6),
      Int32List.sublistView(_outCol, 0, nvis * 3),
      Int32List.sublistView(_order, 0, nvis),
      m,
      _sx,
      _sy,
      Offset(ox, oy + .93 * scale),
      scale,
    );
  }
}

// ═════════════════════ Widget interactivo ═════════════════════

/// Cuerpo 3D. Arrastra con un dedo para girar en cualquier dirección, pellizca para
/// acercar y arrastra con dos dedos para mover. Gana siempre frente al scroll de la
/// página y al cambio de pestaña.
class Body3DView extends StatefulWidget {
  final Map<Muscle, MuscleStatus> status;
  final Muscle? selected;
  final ValueChanged<Muscle> onTap;
  final double? height; // null = ocupa todo el alto disponible
  final VoidCallback? onFullscreen;
  const Body3DView({
    super.key,
    required this.status,
    required this.onTap,
    this.selected,
    this.height,
    this.onFullscreen,
  });

  @override
  State<Body3DView> createState() => Body3DViewState();
}

class Body3DViewState extends State<Body3DView> with SingleTickerProviderStateMixin {
  double yaw = .45, pitch = .06, zoom = 1.0;
  Offset pan = Offset.zero;
  double _vYaw = 0, _zoom0 = 1, _d0 = 1;
  double? _toYaw, _toPitch, _toZoom;
  Offset? _toPan;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  BodyFrame? _frame;
  final _renderer = BodyRenderer(BodyModel.instance);

  bool _touched = false; // oculta el aviso tras el primer toque
  final _ptr = <int, Offset>{};
  Offset _downPos = Offset.zero;
  Duration _downAt = Duration.zero;
  double _travel = 0;
  Duration _lastMove = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    var changed = false;
    if (_toYaw != null) {
      final k = 1 - math.pow(.001, dt).toDouble();
      var d = (_toYaw! - yaw) % (2 * math.pi);
      if (d > math.pi) d -= 2 * math.pi;
      if (d < -math.pi) d += 2 * math.pi;
      yaw += d * k;
      pitch += (_toPitch! - pitch) * k;
      zoom += (_toZoom! - zoom) * k;
      pan = Offset.lerp(pan, _toPan!, k)!;
      if (d.abs() < .003 &&
          (_toPitch! - pitch).abs() < .003 &&
          (_toZoom! - zoom).abs() < .003 &&
          (pan - _toPan!).distance < .5) {
        yaw = _toYaw!;
        pitch = _toPitch!;
        zoom = _toZoom!;
        pan = _toPan!;
        _toYaw = null;
      }
      changed = true;
    } else if (_vYaw.abs() > .02 && _ptr.isEmpty) {
      yaw += _vYaw * dt;
      _vYaw *= math.pow(.10, dt).toDouble();
      changed = true;
    }
    if (changed && mounted) setState(() {});
  }

  void animateTo(double y, {double p = .06, double z = 1.0}) {
    _vYaw = 0;
    _toYaw = y;
    _toPitch = p;
    _toZoom = z;
    _toPan = Offset.zero;
  }

  void _down(PointerDownEvent e) {
    if (!_touched) setState(() => _touched = true);
    _vYaw = 0;
    _toYaw = null;
    _ptr[e.pointer] = e.localPosition;
    if (_ptr.length == 1) {
      _downPos = e.localPosition;
      _downAt = e.timeStamp;
      _travel = 0;
      _lastMove = e.timeStamp;
    } else {
      _travel = 999; // varios dedos: no es un toque
      final p = _ptr.values.toList();
      _d0 = math.max(20.0, (p[0] - p[1]).distance);
      _zoom0 = zoom;
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_ptr.containsKey(e.pointer)) return;
    _ptr[e.pointer] = e.localPosition;
    if (_ptr.length == 1) {
      _travel += e.delta.distance;
      setState(() {
        yaw += e.delta.dx * .012;
        pitch = (pitch + e.delta.dy * .008).clamp(-1.35, 1.35);
      });
      final dt = (e.timeStamp - _lastMove).inMicroseconds / 1e6;
      if (dt > 0) {
        final v = e.delta.dx * .012 / dt;
        _vYaw = _vYaw * .6 + v * .4;
      }
      _lastMove = e.timeStamp;
    } else if (_ptr.length >= 2) {
      final p = _ptr.values.toList();
      final dist = math.max(20.0, (p[0] - p[1]).distance);
      setState(() {
        zoom = (_zoom0 * dist / _d0).clamp(.7, 3.2);
        pan += e.delta * .5;
      });
    }
  }

  void _up(PointerEvent e, {bool cancelled = false}) {
    final wasSingle = _ptr.length == 1;
    _ptr.remove(e.pointer);
    if (_ptr.isNotEmpty) {
      final p = _ptr.values.toList();
      if (p.length >= 2) {
        _d0 = math.max(20.0, (p[0] - p[1]).distance);
        _zoom0 = zoom;
      }
      return;
    }
    if (!wasSingle) {
      _vYaw = 0;
      return;
    }
    final quick = (e.timeStamp - _downAt).inMilliseconds < 400;
    if (!cancelled && _travel < 14 && quick) {
      _vYaw = 0;
      final f = _frame;
      if (f != null) {
        final mu = f.hit(_downPos);
        if (mu != null) widget.onTap(mu);
      }
    } else if ((e.timeStamp - _lastMove).inMilliseconds > 90) {
      _vYaw = 0; // se detuvo antes de soltar
    } else {
      _vYaw = _vYaw.clamp(-9.0, 9.0);
    }
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      setState(() => zoom = (zoom * (e.scrollDelta.dy > 0 ? .92 : 1.08)).clamp(.7, 3.2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pal = BodyPalette(
      Color.lerp(cs.surfaceContainerHighest, cs.onSurface, .03)!,
      Color.lerp(cs.surfaceContainerHighest, cs.outline, .55)!,
    );
    Widget canvas(Size size) {
      final frame = _renderer.render(size, yaw, pitch, zoom, pal, widget.status, widget.selected, pan: pan);
      _frame = frame;
      final gestures = RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        // Gana siempre en la arena de gestos: el scroll y el PageView no se quedan el arrastre.
        gestures: {
          EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new, (_) {}),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: (e) => _up(e, cancelled: true),
          onPointerSignal: _signal,
          child: CustomPaint(size: size, painter: _BodyPainter(frame, cs.onSurface)),
        ),
      );
      return Stack(children: [
        gestures,
        if (!_touched)
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.inverseSurface.withValues(alpha: .82),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.threed_rotation, size: 18, color: cs.onInverseSurface),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('Arrastra para girar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: cs.onInverseSurface, fontSize: 12)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    }

    final controls = Wrap(spacing: 8, runSpacing: 0, alignment: WrapAlignment.center, children: [
      _View('Frente', Icons.person_outline, () => animateTo(0)),
      _View('Lado', Icons.swap_horiz, () => animateTo(math.pi / 2)),
      _View('Espalda', Icons.person, () => animateTo(math.pi)),
      _View('Centrar', Icons.center_focus_strong_outlined, () => animateTo(.45)),
      if (widget.onFullscreen != null)
        _View('Ampliar', Icons.open_in_full, widget.onFullscreen!),
    ]);

    if (widget.height != null) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(builder: (c, k) => canvas(Size(k.maxWidth, widget.height!))),
        ),
        const SizedBox(height: 8),
        controls,
      ]);
    }
    return Column(children: [
      Expanded(child: LayoutBuilder(builder: (c, k) => canvas(Size(k.maxWidth, k.maxHeight)))),
      const SizedBox(height: 8),
      controls,
    ]);
  }
}

class _View extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _View(this.label, this.icon, this.onTap);
  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      );
}

class _BodyPainter extends CustomPainter {
  final BodyFrame frame;
  final Color shadow;
  _BodyPainter(this.frame, this.shadow);

  @override
  void paint(Canvas canvas, Size size) {
    // sombra en el suelo: da sensación de profundidad
    final r = frame.scale * .30;
    canvas.drawOval(
      Rect.fromCenter(center: frame.floorCenter, width: r * 2, height: r * .55),
      Paint()..color = shadow.withValues(alpha: .10),
    );
    final v = ui.Vertices.raw(ui.VertexMode.triangles, frame.positions, colors: frame.colors);
    canvas.drawVertices(v, BlendMode.src, Paint()..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) => true;
}
