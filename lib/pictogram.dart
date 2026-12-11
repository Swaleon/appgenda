import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'workout.dart';

// ═════════════════════ Modelo de poses (figura de palitos) ═════════════════════
// Ángulos en grados medidos desde la vertical hacia abajo; positivo = hacia delante
// (la figura mira a la derecha). Para el tronco: desde la vertical hacia arriba.

class Pose {
  final double torso, thigh, shin, upper, fore;
  final double? thigh2, shin2, upper2, fore2;
  final double head, lift, shr, boxNear, boxFar, toe;
  const Pose(this.torso, this.thigh, this.shin, this.upper, this.fore,
      {this.thigh2,
      this.shin2,
      this.upper2,
      this.fore2,
      this.head = 0,
      this.lift = 0,
      this.shr = 0,
      this.boxNear = 0,
      this.boxFar = 0,
      this.toe = 0});

  static double _l(double a, double b, double t) => a + (b - a) * t;
  static double? _ln(double? a, double? b, double t, double fa, double fb) =>
      (a == null && b == null) ? null : _l(a ?? fa, b ?? fb, t);

  Pose lerp(Pose o, double t) => Pose(
        _l(torso, o.torso, t),
        _l(thigh, o.thigh, t),
        _l(shin, o.shin, t),
        _l(upper, o.upper, t),
        _l(fore, o.fore, t),
        thigh2: _ln(thigh2, o.thigh2, t, thigh, o.thigh),
        shin2: _ln(shin2, o.shin2, t, shin, o.shin),
        upper2: _ln(upper2, o.upper2, t, upper, o.upper),
        fore2: _ln(fore2, o.fore2, t, fore, o.fore),
        head: _l(head, o.head, t),
        lift: _l(lift, o.lift, t),
        shr: _l(shr, o.shr, t),
        boxNear: _l(boxNear, o.boxNear, t),
        boxFar: _l(boxFar, o.boxFar, t),
        toe: _l(toe, o.toe, t),
      );
}

/// Pose de frente (para ejercicios en el plano frontal).
class FPose {
  final double arm, fore, leg, leg2, tilt, drop, lift;
  const FPose(
      {this.arm = 8,
      double? fore,
      this.leg = 4,
      double? leg2,
      this.tilt = 0,
      this.drop = 0,
      this.lift = 0})
      : fore = fore ?? arm,
        leg2 = leg2 ?? leg;
  FPose lerp(FPose o, double t) {
    double l(double a, double b) => a + (b - a) * t;
    return FPose(
        arm: l(arm, o.arm),
        fore: l(fore, o.fore),
        leg: l(leg, o.leg),
        leg2: l(leg2, o.leg2),
        tilt: l(tilt, o.tilt),
        drop: l(drop, o.drop),
        lift: l(lift, o.lift));
  }
}

enum Ground { stand, rest, shoulder, hang, floor2, none }

class Prop {
  final String kind; // bench, incline, seat, box, bars, wall, pad
  final double v; // altura / ángulo según el tipo
  const Prop(this.kind, [this.v = 0]);
}

class Pat {
  final Pose a, b;
  final Ground ground;
  final String attach; // wrist, neck, hip, none
  final bool hold; // ejercicio isométrico (sin movimiento)
  final bool floorHip; // tumbado en el suelo
  final double restH; // altura de la cadera sobre el suelo (modo rest)
  final List<Prop> props;
  final double? anchorX, anchorY; // polea fija
  final FPose? fa, fb; // si no es null, se dibuja de frente
  final double boxX, boxH;
  const Pat(this.a, this.b,
      {this.ground = Ground.stand,
      this.attach = 'wrist',
      this.hold = false,
      this.floorHip = false,
      this.restH = .06,
      this.props = const [],
      this.anchorX,
      this.anchorY,
      this.fa,
      this.fb,
      this.boxX = .5,
      this.boxH = 0});
}

Pose _p(double torso, double thigh, double shin, double upper, double fore,
        {double? thigh2,
        double? shin2,
        double? upper2,
        double? fore2,
        double head = 0,
        double lift = 0,
        double shr = 0,
        double boxNear = 0,
        double boxFar = 0,
        double toe = 0}) =>
    Pose(torso, thigh, shin, upper, fore,
        toe: toe,
        thigh2: thigh2,
        shin2: shin2,
        upper2: upper2,
        fore2: fore2,
        head: head,
        lift: lift,
        shr: shr,
        boxNear: boxNear,
        boxFar: boxFar);

const _stand = Pose(0, 0, 0, 0, 0);

Pat _hold(Pose p, {Ground ground = Ground.stand, String attach = 'wrist', List<Prop> props = const [], double restH = .06, bool floorHip = false}) =>
    Pat(p, p, ground: ground, attach: attach, hold: true, props: props, restH: restH, floorHip: floorHip);

// ═════════════════════ Patrones ═════════════════════

final Map<String, Pat> patterns = {
  // ── piernas ──
  'squat': Pat(_p(0, 0, 0, -25, 165), _p(40, 100, -15, -25, 165), attach: 'neck'),
  'squatFront': Pat(_p(0, 0, 0, 60, 175), _p(18, 100, -12, 60, 175)),
  'goblet': Pat(_p(0, 0, 0, 15, 110), _p(20, 105, -12, 15, 110)),
  'squatBody': Pat(_p(0, 0, 0, 0, 0), _p(30, 100, -15, 90, 90), attach: 'none'),
  'jumpSquat': Pat(_p(35, 100, -15, 60, 90), _p(0, 4, -8, 170, 170, lift: .14), attach: 'none'),
  'wallSit': _hold(_p(0, 90, 0, 0, 0), attach: 'none', props: const [Prop('wall')]),
  'lunge': Pat(_stand, _p(4, 90, 0, 0, 0, thigh2: -20, shin2: -80)),
  'splitSquat': Pat(_p(4, 70, 0, 0, 0, thigh2: -40, shin2: -110),
      _p(4, 100, 0, 0, 0, thigh2: -30, shin2: -115), props: const [Prop('rearBench')]),
  'lateralLunge': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 10, leg: 4), fb: const FPose(arm: 10, leg: 28, leg2: 28, drop: .1)),
  'stepUp': Pat(_p(0, 85, 5, 0, 0, thigh2: 0, shin2: 0, boxNear: .22),
      _p(0, 0, 0, 0, 0, thigh2: 70, shin2: -10, boxNear: .22),
      props: const [Prop('boxNear', .22)]),
  'legPress': Pat(_p(-50, 130, 130, 60, 100), _p(-50, 165, 85, 60, 100),
      ground: Ground.rest, attach: 'none', restH: .24, props: const [Prop('seatBack')]),
  'legExt': Pat(_p(-8, 90, 5, 20, 80), _p(-8, 90, 88, 20, 80),
      ground: Ground.rest, attach: 'none', restH: .45, props: const [Prop('seatBack')]),
  'legCurl': Pat(_p(-8, 90, 88, 20, 80), _p(-8, 90, 5, 20, 80),
      ground: Ground.rest, attach: 'none', restH: .45, props: const [Prop('seatBack')]),
  'hipThrust': Pat(_p(-62, 55, -8, 0, 0), _p(-100, 98, 0, 0, 0),
      ground: Ground.shoulder, attach: 'hip', restH: .45, props: const [Prop('benchShoulder')]),
  'bridge': Pat(_p(-62, 55, -8, 0, 0), _p(-100, 98, 0, 0, 0),
      ground: Ground.shoulder, attach: 'none', restH: .06, floorHip: true),
  'calfRaise': Pat(_stand, _p(0, 0, 0, 0, 0, lift: .05), attach: 'none'),
  'donkey': Pat(_p(84, 0, -90, 0, 0, thigh2: -2, shin2: -88),
      _p(84, 0, -90, 0, 0, thigh2: -70, shin2: -20), ground: Ground.floor2, attach: 'none'),
  'abductor': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 12, leg: 6), fb: const FPose(arm: 12, leg: 30)),
  'adductor': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 12, leg: 30), fb: const FPose(arm: 12, leg: 6)),
  'sideLegRaise': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 12, leg: 3, leg2: 3), fb: const FPose(arm: 12, leg: 3, leg2: 38)),

  // ── tirón de cadena posterior ──
  'deadlift': Pat(_p(58, 85, -5, 0, 0), _stand),
  'rdl': Pat(_stand, _p(75, 14, -10, 0, 0)),
  'goodMorning': Pat(_p(0, 0, 0, -25, 165), _p(72, 12, -8, -25, 165), attach: 'neck'),
  'swing': Pat(_p(58, 60, -5, 20, 20), _p(0, 0, 0, 90, 90)),
  'clean': Pat(_p(58, 85, -5, 0, 0), _p(0, 0, 0, 60, 175)),
  'thruster': Pat(_p(30, 100, -15, 60, 175), _p(0, 0, 0, 175, 175)),
  'backExt': Pat(_p(135, -45, -45, 100, 200), _p(45, -45, -45, 100, 200),
      ground: Ground.rest, attach: 'none', restH: .75, props: const [Prop('pad45')]),
  'superman': Pat(_p(88, -92, -92, 95, 95), _p(68, -72, -72, 80, 80),
      ground: Ground.rest, attach: 'none', floorHip: true),

  // ── empuje ──
  'bench': Pat(_p(-90, 55, -10, 180, 180), _p(-90, 55, -10, 70, 175),
      ground: Ground.rest, restH: .5, props: const [Prop('bench')]),
  'incline': Pat(_p(-50, 70, 0, 175, 175), _p(-50, 70, 0, 80, 170),
      ground: Ground.rest, restH: .45, props: const [Prop('inclineBench')]),
  'fly': Pat(_p(-90, 55, -10, 178, 175), _p(-90, 55, -10, 85, 85),
      ground: Ground.rest, restH: .5, props: const [Prop('bench')]),
  'pullover': Pat(_p(-90, 55, -10, -100, -100), _p(-90, 55, -10, 180, 180),
      ground: Ground.rest, restH: .5, props: const [Prop('bench')]),
  'pushup': Pat(_p(80, -80, -80, 0, 0), _p(82, -82, -82, -50, 40),
      ground: Ground.floor2, attach: 'none'),
  'dips': Pat(_p(0, 20, -40, 0, 0), _p(14, 30, -45, -60, 20),
      ground: Ground.hang, attach: 'none', props: const [Prop('bars')]),
  'ohp': Pat(_p(0, 0, 0, 60, 175), _p(-3, 0, 0, 175, 178)),
  'frontRaise': Pat(_stand, _p(0, 0, 0, 90, 90)),
  'lateral': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 8), fb: const FPose(arm: 88, fore: 82)),
  'rearDelt': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 10, tilt: 0), fb: const FPose(arm: 85, fore: 75)),
  'upright': Pat(_p(0, 0, 0, 8, 8), _p(0, 0, 0, 95, -170)),
  'shrug': Pat(_stand, _p(0, 0, 0, 0, 0, shr: .035)),
  'facePull': Pat(_p(0, 0, 0, 90, 90), _p(0, 0, 0, 85, 200), anchorX: .85, anchorY: .0),
  'extRot': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 6, fore: -75), fb: const FPose(arm: 6, fore: 75)),
  'curl': Pat(_stand, _p(0, 0, 0, 0, 140)),
  'wristCurl': Pat(_p(15, 90, 0, 70, 65, ), _p(15, 90, 0, 70, 125), ground: Ground.rest, restH: .45, props: const [Prop('seat')]),
  'triOverhead': Pat(_p(0, 0, 0, 175, -20), _p(0, 0, 0, 175, 178)),
  'pushdown': Pat(_p(10, 0, 0, 0, 90), _p(10, 0, 0, 0, 0), anchorX: .45, anchorY: .0),
  'kickback': Pat(_p(65, 20, -10, -65, 0), _p(65, 20, -10, -65, -65)),
  'skull': Pat(_p(-90, 55, -10, 180, -110), _p(-90, 55, -10, 180, 180),
      ground: Ground.rest, restH: .5, props: const [Prop('bench')]),

  // ── tirón de espalda ──
  'row': Pat(_p(55, 25, -10, 0, 0), _p(55, 25, -10, -70, 10)),
  'rowSeated': Pat(_p(8, 80, 100, 90, 90), _p(-4, 80, 100, -40, 50),
      ground: Ground.rest, restH: .35, props: const [Prop('seat')], anchorX: 1.0, anchorY: .3),
  'pulldown': Pat(_p(-5, 85, 0, 175, 175), _p(-5, 85, 0, -10, 150),
      ground: Ground.rest, restH: .5, props: const [Prop('seat')], anchorX: .1, anchorY: 1.6),
  'pullup': Pat(_p(0, 0, -20, 180, 180), _p(0, 0, -20, 20, 175),
      ground: Ground.hang, attach: 'none', props: const [Prop('pullBar')]),
  'invRow': Pat(_p(-88, 92, 92, 180, 180), _p(-88, 92, 92, 135, 205),
      ground: Ground.hang, attach: 'none', props: const [Prop('pullBar')]),
  'straightArm': Pat(_p(15, 0, 0, 150, 150), _p(15, 0, 0, 20, 20), anchorX: .3, anchorY: 1.6),

  // ── core ──
  'crunch': Pat(_p(-90, 125, 30, 130, 215), _p(-58, 125, 30, 130, 215),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'situp': Pat(_p(-90, 125, 30, 90, 90), _p(8, 125, 30, 90, 90),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'legRaise': Pat(_p(-90, 92, 92, 0, 0), _p(-90, 178, 178, 0, 0),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'hangLegRaise': Pat(_p(0, 0, 0, 180, 180), _p(0, 90, 90, 180, 180),
      ground: Ground.hang, attach: 'none', props: const [Prop('pullBar')]),
  'plank': _hold(_p(82, -80, -80, 0, 90), ground: Ground.floor2, attach: 'none'),
  'sidePlank': _hold(_p(62, -62, -62, 0, 90), ground: Ground.floor2, attach: 'none'),
  'twist': Pat(_p(-30, 125, 45, 70, 70), _p(-30, 125, 45, 120, 120),
      ground: Ground.rest, restH: .06, floorHip: true),
  'climber': Pat(_p(80, -80, -80, 0, 0, thigh2: -80, shin2: -80),
      _p(80, -80, -80, 0, 0, thigh2: 60, shin2: -10), ground: Ground.floor2, attach: 'none'),
  'deadBug': Pat(_p(-90, 170, 90, 180, 180), _p(-90, 170, 90, 180, 180, upper2: -100, fore2: -100, thigh2: 95, shin2: 95),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'birdDog': Pat(_p(84, 0, -90, 0, 0), _p(84, 0, -90, 0, 0, upper2: 92, fore2: 92, thigh2: -82, shin2: -82),
      ground: Ground.floor2, attach: 'none'),
  'hollow': _hold(_p(-72, 112, 112, -110, -110), ground: Ground.rest, attach: 'none', floorHip: true),
  'vup': Pat(_p(-90, 98, 98, -110, -110), _p(-28, 140, 140, 95, 95),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'wheel': Pat(_p(20, 10, -90, 20, 20), _p(80, 10, -90, 100, 100),
      ground: Ground.floor2),
  'woodchop': Pat(_p(0, 0, 0, 140, 140), _p(18, 0, 0, 25, 25), anchorX: .6, anchorY: 1.5),
  'pallof': _hold(_p(0, 4, 0, 90, 90, thigh2: -4), props: const []),
  'sideBend': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 8, tilt: 0), fb: const FPose(arm: 8, tilt: 24)),

  // ── cardio ──
  'run': Pat(_p(10, 55, 0, -50, 40, thigh2: -35, shin2: -90, upper2: 60, fore2: 100),
      _p(10, -35, -90, 60, 100, thigh2: 55, shin2: 0, upper2: -50, fore2: 40), attach: 'none'),
  'walk': Pat(_p(2, 22, 0, -25, 20, thigh2: -20, shin2: -18, upper2: 25, fore2: 40),
      _p(2, -20, -18, 25, 40, thigh2: 22, shin2: 0, upper2: -25, fore2: 20)),
  'bike': Pat(_p(38, 20, 5, 60, 120, thigh2: 100, shin2: 25),
      _p(38, 100, 25, 60, 120, thigh2: 20, shin2: 5),
      ground: Ground.rest, attach: 'none', restH: .78, props: const [Prop('saddle')]),
  'swim': Pat(_p(88, -88, -88, 100, 100, upper2: -80, fore2: -80, thigh2: -85, shin2: -95),
      _p(88, -88, -88, -80, -80, upper2: 100, fore2: 100, thigh2: -95, shin2: -85),
      ground: Ground.none, attach: 'none'),
  'rowMachine': Pat(_p(30, 100, 55, 90, 90), _p(-18, 90, 92, -50, 40),
      ground: Ground.rest, restH: .2, attach: 'none', props: const [Prop('seat')]),
  'rope': Pat(_p(0, 0, 0, 25, 90), _p(0, 0, 0, 25, 90, lift: .1), attach: 'none'),
  'jack': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 10, leg: 4), fb: const FPose(arm: 150, leg: 24, lift: .05)),
  'burpee': Pat(_p(70, 100, -20, 0, 0), _p(0, 4, -6, 175, 175, lift: .14), attach: 'none'),
  'boxJump': Pat(_p(40, 100, -15, -40, -40), _p(0, 0, 0, 20, 20, boxNear: .3, boxFar: .3),
      attach: 'none', props: const [Prop('boxFront', .3)], boxX: .5, boxH: .3),
  'battleRope': Pat(_p(25, 60, -20, 60, 70, upper2: 15, fore2: 20), _p(25, 60, -20, 15, 20, upper2: 60, fore2: 70), attach: 'none'),
  'punch': Pat(_p(6, 22, 0, 30, 120, thigh2: -16, shin2: -6, upper2: 85, fore2: 90),
      _p(6, 22, 0, 85, 90, thigh2: -16, shin2: -6, upper2: 30, fore2: 120), attach: 'none'),

  // ── movilidad ──
  'downDog': _hold(_p(145, -35, -35, 35, 35), ground: Ground.floor2, attach: 'none'),
  'warrior': _hold(_p(0, 78, 0, 90, 90, thigh2: -48, shin2: -48, upper2: -90, fore2: -90), attach: 'none'),
  'sunSalute': Pat(_p(-8, 0, 0, 175, 175), _p(165, 0, 0, 8, 8), attach: 'none'),
  'tree': _hold(_p(0, 0, 0, 175, 175, thigh2: 72, shin2: -105), attach: 'none'),
  'child': _hold(_p(95, 75, -100, 95, 95), ground: Ground.floor2, attach: 'none'),
  'cobra': _hold(_p(38, -92, -92, 8, 4), ground: Ground.floor2, attach: 'none'),
  'catCow': Pat(_p(78, 0, -90, 0, 0, head: -40), _p(92, 0, -90, 0, 0, head: 35),
      ground: Ground.floor2, attach: 'none'),
  'hamStretch': Pat(_p(0, 90, 90, 90, 90), _p(70, 90, 90, 112, 112),
      ground: Ground.rest, attach: 'none', floorHip: true),
  'quadStretch': _hold(_p(0, 0, 0, -22, -150, thigh2: -6, shin2: -150), attach: 'none'),
  'chestStretch': _hold(_p(-4, 0, 0, -55, -55), attach: 'none'),
  'hipStretch': _hold(_p(0, 90, 0, 40, 10, thigh2: -10, shin2: -92), attach: 'none'),
  'getup': Pat(_p(-35, 85, 5, 180, 180, thigh2: 20, shin2: 40), _p(0, 0, 0, 180, 180),
      ground: Ground.rest, restH: .06, floorHip: true),

  // ── funcional ──
  'farmer': Pat(_p(2, 22, 0, 3, 3, thigh2: -20, shin2: -18), _p(2, -20, -18, 3, 3, thigh2: 22, shin2: 0)),
  'sled': Pat(_p(60, 40, -30, 100, 100, thigh2: -30, shin2: -50),
      _p(60, -30, -50, 100, 100, thigh2: 40, shin2: -30), props: const [Prop('sled')]),

  // ── nuevos ──
  'neckFlex': Pat(_stand, _p(0, 0, 0, 0, 0, head: 38), attach: 'none'),
  'neckExt': Pat(_stand, _p(0, 0, 0, 0, 0, head: -30), attach: 'none'),
  'toeRaise': Pat(_p(-6, 0, 0, 0, 0), _p(-6, 0, 0, 0, 0, toe: 38), attach: 'none', props: const [Prop('wall')]),
  'kneeRaise': Pat(_p(0, 0, 0, -20, 20, upper2: 30, fore2: 70), _p(0, 90, 0, 30, 70, upper2: -20, fore2: 20), attach: 'none'),
  'pushPlus': Pat(_p(80, -80, -80, 0, 0), _p(80, -80, -80, 0, 0, shr: -.03), ground: Ground.floor2, attach: 'none'),
  'bearCrawl': Pat(_p(72, 5, -82, 0, 0, thigh2: 5, shin2: -82),
      _p(72, 55, -25, 0, 0, thigh2: 5, shin2: -82, upper2: 40, fore2: 25), ground: Ground.floor2, attach: 'none'),
  'inchworm': Pat(_p(165, 0, 0, 5, 5), _p(80, -80, -80, 0, 0), ground: Ground.floor2, attach: 'none'),
  'jumpLunge': Pat(_p(4, 90, 0, 0, 0, thigh2: -20, shin2: -80),
      _p(4, -20, -80, 0, 0, thigh2: 90, shin2: 0, lift: .1), attach: 'none'),
  'skater': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 40, leg: 36, leg2: 4, drop: .04, tilt: 8), fb: const FPose(arm: 40, leg: 4, leg2: 36, drop: .04, tilt: -8)),
  'cossack': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 10, leg: 4), fb: const FPose(arm: 10, leg: 34, leg2: 4, drop: .13)),
  'boat': _hold(_p(-34, 135, 135, 90, 90), ground: Ground.rest, attach: 'none', floorHip: true),
  'happyBaby': _hold(_p(-90, 160, 100, 165, 125), ground: Ground.rest, attach: 'none', floorHip: true),
  'plow': _hold(_p(-90, 205, 265, 95, 95), ground: Ground.rest, attach: 'none', floorHip: true),
  'armCircle': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 90), fb: const FPose(arm: 165)),
  'deadHang': _hold(_p(0, 0, -15, 180, 180), ground: Ground.hang, attach: 'none', props: const [Prop('pullBar')]),
  'scapPull': Pat(_p(0, 0, -15, 180, 180, shr: .05), _p(0, 0, -15, 180, 180),
      ground: Ground.hang, attach: 'none', props: const [Prop('pullBar')]),
  'windmill': Pat(const _FStub(), const _FStub(), fa: const FPose(arm: 160, tilt: 0), fb: const FPose(arm: 160, tilt: 30)),
};

class _FStub extends Pose {
  const _FStub() : super(0, 0, 0, 0, 0);
}

// ═════════════════════ Cinemática ═════════════════════

const _tl = .30, _ul = .17, _fl = .16, _th = .25, _sh = .25;

Offset _dirDown(double deg) {
  final r = deg * math.pi / 180;
  return Offset(math.sin(r), math.cos(r));
}

Offset _dirUp(double deg) {
  final r = deg * math.pi / 180;
  return Offset(math.sin(r), -math.cos(r));
}

class Skel {
  late Offset hip, s, head, el, wr, el2, wr2, kn, an, toe, kn2, an2, toe2;
  late double floorLine;
  late double boxNear, boxFar;
}

Skel _fk(Pose p, Ground g, Pat pat) {
  final k = Skel();
  const hip0 = Offset.zero;
  var s = hip0 + _dirUp(p.torso) * _tl;
  final head = s + _dirUp(p.torso + p.head) * .12;
  s = s + Offset(0, -p.shr);
  final el = s + _dirDown(p.upper) * _ul;
  final wr = el + _dirDown(p.fore) * _fl;
  final el2 = s + _dirDown(p.upper2 ?? p.upper) * _ul;
  final wr2 = el2 + _dirDown(p.fore2 ?? p.fore) * _fl;
  final kn = hip0 + _dirDown(p.thigh) * _th;
  final an = kn + _dirDown(p.shin) * _sh;
  final kn2 = hip0 + _dirDown(p.thigh2 ?? p.thigh) * _th;
  final an2 = kn2 + _dirDown(p.shin2 ?? p.shin) * _sh;
  const toeL = .08;
  k
    ..hip = hip0
    ..s = s
    ..head = head
    ..el = el
    ..wr = wr
    ..el2 = el2
    ..wr2 = wr2
    ..kn = kn
    ..an = an
    ..toe = an + Offset(toeL * math.cos(p.toe * math.pi / 180), .02 - toeL * math.sin(p.toe * math.pi / 180))
    ..kn2 = kn2
    ..an2 = an2
    ..toe2 = an2 + Offset(toeL * math.cos(p.toe * math.pi / 180), .02 - toeL * math.sin(p.toe * math.pi / 180))
    ..floorLine = 0
    ..boxNear = p.boxNear
    ..boxFar = p.boxFar;

  double dy = 0;
  switch (g) {
    case Ground.stand:
      dy = math.min(-(.03 + p.boxNear) - an.dy, -(.03 + p.boxFar) - an2.dy) - p.lift;
    case Ground.rest:
      dy = -(pat.restH);
    case Ground.shoulder:
      dy = -(pat.restH) - s.dy;
    case Ground.hang:
      dy = -1.12 - math.min(wr.dy, wr2.dy);
    case Ground.floor2:
      final low = [wr.dy + .02, wr2.dy + .02, an.dy + .04, an2.dy + .04, kn.dy + .03]
          .reduce(math.max);
      dy = -low;
    case Ground.none:
      dy = -.5;
  }
  Offset sh(Offset o) => o + Offset(0, dy);
  k
    ..hip = sh(k.hip)
    ..s = sh(k.s)
    ..head = sh(k.head)
    ..el = sh(k.el)
    ..wr = sh(k.wr)
    ..el2 = sh(k.el2)
    ..wr2 = sh(k.wr2)
    ..kn = sh(k.kn)
    ..an = sh(k.an)
    ..toe = sh(k.toe)
    ..kn2 = sh(k.kn2)
    ..an2 = sh(k.an2)
    ..toe2 = sh(k.toe2);
  return k;
}

// ═════════════════════ Dibujo ═════════════════════

/// Zonas de la figura que se resaltan según los músculos principales.
Set<String> bodyRegions(ExerciseDef d) {
  const legs = {Muscle.cuadriceps, Muscle.isquios, Muscle.gluteos, Muscle.gluteoMedio, Muscle.aductores,
    Muscle.gemelos, Muscle.soleo, Muscle.flexoresCadera, Muscle.tibial, Muscle.vastoMedial};
  const arms = {Muscle.biceps, Muscle.triceps, Muscle.antebrazos, Muscle.braquial, Muscle.extensores,
    Muscle.deltoidesAnt, Muscle.deltoidesLat, Muscle.deltoidesPost, Muscle.manguito};
  final out = <String>{};
  for (final m in d.primary) {
    if (legs.contains(m)) {
      out.add('legs');
    } else if (arms.contains(m)) {
      out.add('arms');
    } else {
      out.add('torso');
    }
  }
  return out;
}

class PictogramPainter extends CustomPainter {
  final String patternId;
  final double t; // 0..1
  final Color color;
  final Color ghost;
  final bool showGhost;
  final String equipment;
  final Set<String> highlight; // legs, arms, torso
  final Color? accent;
  PictogramPainter(this.patternId, this.t, this.color,
      {Color? ghost, this.showGhost = true, this.equipment = '', this.highlight = const {}, this.accent})
      : ghost = ghost ?? color.withValues(alpha: .28);

  @override
  void paint(Canvas canvas, Size size) {
    final pat = patterns[patternId] ?? patterns['squatBody']!;
    if (pat.fa != null) return _paintFront(canvas, size, pat);

    final ga = pat.ground;
    final ka = _fk(pat.a, ga, pat);
    final kb = _fk(pat.b, ga, pat);
    final k = _fk(pat.a.lerp(pat.b, t), ga, pat);

    // ventana que abarca ambas poses
    final pts = <Offset>[];
    for (final s in [ka, kb]) {
      pts.addAll([s.hip, s.s, s.head, s.el, s.wr, s.el2, s.wr2, s.kn, s.an, s.toe, s.kn2, s.an2, s.toe2]);
    }
    pts.add(Offset(ka.hip.dx, 0));
    if (pat.anchorX != null) pts.add(Offset(ka.hip.dx + pat.anchorX!, -(pat.anchorY ?? 0) - .1));
    if (pat.props.any((p) => p.kind == 'boxFront' || p.kind == 'boxNear')) {
      pts.add(Offset(ka.hip.dx + .75, -.32));
    }
    if (pat.props.any((p) => p.kind == 'pullBar')) pts.add(Offset(ka.hip.dx, -1.2));
    var minX = pts.map((e) => e.dx).reduce(math.min) - .16;
    var maxX = pts.map((e) => e.dx).reduce(math.max) + .16;
    var minY = pts.map((e) => e.dy).reduce(math.min) - .18;
    var maxY = pts.map((e) => e.dy).reduce(math.max) + .10;
    final w = maxX - minX, h = maxY - minY;
    final sc = math.min(size.width / w, size.height / h);
    final ox = (size.width - w * sc) / 2 - minX * sc;
    final oy = (size.height - h * sc) / 2 - minY * sc;
    Offset m(Offset o) => Offset(o.dx * sc + ox, o.dy * sc + oy);
    final lw = math.max(2.0, sc * .04);

    // suelo
    final floorY = m(const Offset(0, 0)).dy;
    final line = Paint()
      ..color = color.withValues(alpha: .25)
      ..strokeWidth = math.max(1.2, lw * .5);
    canvas.drawLine(Offset(0, floorY), Offset(size.width, floorY), line);

    _props(canvas, pat, ka, k, m, sc, lw);
    if (showGhost && !pat.hold) {
      _figure(canvas, kb, m, sc, lw, ghost, ghost, pat, equip: false);
    }
    _figure(canvas, k, m, sc, lw, color, color.withValues(alpha: .55), pat, equip: true);
  }

  void _figure(Canvas canvas, Skel k, Offset Function(Offset) m, double sc, double lw,
      Color c, Color far, Pat pat, {required bool equip}) {
    Paint p(Color col, [double w = 1]) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw * w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void seg(List<Offset> pts, Paint pa) {
      final path = Path()..moveTo(m(pts.first).dx, m(pts.first).dy);
      for (final o in pts.skip(1)) {
        path.lineTo(m(o).dx, m(o).dy);
      }
      canvas.drawPath(path, pa);
    }

    // zonas que trabajan, en color de acento (solo en la figura principal)
    final hi = equip && accent != null ? highlight : const <String>{};
    Color col(String region, Color base) => hi.contains(region) ? accent! : base;
    Color colFar(String region) => hi.contains(region) ? accent!.withValues(alpha: .55) : far;
    // lado lejano
    seg([k.hip, k.kn2, k.an2, k.toe2], p(colFar('legs')));
    seg([k.s, k.el2, k.wr2], p(colFar('arms')));
    // tronco y lado cercano
    seg([k.hip, k.s], p(col('torso', c), 1.5));
    seg([k.hip, k.kn, k.an, k.toe], p(col('legs', c)));
    seg([k.s, k.el, k.wr], p(col('arms', c)));
    canvas.drawCircle(m(k.head), sc * .065, Paint()..color = c);
    if (equip) _equipment(canvas, pat, k, m, sc, lw, c);
  }

  void _equipment(Canvas canvas, Pat pat, Skel k, Offset Function(Offset) m, double sc,
      double lw, Color c) {
    if (pat.attach == 'none') return;
    final e = equipment;
    final plate = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw * .8;
    Offset at;
    switch (pat.attach) {
      case 'neck':
        at = k.s + const Offset(-.02, 0);
      case 'hip':
        at = k.hip;
      default:
        at = k.wr;
    }
    if (e == 'Barra' || e == 'Barra Z' || e == 'Disco') {
      canvas.drawCircle(m(at), sc * .10, plate);
      canvas.drawCircle(m(at), sc * .035, Paint()..color = c);
    } else if (e == 'Mancuernas' || e == 'Mancuerna' || e == 'Balón') {
      final r = Rect.fromCenter(center: m(at), width: sc * .11, height: sc * .06);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(sc * .02)), Paint()..color = c);
      if (e != 'Mancuerna' && pat.attach == 'wrist') {
        final r2 = Rect.fromCenter(center: m(k.wr2), width: sc * .11, height: sc * .06);
        canvas.drawRRect(RRect.fromRectAndRadius(r2, Radius.circular(sc * .02)),
            Paint()..color = c.withValues(alpha: .6));
      }
    } else if (e == 'Kettlebell') {
      canvas.drawCircle(m(at + const Offset(0, .04)), sc * .06, Paint()..color = c);
      canvas.drawArc(Rect.fromCenter(center: m(at + const Offset(0, -.01)), width: sc * .08, height: sc * .08),
          math.pi, math.pi, false, plate);
    } else if (e == 'Polea' && pat.anchorX != null) {
      final anchor = Offset(pat.anchorX!, -(pat.anchorY ?? 0));
      canvas.drawLine(m(anchor), m(at), Paint()
        ..color = c.withValues(alpha: .7)
        ..strokeWidth = lw * .35);
      canvas.drawCircle(m(anchor), sc * .03, Paint()..color = c);
      canvas.drawCircle(m(at), sc * .02, Paint()..color = c);
    } else if (e == 'Máquina' || e == 'Polea') {
      canvas.drawCircle(m(at), sc * .03, Paint()..color = c);
    } else if (e == 'Cuerdas' || e == 'Saco') {
      canvas.drawCircle(m(at), sc * .04, Paint()..color = c);
    }
  }

  void _props(Canvas canvas, Pat pat, Skel ka, Skel k, Offset Function(Offset) m, double sc, double lw) {
    final fill = Paint()..color = color.withValues(alpha: .18);
    final edge = Paint()
      ..color = color.withValues(alpha: .45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw * .45;
    void rect(double x0, double y0, double x1, double y1) {
      final r = Rect.fromPoints(m(Offset(x0, y0)), m(Offset(x1, y1)));
      canvas.drawRect(r, fill);
      canvas.drawRect(r, edge);
    }

    void legs(double x, double yTop) {
      canvas.drawLine(m(Offset(x, yTop)), m(Offset(x, 0)), edge);
    }

    final hip = ka.hip;
    for (final pr in pat.props) {
      switch (pr.kind) {
        case 'bench':
          rect(hip.dx - .45, hip.dy + .05, hip.dx + .10, hip.dy + .11);
          legs(hip.dx - .40, hip.dy + .11);
          legs(hip.dx + .05, hip.dy + .11);
        case 'inclineBench':
          final d = _dirUp(-50);
          final a0 = hip + d * .46 + const Offset(-.0, .06);
          canvas.drawLine(m(a0), m(hip + const Offset(0, .06)), edge..strokeWidth = lw * 1.6);
          rect(hip.dx, hip.dy + .05, hip.dx + .18, hip.dy + .10);
          legs(hip.dx + .1, hip.dy + .1);
        case 'benchShoulder':
          rect(ka.s.dx - .22, ka.s.dy + .05, ka.s.dx + .12, ka.s.dy + .11);
          legs(ka.s.dx - .15, ka.s.dy + .11);
        case 'seat':
          rect(hip.dx - .16, hip.dy + .05, hip.dx + .10, hip.dy + .10);
          legs(hip.dx - .06, hip.dy + .10);
        case 'seatBack':
          rect(hip.dx - .16, hip.dy + .05, hip.dx + .08, hip.dy + .09);
          final d = _dirUp(-50);
          canvas.drawLine(m(hip + const Offset(0, .06)), m(hip + d * .50 + const Offset(0, .06)),
              edge..strokeWidth = lw * 1.5);
        case 'saddle':
          canvas.drawLine(m(hip + const Offset(-.07, .05)), m(hip + const Offset(.05, .05)), edge..strokeWidth = lw * 1.4);
          canvas.drawLine(m(hip + const Offset(0, .05)), m(hip + const Offset(0, .42)), edge);
          canvas.drawCircle(m(hip + const Offset(.28, .65)), sc * .20, edge..strokeWidth = lw * .5);
          canvas.drawCircle(m(hip + const Offset(-.45, .65)), sc * .20, edge);
        case 'pad45':
          canvas.drawLine(m(hip + const Offset(.10, -.10)), m(hip + const Offset(-.35, .35)), edge..strokeWidth = lw * 1.6);
        case 'bars':
          final y = math.min(k.wr.dy, k.wr2.dy) + .03;
          canvas.drawLine(m(Offset(k.wr.dx - .14, y)), m(Offset(k.wr.dx + .12, y)), edge..strokeWidth = lw * 1.2);
          legs(k.wr.dx, y);
        case 'pullBar':
          canvas.drawLine(m(Offset(hip.dx - .25, -1.12)), m(Offset(hip.dx + .35, -1.12)), edge..strokeWidth = lw * 1.2);
        case 'wall':
          canvas.drawLine(m(Offset(hip.dx - .13, hip.dy - .55)), m(Offset(hip.dx - .13, 0)), edge..strokeWidth = lw * 1.4);
        case 'rearBench':
          rect(hip.dx - .52, -.25, hip.dx - .30, -.20);
          legs(hip.dx - .41, -.20);
        case 'boxNear':
          rect(hip.dx + .15, -pr.v, hip.dx + .5, 0);
        case 'boxFront':
          rect(hip.dx + .45, -pr.v, hip.dx + .95, 0);
        case 'sled':
          rect(k.wr.dx + .02, -.30, k.wr.dx + .30, -.02);
      }
    }
  }

  // ── Figura de frente ──
  void _paintFront(Canvas canvas, Size size, Pat pat) {
    final f = pat.fa!.lerp(pat.fb!, t);
    final fb = pat.fb!;
    const sw = .20, hw = .09;
    Offset shoulderL(double tilt) => const Offset(-sw, 0);
    // ventana fija
    const w = 1.1, h = 1.1;
    final sc = math.min(size.width / w, size.height / h);
    final ox = size.width / 2, oy = size.height * .5 + .0;
    Offset m(Offset o) => Offset(o.dx * sc + ox, (o.dy - .5) * sc + oy);
    final lw = math.max(2.0, sc * .04);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(m(const Offset(-.5, .97)), m(const Offset(.5, .97)),
        Paint()..color = color.withValues(alpha: .25)..strokeWidth = math.max(1.2, lw * .5));

    void draw(FPose fp, Paint pa, {bool head = true, bool equip = false}) {
      final tilt = fp.tilt * math.pi / 180;
      final hipY = .45 + fp.drop - fp.lift;
      final hip = Offset(0, hipY);
      final neck = hip + Offset(math.sin(tilt), -math.cos(tilt)) * .30;
      Offset arm(Offset sh, double a, double fo, double sgn) {
        final e = sh + Offset(sgn * math.sin(a * math.pi / 180), math.cos(a * math.pi / 180)) * _ul;
        final w2 = e + Offset(sgn * math.sin(fo * math.pi / 180), math.cos(fo * math.pi / 180)) * _fl;
        canvas.drawLine(m(sh), m(e), pa);
        canvas.drawLine(m(e), m(w2), pa);
        return w2;
      }

      Offset leg(double sgn, double a, double kneeBend) {
        final h0 = hip + Offset(sgn * hw, 0);
        final kn = h0 + Offset(sgn * math.sin(a * math.pi / 180), math.cos(a * math.pi / 180)) * _th;
        final an = kn + Offset(sgn * math.sin((a - kneeBend) * math.pi / 180), math.cos((a - kneeBend) * math.pi / 180)) * _sh;
        canvas.drawLine(m(h0), m(kn), pa);
        canvas.drawLine(m(kn), m(an), pa);
        return an;
      }

      canvas.drawLine(m(hip), m(neck), pa..strokeWidth = lw * 1.5);
      pa.strokeWidth = lw;
      canvas.drawLine(m(hip + const Offset(-hw, 0)), m(hip + const Offset(hw, 0)), pa);
      canvas.drawLine(m(neck + const Offset(-sw, 0)), m(neck + const Offset(sw, 0)), pa);
      final shL = neck + const Offset(-sw, 0), shR = neck + const Offset(sw, 0);
      final wl = arm(shL, f.arm == fp.arm ? fp.arm : fp.arm, fp.fore, -1);
      final wrr = arm(shR, fp.arm, fp.fore, 1);
      leg(-1, fp.leg2, fp.drop > 0 ? 24 : 0);
      leg(1, fp.leg, fp.drop > 0 ? 24 : 0);
      if (head) {
        canvas.drawCircle(m(neck + Offset(math.sin(tilt), -math.cos(tilt)) * .11), sc * .065, Paint()..color = pa.color);
      }
      if (equip && (equipment == 'Mancuernas' || equipment == 'Mancuerna' || equipment == 'Polea')) {
        for (final o in [wl, wrr]) {
          final r = Rect.fromCenter(center: m(o), width: sc * .06, height: sc * .10);
          canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(sc * .02)), Paint()..color = pa.color);
        }
      }
    }

    shoulderL(0);
    if (showGhost && !pat.hold) {
      draw(fb, Paint()
        ..color = ghost
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw
        ..strokeCap = StrokeCap.round);
    }
    draw(f, p, equip: true);
  }

  @override
  bool shouldRepaint(covariant PictogramPainter o) =>
      o.t != t || o.patternId != patternId || o.color != color || o.equipment != equipment;
}

/// Pictograma de un ejercicio (opcionalmente animado).
class ExercisePictogram extends StatefulWidget {
  final ExerciseDef def;
  final double size;
  final bool animate;
  final Color? color;
  const ExercisePictogram({super.key, required this.def, this.size = 64, this.animate = false, this.color});
  @override
  State<ExercisePictogram> createState() => _ExercisePictogramState();
}

class _ExercisePictogramState extends State<ExercisePictogram> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant ExercisePictogram old) {
    super.didUpdateWidget(old);
    if (widget.animate && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.animate && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final pat = widget.def.pattern;
    if (pat.isEmpty || !patterns.containsKey(pat)) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Icon(widget.def.isCardio ? Icons.directions_run : Icons.fitness_center,
            size: widget.size * .5, color: color),
      );
    }
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (c, _) => CustomPaint(
          painter: PictogramPainter(pat, Curves.easeInOut.transform(_c.value), color,
              equipment: widget.def.equipment),
        ),
      ),
    );
  }
}

// ═════════════════════ Animación de la técnica (ficha del ejercicio) ═════════════════════

/// Animación con ritmo realista (ida, pausa, vuelta controlada, pausa), zonas que
/// trabajan resaltadas, rótulo de la fase, contador de repeticiones y controles.
class TechniqueAnimation extends StatefulWidget {
  final ExerciseDef def;
  final double height;
  const TechniqueAnimation({super.key, required this.def, this.height = 230});
  @override
  State<TechniqueAnimation> createState() => _TechniqueAnimationState();
}

class _TechniqueAnimationState extends State<TechniqueAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  bool _slow = false;
  int _reps = 0;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (_c.value < _last) _reps++; // ha vuelto a empezar el ciclo
      _last = _c.value;
    });
    _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Posición (0 = inicio, 1 = final) y nombre de la fase para un instante del ciclo.
  (double, String) _phase(double v, Pat pat) {
    final ease = Curves.easeInOut.transform;
    if (pat.hold) return (0, 'Mantén la posición');
    if (v < .12) return (0, 'Posición inicial');
    if (v < .45) return (ease((v - .12) / .33), _toEnd(pat));
    if (v < .58) return (1, 'Pausa breve');
    if (v < .92) return (1 - ease((v - .58) / .34), 'Vuelve despacio, con control');
    return (0, 'Posición inicial');
  }

  String _toEnd(Pat pat) => widget.def.isCardio ? 'Movimiento' : 'Movimiento (con fuerza)';

  void _setSpeed(bool slow) {
    setState(() => _slow = slow);
    final playing = _c.isAnimating;
    _c.duration = Duration(milliseconds: slow ? 6800 : 3400);
    if (playing) _c.repeat();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final d = widget.def;
    final pat = patterns[d.pattern];
    if (pat == null) {
      return SizedBox(
        height: widget.height,
        child: Center(child: ExercisePictogram(def: d, size: widget.height * .8, animate: true)),
      );
    }
    final regions = bodyRegions(d);
    return Column(children: [
      Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (c, _) {
            final (t, label) = _phase(_c.value, pat);
            return Stack(children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 28, 12, 12),
                  child: CustomPaint(
                    painter: PictogramPainter(d.pattern, t, cs.onSurface,
                        equipment: d.equipment, highlight: regions, accent: cs.primary),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 8,
                right: 70,
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary)),
              ),
              if (!pat.hold)
                Positioned(
                  right: 12,
                  top: 8,
                  child: Text('Rep. ${_reps + 1}', style: TextStyle(fontSize: 12, color: cs.outline)),
                ),
            ]);
          },
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        IconButton(
          tooltip: _c.isAnimating ? 'Pausar' : 'Reproducir',
          onPressed: () => setState(() => _c.isAnimating ? _c.stop() : _c.repeat()),
          icon: Icon(_c.isAnimating ? Icons.pause_circle_outline : Icons.play_circle_outline),
        ),
        IconButton(
          tooltip: 'Ver la posición inicial',
          onPressed: () => setState(() {
            _c.stop();
            _c.value = .05;
          }),
          icon: const Icon(Icons.first_page),
        ),
        IconButton(
          tooltip: 'Ver la posición final',
          onPressed: () => setState(() {
            _c.stop();
            _c.value = .5;
          }),
          icon: const Icon(Icons.last_page),
        ),
        const Spacer(),
        FilterChip(
          avatar: const Icon(Icons.slow_motion_video, size: 16),
          label: const Text('Lento'),
          selected: _slow,
          showCheckmark: false,
          onSelected: _setSpeed,
        ),
      ]),
      if (regions.isNotEmpty)
        Text(
          'En color: ${[
            if (regions.contains('legs')) 'piernas',
            if (regions.contains('arms')) 'brazos y hombros',
            if (regions.contains('torso')) 'tronco',
          ].join(', ')}, la zona que más trabaja.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: cs.outline),
        ),
    ]);
  }
}

// ═════════════════════ Instrucciones ═════════════════════

const patternTips = <String, String>{
  'squat': 'Barra sobre la parte alta de la espalda. Baja con la espalda recta y las rodillas siguiendo la línea de los pies, hasta que los muslos queden paralelos al suelo. Empuja con todo el pie para subir.',
  'squatFront': 'Barra apoyada en los hombros por delante, codos altos. Mantén el torso lo más vertical posible y baja hasta paralelo.',
  'goblet': 'Sujeta la pesa pegada al pecho. Baja entre las rodillas con el torso erguido y sube empujando el suelo.',
  'squatBody': 'Brazos al frente para equilibrarte. Cadera atrás y abajo, rodillas sin pasar mucho la punta de los pies.',
  'jumpSquat': 'Baja a sentadilla y salta explosivamente con los brazos arriba. Aterriza suave, flexionando rodillas y cadera.',
  'wallSit': 'Espalda apoyada en la pared y muslos paralelos al suelo. Mantén la posición sin que las rodillas pasen de los pies.',
  'lunge': 'Da un paso largo, baja hasta que ambas rodillas formen unos 90° y vuelve empujando con el pie delantero.',
  'splitSquat': 'Pie trasero elevado en un banco. Baja con el torso recto hasta que el muslo delantero quede paralelo y sube.',
  'lateralLunge': 'Da un paso lateral largo, siéntate sobre esa pierna manteniendo la otra extendida y vuelve al centro.',
  'stepUp': 'Sube al cajón empujando con la pierna de arriba, sin impulsarte con la de abajo. Baja de forma controlada.',
  'legPress': 'Espalda y cadera pegadas al respaldo. Baja hasta unos 90° de rodilla y empuja sin bloquear del todo las rodillas.',
  'legExt': 'Sentado, extiende las rodillas hasta casi bloquear, aprieta el cuádriceps un instante y baja despacio.',
  'legCurl': 'Flexiona las rodillas llevando los talones hacia los glúteos y vuelve lento, sin que la cadera se despegue.',
  'hipThrust': 'Espalda alta apoyada en el banco, barra sobre la cadera. Empuja con los talones hasta alinear rodillas, cadera y hombros y aprieta glúteos.',
  'bridge': 'Tumbado con las rodillas flexionadas, eleva la cadera apretando glúteos hasta formar una línea recta de hombros a rodillas.',
  'calfRaise': 'Sube sobre las puntas de los pies lo más alto posible, pausa arriba y baja despacio estirando el gemelo.',
  'donkey': 'A cuatro apoyos, lleva una pierna hacia atrás y arriba con la rodilla flexionada, apretando el glúteo, sin arquear la espalda.',
  'abductor': 'Abre las piernas contra la resistencia moviendo solo la cadera; vuelve controlado.',
  'adductor': 'Junta las piernas contra la resistencia apretando la cara interna del muslo; abre despacio.',
  'sideLegRaise': 'Eleva la pierna hacia el lado con el pie mirando al frente, sin inclinar el tronco, y baja despacio.',
  'deadlift': 'Barra pegada a las piernas, espalda neutra. Empuja el suelo con los pies y extiende cadera y rodillas a la vez hasta estar erguido.',
  'rdl': 'Piernas casi rectas, lleva la cadera atrás deslizando la barra por los muslos hasta notar el estiramiento de isquios; sube apretando glúteos.',
  'goodMorning': 'Barra sobre los hombros, flexiona la cadera hacia atrás con la espalda recta hasta casi paralelo al suelo y vuelve.',
  'swing': 'Bisagra de cadera: lanza la cadera hacia delante para que la pesa suba hasta el pecho. La fuerza viene de glúteos, no de los brazos.',
  'clean': 'Desde el suelo, extiende cadera y rodillas con explosividad y recibe la barra sobre los hombros doblando las rodillas.',
  'thruster': 'Sentadilla frontal y, al subir, empuja la barra por encima de la cabeza en un solo movimiento fluido.',
  'backExt': 'Cadera apoyada en el cojín, baja el tronco con la espalda recta y sube hasta alinear con las piernas sin hiperextender.',
  'superman': 'Boca abajo, eleva a la vez brazos y piernas, mantén un instante y baja con control.',
  'bench': 'Escápulas juntas y pies firmes. Baja la barra hasta rozar el pecho y empuja hasta estirar los brazos sin despegar la espalda.',
  'incline': 'Banco inclinado. Baja la carga hacia la parte alta del pecho y empuja hacia arriba.',
  'fly': 'Brazos casi rectos con ligera flexión de codo: ábrelos en arco hasta notar el estiramiento del pecho y júntalos arriba.',
  'pullover': 'Con una pesa sobre el pecho, llévala hacia atrás por encima de la cabeza con los brazos casi rectos y vuelve.',
  'pushup': 'Cuerpo en línea recta, manos bajo los hombros. Baja el pecho hasta casi tocar el suelo y empuja sin hundir la cadera.',
  'dips': 'Baja flexionando los codos hasta unos 90° y empuja hasta extender los brazos. Inclina el torso para trabajar más pecho.',
  'ohp': 'Barra a la altura de los hombros. Empuja por encima de la cabeza hasta extender los brazos, con abdomen y glúteos apretados.',
  'frontRaise': 'Eleva los brazos al frente hasta la altura de los hombros, sin balancear el cuerpo, y baja lento.',
  'lateral': 'Eleva los brazos hacia los lados hasta la altura de los hombros con los codos ligeramente flexionados y baja controlando.',
  'rearDelt': 'Con el torso inclinado, abre los brazos hacia los lados apretando la parte trasera del hombro.',
  'upright': 'Sube la barra pegada al cuerpo hasta el pecho con los codos por encima de las muñecas y baja despacio.',
  'shrug': 'Sube los hombros hacia las orejas sin girar, pausa arriba y baja lento.',
  'facePull': 'Tira de la cuerda hacia la cara separando las manos y abriendo los codos; junta las escápulas.',
  'extRot': 'Codo pegado al costado y flexionado a 90°. Rota el antebrazo hacia fuera y vuelve con control.',
  'curl': 'Codos pegados al cuerpo. Sube la pesa flexionando solo el codo, aprieta el bíceps y baja despacio.',
  'wristCurl': 'Antebrazo apoyado en el muslo con la muñeca libre: flexiona y extiende la muñeca de forma controlada.',
  'triOverhead': 'Codos hacia delante y pegados a la cabeza. Extiende los brazos hacia arriba y baja detrás de la cabeza.',
  'pushdown': 'Codos pegados a los costados. Empuja hacia abajo hasta extender los brazos y vuelve sin que se muevan los codos.',
  'kickback': 'Torso inclinado y codo pegado al cuerpo. Extiende el antebrazo hacia atrás y vuelve.',
  'skull': 'Tumbado, baja la barra hacia la frente doblando solo los codos y extiende de nuevo.',
  'row': 'Torso inclinado con la espalda recta. Tira de la barra o mancuerna hacia el abdomen juntando las escápulas y baja controlado.',
  'rowSeated': 'Sentado con la espalda recta, tira del agarre hacia el abdomen llevando los codos atrás y vuelve despacio.',
  'pulldown': 'Tira de la barra hacia la parte alta del pecho llevando los codos abajo y atrás, sin balancear el torso.',
  'pullup': 'Cuelga con los brazos extendidos y sube hasta pasar la barbilla de la barra. Baja controlado hasta estirar del todo.',
  'invRow': 'Cuerpo recto bajo la barra. Tira del pecho hacia la barra juntando escápulas y baja despacio.',
  'straightArm': 'Con los brazos casi rectos, lleva la polea desde arriba hasta los muslos usando los dorsales.',
  'crunch': 'Tumbado con rodillas flexionadas, eleva hombros del suelo contrayendo el abdomen, sin tirar del cuello.',
  'situp': 'Sube el torso hasta sentarte controlando con el abdomen y baja despacio.',
  'legRaise': 'Tumbado, eleva las piernas rectas hasta la vertical y baja sin que se arquee la espalda.',
  'hangLegRaise': 'Colgado de la barra, eleva las piernas o rodillas hasta la altura de la cadera sin balancearte.',
  'plank': 'Antebrazos y puntas de pies en el suelo, cuerpo en línea recta. Aprieta abdomen y glúteos sin dejar caer la cadera.',
  'sidePlank': 'De lado sobre el antebrazo, eleva la cadera para formar una línea recta y mantén.',
  'twist': 'Sentado con el tronco inclinado atrás y los pies elevados, gira el torso de lado a lado.',
  'climber': 'En posición de plancha alta, lleva las rodillas al pecho alternando a buen ritmo con la cadera baja.',
  'deadBug': 'Tumbado con brazos y rodillas a 90°, extiende brazo y pierna contrarios sin despegar la zona lumbar.',
  'birdDog': 'A cuatro apoyos, extiende a la vez un brazo y la pierna contraria manteniendo la espalda plana.',
  'hollow': 'Tumbado, eleva hombros y piernas del suelo con la zona lumbar pegada al suelo y mantén.',
  'vup': 'Tumbado, eleva a la vez tronco y piernas rectas para tocar las puntas de los pies y vuelve.',
  'wheel': 'De rodillas, desliza la rueda hacia delante extendiendo el cuerpo sin arquear la espalda y vuelve contrayendo el abdomen.',
  'woodchop': 'Gira el tronco llevando el agarre en diagonal desde arriba hacia abajo, con los brazos casi rectos.',
  'pallof': 'De pie y de lado a la polea, sostén las manos al frente sin dejar que el cable te gire el tronco.',
  'sideBend': 'Con una pesa en una mano, inclínate de lado y vuelve a la vertical usando los oblicuos.',
  'run': 'Zancada natural, tronco ligeramente inclinado y brazos relajados a 90°. Aterriza bajo tu centro de gravedad.',
  'walk': 'Paso firme y regular, brazos balanceándose y espalda recta. Más rápido para más intensidad.',
  'bike': 'Espalda recta, cadencia constante y pedalada completa. Ajusta el sillín para que la rodilla quede casi extendida abajo.',
  'swim': 'Cuerpo alineado en el agua, brazadas largas alternas y patada continua desde la cadera.',
  'rowMachine': 'Empuja con las piernas, luego inclina el tronco atrás y termina tirando con los brazos. Vuelve en el orden inverso.',
  'rope': 'Saltos pequeños sobre las puntas de los pies, muñecas giran la cuerda y codos pegados al cuerpo.',
  'jack': 'Salta abriendo piernas y brazos por encima de la cabeza y vuelve a juntar.',
  'burpee': 'Agáchate, lleva los pies atrás a plancha, flexión opcional, vuelve de un salto y salta con los brazos arriba.',
  'boxJump': 'Flexiona y salta con ambos pies sobre el cajón, aterriza suave con las rodillas flexionadas y baja con control.',
  'battleRope': 'Con las rodillas flexionadas, mueve las cuerdas arriba y abajo con fuerza y ritmo constante.',
  'punch': 'Guardia alta, gira cadera y hombro al lanzar el golpe y vuelve rápido a la guardia.',
  'downDog': 'Cadera alta formando una V invertida, talones hacia el suelo y brazos y espalda largos.',
  'warrior': 'Piernas abiertas, rodilla delantera sobre el tobillo y brazos extendidos a la altura de los hombros.',
  'sunSalute': 'Estira los brazos arriba, baja con la espalda larga hasta la flexión hacia delante y vuelve a subir.',
  'tree': 'Apoya un pie en el muslo de la pierna de apoyo, junta las manos sobre la cabeza y mantén el equilibrio.',
  'child': 'Sentado sobre los talones, estira los brazos al frente y apoya la frente en el suelo respirando profundo.',
  'cobra': 'Boca abajo, apoya las manos y eleva el pecho estirando la columna sin forzar la zona lumbar.',
  'catCow': 'A cuatro apoyos, alterna arquear la espalda hacia arriba (gato) y hundirla (vaca) con la respiración.',
  'hamStretch': 'Sentado con las piernas estiradas, inclínate desde la cadera hacia los pies con la espalda larga.',
  'quadStretch': 'De pie, lleva el talón hacia el glúteo sujetando el pie y mantén las rodillas juntas.',
  'chestStretch': 'Entrelaza las manos detrás de la espalda, estira los brazos y abre el pecho.',
  'hipStretch': 'En zancada baja con la rodilla trasera apoyada, empuja la cadera hacia delante para estirar el flexor de la cadera.',
  'getup': 'Desde tumbado con la pesa en alto, levántate por fases (codo, mano, cadera, rodilla) hasta ponerte de pie y vuelve.',
  'farmer': 'Camina con una pesa en cada mano, hombros atrás, abdomen firme y pasos cortos.',
  'sled': 'Inclinado hacia delante con los brazos extendidos, empuja el trineo con zancadas potentes.',
  'neckFlex': 'Con la mano en la frente, empuja la cabeza contra la mano sin mover el cuello (isométrico) y mantén unos segundos. Mejor sin dolor ni mareo.',
  'neckExt': 'Con las manos detrás de la cabeza, empuja hacia atrás contra la resistencia sin mover el cuello y mantén.',
  'toeRaise': 'Apoya la espalda en la pared con los talones separados y eleva las puntas de los pies; baja despacio. Trabaja la parte delantera de la espinilla.',
  'kneeRaise': 'De pie, sube una rodilla hasta la altura de la cadera con el tronco erguido y baja controlando; alterna.',
  'pushPlus': 'En posición de flexión, tras bajar y subir, empuja un poco más el suelo separando las escápulas (espalda alta redondeada). Trabaja el serrato.',
  'bearCrawl': 'Apoyado en manos y pies con las rodillas flotando a pocos centímetros del suelo, avanza moviendo mano y pie contrarios.',
  'inchworm': 'De pie, inclínate, camina con las manos hasta la plancha, haz una pausa y vuelve caminando con las manos hasta ponerte de pie.',
  'jumpLunge': 'Desde una zancada, salta y cambia de pierna en el aire, aterrizando suave en la zancada contraria.',
  'skater': 'Salta lateralmente de una pierna a la otra como un patinador, aterrizando con la rodilla flexionada y el tronco ligeramente inclinado.',
  'cossack': 'Con las piernas muy abiertas, flexiona una rodilla bajando la cadera hacia ese lado mientras la otra pierna queda estirada; alterna.',
  'boat': 'Sentado, inclina el tronco atrás y eleva las piernas formando una V con los brazos al frente; mantén la espalda larga.',
  'happyBaby': 'Tumbado boca arriba, lleva las rodillas hacia las axilas y agarra los pies por fuera; deja caer la cadera y respira.',
  'plow': 'Tumbado boca arriba, eleva las piernas por encima de la cabeza hasta apoyar los pies en el suelo detrás de ti. Hazlo despacio y sin forzar el cuello.',
  'armCircle': 'Con los brazos extendidos, haz círculos amplios hacia delante y luego hacia atrás para movilizar el hombro.',
  'deadHang': 'Cuélgate de la barra con los brazos estirados y los hombros activos; mantén el tiempo que puedas. Trabaja agarre y estira la espalda.',
  'scapPull': 'Colgado de la barra con los brazos rectos, baja y junta las escápulas elevando el cuerpo unos centímetros, sin doblar los codos.',
  'windmill': 'Con la pesa en alto, gira la cadera y baja el otro brazo hacia el pie con la mirada puesta en la pesa; vuelve a la vertical.',
};
