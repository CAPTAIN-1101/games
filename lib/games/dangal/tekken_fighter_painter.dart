import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_sprite.dart';

/// Supported Tekken-style articulated fighting moves.
enum DangalMove {
  none,
  jab,
  hook,
  uppercut,
  lowKick,
  roundhouse,
  flyingKick,
  special,
}

class _BodyPose {
  final Offset pelvis;
  final double torsoTilt; // radians, + = leaning forward (+X)
  final Offset shoulderF, elbowF, handF;
  final Offset shoulderB, elbowB, handB;
  final Offset hipF, kneeF, footF;
  final Offset hipB, kneeB, footB;
  final double headTilt;
  final bool fierce;
  final bool hurt;
  final bool smile;
  final bool frontArmOnTop;
  final bool frontLegOnTop;
  final bool glowHands;

  const _BodyPose({
    required this.pelvis,
    required this.torsoTilt,
    required this.shoulderF,
    required this.elbowF,
    required this.handF,
    required this.shoulderB,
    required this.elbowB,
    required this.handB,
    required this.hipF,
    required this.kneeF,
    required this.footF,
    required this.hipB,
    required this.kneeB,
    required this.footB,
    this.headTilt = 0,
    this.fierce = false,
    this.hurt = false,
    this.smile = false,
    this.frontArmOnTop = true,
    this.frontLegOnTop = true,
    this.glowHands = false,
  });

  static _BodyPose lerp(_BodyPose a, _BodyPose b, double t) {
    final k = t.clamp(0.0, 1.0);
    double ld(double x, double y) => x + (y - x) * k;
    Offset lo(Offset x, Offset y) => Offset.lerp(x, y, k)!;
    return _BodyPose(
      pelvis: lo(a.pelvis, b.pelvis),
      torsoTilt: ld(a.torsoTilt, b.torsoTilt),
      shoulderF: lo(a.shoulderF, b.shoulderF),
      elbowF: lo(a.elbowF, b.elbowF),
      handF: lo(a.handF, b.handF),
      shoulderB: lo(a.shoulderB, b.shoulderB),
      elbowB: lo(a.elbowB, b.elbowB),
      handB: lo(a.handB, b.handB),
      hipF: lo(a.hipF, b.hipF),
      kneeF: lo(a.kneeF, b.kneeF),
      footF: lo(a.footF, b.footF),
      hipB: lo(a.hipB, b.hipB),
      kneeB: lo(a.kneeB, b.kneeB),
      footB: lo(a.footB, b.footB),
      headTilt: ld(a.headTilt, b.headTilt),
      fierce: k > 0.3 ? b.fierce : a.fierce,
      hurt: k > 0.3 ? b.hurt : a.hurt,
      smile: k > 0.3 ? b.smile : a.smile,
      frontArmOnTop: k > 0.4 ? b.frontArmOnTop : a.frontArmOnTop,
      frontLegOnTop: k > 0.4 ? b.frontLegOnTop : a.frontLegOnTop,
      glowHands: k > 0.3 ? b.glowHands : a.glowHands,
    );
  }
}

/// Computes a smooth, anatomically clear human martial-arts pose
/// where [footCenter] sits at (0, 0), +X is facing direction, and -Y is up.
_BodyPose _poseFor({
  required DangalMove move,
  required double moveProgress,
  required bool moving,
  required bool blocking,
  required bool airborne,
  required bool hurt,
  required bool won,
  required double t,
}) {
  // Base fighting guard stance (boxer rhythm — knees bent, fists guarding chin)
  final bob = math.sin(t * 5.2) * 2.2;
  final sway = math.sin(t * 2.6) * 1.6;
  final guard = _BodyPose(
    pelvis: Offset(sway, -40 + bob),
    torsoTilt: 0.12,
    shoulderF: Offset(7 + sway, -68 + bob),
    elbowF: Offset(18 + sway, -56 + bob),
    handF: Offset(24 + sway, -70 + bob),
    shoulderB: Offset(-7 + sway, -68 + bob),
    elbowB: Offset(-4 + sway, -54 + bob),
    handB: Offset(11 + sway, -69 + bob),
    hipF: Offset(6 + sway, -40 + bob),
    kneeF: const Offset(15, -21),
    footF: const Offset(13, 0),
    hipB: Offset(-6 + sway, -40 + bob),
    kneeB: const Offset(-10, -21),
    footB: const Offset(-16, 0),
    fierce: true,
  );

  // Victory celebration
  if (won) {
    final hop = math.sin(t * 7.0).abs() * 8;
    return _BodyPose(
      pelvis: Offset(0, -42 - hop),
      torsoTilt: -0.04,
      shoulderF: Offset(8, -70 - hop),
      elbowF: Offset(14, -84 - hop),
      handF: Offset(16, -104 - hop),
      shoulderB: Offset(-8, -70 - hop),
      elbowB: Offset(-18, -56 - hop),
      handB: Offset(-14, -44 - hop),
      hipF: Offset(6, -42 - hop),
      kneeF: Offset(10, -21 - hop * 0.6),
      footF: Offset(12, -hop * 0.3),
      hipB: Offset(-6, -42 - hop),
      kneeB: Offset(-10, -21 - hop * 0.6),
      footB: Offset(-12, -hop * 0.3),
      smile: true,
    );
  }

  // Hit stagger / recoil
  if (hurt) {
    final vib = math.sin(t * 48) * 2.5;
    return _BodyPose(
      pelvis: Offset(-8 + vib, -39),
      torsoTilt: -0.34,
      shoulderF: Offset(-14 + vib, -64),
      elbowF: Offset(-2 + vib, -50),
      handF: Offset(10 + vib, -58),
      shoulderB: Offset(-24 + vib, -63),
      elbowB: Offset(-30 + vib, -48),
      handB: Offset(-22 + vib, -38),
      hipF: Offset(-5 + vib, -39),
      kneeF: const Offset(10, -21),
      footF: const Offset(12, 0),
      hipB: Offset(-13 + vib, -39),
      kneeB: const Offset(-18, -20),
      footB: const Offset(-20, 0),
      headTilt: -0.28,
      hurt: true,
    );
  }

  // Tight high guard block
  if (blocking) {
    return const _BodyPose(
      pelvis: Offset(-4, -36),
      torsoTilt: 0.08,
      shoulderF: Offset(4, -63),
      elbowF: Offset(18, -56),
      handF: Offset(16, -77),
      shoulderB: Offset(-6, -63),
      elbowB: Offset(12, -59),
      handB: Offset(12, -79),
      hipF: Offset(3, -36),
      kneeF: Offset(13, -18),
      footF: Offset(12, 0),
      hipB: Offset(-9, -36),
      kneeB: Offset(-14, -18),
      footB: Offset(-18, 0),
      fierce: true,
    );
  }

  // Active Tekken-style martial arts moves (smooth anticipation -> snap -> recovery)
  if (move != DangalMove.none) {
    final p = moveProgress.clamp(0.0, 1.0);
    // Quick snap curve: 0..0.22 windup, 0.22..0.52 peak strike, 0.52..1.0 recover
    double k;
    if (p < 0.22) {
      k = p / 0.22;
    } else if (p < 0.54) {
      k = 1.0;
    } else {
      k = 1.0 - (p - 0.54) / 0.46;
    }

    switch (move) {
      case DangalMove.jab:
        // Front straight punch! Back foot planted, rear hand guards chin.
        final peak = _BodyPose(
          pelvis: const Offset(6, -39),
          torsoTilt: 0.22,
          shoulderF: const Offset(13, -67),
          elbowF: const Offset(31, -67),
          handF: const Offset(50, -67),
          shoulderB: const Offset(-4, -66),
          elbowB: const Offset(-4, -52),
          handB: const Offset(10, -68),
          hipF: const Offset(10, -39),
          kneeF: const Offset(20, -20),
          footF: const Offset(18, 0),
          hipB: const Offset(-2, -39),
          kneeB: const Offset(-12, -20),
          footB: const Offset(-22, 0),
          fierce: true,
        );
        return _BodyPose.lerp(guard, peak, k);

      case DangalMove.hook:
        // Heavy rear cross hook whipping across! Front fist protects ribs.
        final peak = _BodyPose(
          pelvis: const Offset(9, -38),
          torsoTilt: 0.30,
          shoulderB: const Offset(14, -65),
          elbowB: const Offset(30, -58),
          handB: const Offset(52, -64),
          shoulderF: const Offset(-4, -65),
          elbowF: const Offset(-12, -52),
          handF: const Offset(2, -60),
          hipF: const Offset(13, -38),
          kneeF: const Offset(23, -19),
          footF: const Offset(21, 0),
          hipB: const Offset(-1, -38),
          kneeB: const Offset(-14, -19),
          footB: const Offset(-25, 0),
          fierce: true,
          frontArmOnTop: false,
        );
        return _BodyPose.lerp(guard, peak, k);

      case DangalMove.uppercut:
        // Crouch windup -> Explosive rising Dragon Uppercut!
        final crouch = _BodyPose(
          pelvis: const Offset(2, -30),
          torsoTilt: 0.24,
          shoulderF: const Offset(8, -56),
          elbowF: const Offset(8, -36),
          handF: const Offset(18, -32),
          shoulderB: const Offset(-6, -56),
          elbowB: const Offset(-10, -44),
          handB: const Offset(2, -54),
          hipF: const Offset(6, -30),
          kneeF: const Offset(18, -16),
          footF: const Offset(16, 0),
          hipB: const Offset(-6, -30),
          kneeB: const Offset(-12, -16),
          footB: const Offset(-18, 0),
          fierce: true,
        );
        final rise = _BodyPose(
          pelvis: const Offset(10, -48),
          torsoTilt: -0.06,
          shoulderF: const Offset(10, -78),
          elbowF: const Offset(20, -90),
          handF: const Offset(24, -110),
          shoulderB: const Offset(-6, -74),
          elbowB: const Offset(-16, -60),
          handB: const Offset(-6, -52),
          hipF: const Offset(11, -48),
          kneeF: const Offset(18, -26),
          footF: const Offset(14, -4),
          hipB: const Offset(1, -48),
          kneeB: const Offset(-10, -24),
          footB: const Offset(-18, 0),
          fierce: true,
          headTilt: -0.15,
        );
        if (p < 0.22) return _BodyPose.lerp(guard, crouch, p / 0.22);
        if (p < 0.56) return _BodyPose.lerp(crouch, rise, ((p - 0.22) / 0.16).clamp(0.0, 1.0));
        return _BodyPose.lerp(rise, guard, (p - 0.56) / 0.44);

      case DangalMove.lowKick:
        // Deep low leg sweep! Hands balance near floor, front leg whips flat along mat!
        final peak = _BodyPose(
          pelvis: const Offset(4, -22),
          torsoTilt: -0.20,
          shoulderF: const Offset(0, -48),
          elbowF: const Offset(-10, -26),
          handF: const Offset(-16, -8),
          shoulderB: const Offset(-12, -46),
          elbowB: const Offset(-20, -26),
          handB: const Offset(-26, -12),
          hipF: const Offset(9, -22),
          kneeF: const Offset(31, -13),
          footF: const Offset(54, -7),
          hipB: const Offset(-2, -22),
          kneeB: const Offset(-6, -11),
          footB: const Offset(-10, 0),
          fierce: true,
        );
        return _BodyPose.lerp(guard, peak, k);

      case DangalMove.roundhouse:
        // Standing leg planted, torso leans back for balance, high snapping roundhouse kick!
        final peak = _BodyPose(
          pelvis: const Offset(2, -40),
          torsoTilt: -0.34,
          shoulderF: const Offset(-6, -67),
          elbowF: const Offset(8, -56),
          handF: const Offset(16, -68),
          shoulderB: const Offset(-18, -65),
          elbowB: const Offset(-26, -52),
          handB: const Offset(-14, -56),
          hipF: const Offset(8, -40),
          kneeF: const Offset(31, -55),
          footF: const Offset(54, -70),
          hipB: const Offset(-3, -40),
          kneeB: const Offset(-5, -20),
          footB: const Offset(-8, 0),
          fierce: true,
          headTilt: 0.14,
        );
        return _BodyPose.lerp(guard, peak, k);

      case DangalMove.flyingKick:
        // Airborne flying kick! Back knee tucked, front leg kicked straight forward.
        final peak = _BodyPose(
          pelvis: const Offset(2, -44),
          torsoTilt: -0.30,
          shoulderF: const Offset(-4, -70),
          elbowF: const Offset(10, -58),
          handF: const Offset(18, -66),
          shoulderB: const Offset(-16, -68),
          elbowB: const Offset(-28, -58),
          handB: const Offset(-30, -48),
          hipF: const Offset(8, -44),
          kneeF: const Offset(30, -39),
          footF: const Offset(54, -34),
          hipB: const Offset(-5, -44),
          kneeB: const Offset(-16, -28),
          footB: const Offset(-24, -40),
          fierce: true,
        );
        return _BodyPose.lerp(guard, peak, k);

      case DangalMove.special:
        // Two-handed energy palm push (Kamehameha / Rage wave stance!)
        final charge = _BodyPose(
          pelvis: const Offset(-8, -36),
          torsoTilt: -0.06,
          shoulderF: const Offset(-2, -62),
          elbowF: const Offset(-14, -48),
          handF: const Offset(-6, -42),
          shoulderB: const Offset(-12, -62),
          elbowB: const Offset(-22, -48),
          handB: const Offset(-12, -44),
          hipF: const Offset(-1, -36),
          kneeF: const Offset(12, -18),
          footF: const Offset(14, 0),
          hipB: const Offset(-15, -36),
          kneeB: const Offset(-20, -18),
          footB: const Offset(-24, 0),
          fierce: true,
          glowHands: true,
        );
        final push = _BodyPose(
          pelvis: const Offset(10, -38),
          torsoTilt: 0.28,
          shoulderF: const Offset(16, -64),
          elbowF: const Offset(34, -61),
          handF: const Offset(48, -60),
          shoulderB: const Offset(8, -64),
          elbowB: const Offset(28, -63),
          handB: const Offset(44, -62),
          hipF: const Offset(12, -38),
          kneeF: const Offset(24, -19),
          footF: const Offset(22, 0),
          hipB: const Offset(-2, -38),
          kneeB: const Offset(-14, -19),
          footB: const Offset(-24, 0),
          fierce: true,
          glowHands: true,
        );
        if (p < 0.34) return _BodyPose.lerp(guard, charge, p / 0.34);
        if (p < 0.72) return _BodyPose.lerp(charge, push, ((p - 0.34) / 0.14).clamp(0.0, 1.0));
        return _BodyPose.lerp(push, guard, (p - 0.72) / 0.28);

      case DangalMove.none:
        break;
    }
  }

  // Airborne jump tuck
  if (airborne) {
    return const _BodyPose(
      pelvis: Offset(0, -44),
      torsoTilt: 0.14,
      shoulderF: Offset(6, -70),
      elbowF: Offset(16, -60),
      handF: Offset(22, -74),
      shoulderB: Offset(-6, -70),
      elbowB: Offset(-12, -56),
      handB: Offset(4, -68),
      hipF: Offset(6, -44),
      kneeF: Offset(18, -32),
      footF: Offset(8, -16),
      hipB: Offset(-6, -44),
      kneeB: Offset(-4, -30),
      footB: Offset(-18, -18),
      fierce: true,
    );
  }

  // Athletic fighting footstep walk/stride
  if (moving) {
    final s = math.sin(t * 13.0);
    final lift = math.cos(t * 13.0).abs();
    return _BodyPose(
      pelvis: Offset(0, -39 - lift * 3.0),
      torsoTilt: 0.18,
      shoulderF: Offset(8, -67 - lift * 3.0),
      elbowF: Offset(18 + s * 4, -55 - lift * 3.0),
      handF: Offset(24 + s * 6, -69 - lift * 3.0),
      shoulderB: Offset(-6, -67 - lift * 3.0),
      elbowB: Offset(-4 - s * 4, -54 - lift * 3.0),
      handB: Offset(10 - s * 6, -69 - lift * 3.0),
      hipF: Offset(6, -39 - lift * 3.0),
      kneeF: Offset(12 + s * 14, -20 - math.max(0.0, s) * 6),
      footF: Offset(8 + s * 22, -math.max(0.0, s) * 9),
      hipB: Offset(-6, -39 - lift * 3.0),
      kneeB: Offset(-8 - s * 14, -20 - math.max(0.0, -s) * 6),
      footB: Offset(-12 - s * 22, -math.max(0.0, -s) * 9),
      fierce: true,
    );
  }

  return guard;
}

/// Paints a fully articulated, shaded, character-accurate human fighter
/// whose feet sit at `(footCenter.dx, footCenter.dy)`.
void paintTekkenHumanFighter({
  required Canvas canvas,
  required NetaCharacter ch,
  required Offset footCenter,
  required double height,
  required bool facingRight,
  required double t,
  DangalMove move = DangalMove.none,
  double moveProgress = 0,
  bool moving = false,
  bool blocking = false,
  bool airborne = false,
  bool hurt = false,
  bool won = false,
}) {
  // 1) Prefer real multi-pose full-body Pixar-3D fighting sprite frames
  //    (zero stick limbs, zero whole-body rolling!).
  final poseKey = hurt
      ? 'hit'
      : won
          ? 'uppercut'
          : switch (move) {
              DangalMove.jab || DangalMove.hook || DangalMove.special => 'punch',
              DangalMove.uppercut => 'uppercut',
              DangalMove.lowKick || DangalMove.roundhouse || DangalMove.flyingKick => 'kick',
              DangalMove.none => 'guard',
            };
  final frameImg = CharacterSpriteCache.fighterPose(ch, poseKey) ??
      CharacterSpriteCache.fighterPose(ch, 'guard');
  final hdFallback = CharacterSpriteCache.imageFor(
    ch,
    action: move != DangalMove.none || airborne || moving || won,
  );
  final img = frameImg ?? hdFallback;

  if (img != null) {
    final dir = facingRight ? 1.0 : -1.0;
    final p = moveProgress.clamp(0.0, 1.0);
    // Snappy fighting-game kinematics anchored squarely at feet (no cartwheeling!)
    double offX = 0;
    double offY = 0;
    double rot = 0;
    double sX = 1.0;
    double sY = 1.0;

    if (won) {
      offY = -math.sin(t * 6.8).abs() * height * 0.08;
    } else if (hurt) {
      final jit = math.sin(t * 48) * height * 0.015;
      offX = -dir * height * 0.08 + jit;
      rot = -0.08;
    } else if (move != DangalMove.none) {
      final snap = p < 0.22
          ? -p / 0.22 * 0.25
          : (p < 0.56 ? 1.0 : (1.0 - p) / 0.44);
      switch (move) {
        case DangalMove.jab:
        case DangalMove.hook:
          offX = dir * height * 0.14 * snap;
          sX = 1.0 + 0.04 * snap.clamp(0.0, 1.0);
        case DangalMove.uppercut:
          offX = dir * height * 0.10 * snap;
          offY = -height * 0.14 * snap.clamp(0.0, 1.0);
          sY = 1.0 + 0.05 * snap.clamp(0.0, 1.0);
        case DangalMove.lowKick:
          offX = dir * height * 0.12 * snap;
          offY = height * 0.05 * snap.clamp(0.0, 1.0);
          sY = 0.90;
          sX = 1.06;
        case DangalMove.roundhouse:
        case DangalMove.flyingKick:
          offX = dir * height * 0.15 * snap;
          offY = -height * 0.07 * snap.clamp(0.0, 1.0);
        case DangalMove.special:
          offX = dir * height * 0.09 * snap;
          sX = 1.06;
          sY = 1.04;
        case DangalMove.none:
          break;
      }
    } else if (blocking) {
      offX = -dir * height * 0.03;
      sY = 0.95;
      sX = 1.04;
    } else if (moving) {
      final hop = math.cos(t * 14).abs();
      offY = -hop * height * 0.055;
      rot = math.sin(t * 14) * 0.05;
    } else {
      // Rhythmic boxer breathing guard bounce
      final breath = math.sin(t * 5.2);
      offY = breath * height * 0.015;
      sY = 1.0 + breath * 0.014;
      sX = 1.0 - breath * 0.010;
    }

    final aspect = img.width / img.height;
    final drawH = height * 1.06;
    final drawW = drawH * aspect;
    final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    final dst = Rect.fromLTWH(-drawW / 2, -drawH, drawW, drawH);

    canvas.save();
    canvas.translate(footCenter.dx + offX, footCenter.dy + offY);
    if (!facingRight) canvas.scale(-1, 1);
    canvas.rotate(rot);
    canvas.scale(sX, sY);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    if (hurt) {
      paint.colorFilter = ColorFilter.mode(
        const Color(0xFFFF6B4A).withValues(alpha: 0.25),
        BlendMode.srcATop,
      );
    }
    canvas.drawImageRect(img, src, dst, paint);

    // Sleek energy guard arc when blocking
    if (blocking) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(drawW * 0.28, -drawH * 0.56), width: drawW * 0.44, height: drawH * 0.68),
        -1.1,
        2.2,
        false,
        Paint()
          ..color = const Color(0xFF4CC9F0).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        Rect.fromCenter(center: Offset(drawW * 0.28, -drawH * 0.56), width: drawW * 0.44, height: drawH * 0.68),
        -1.0,
        2.0,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
    return;
  }

  // Fallback before sprites finish decoding
  final pose = _poseFor(
    move: move,
    moveProgress: moveProgress,
    moving: moving,
    blocking: blocking,
    airborne: airborne,
    hurt: hurt,
    won: won,
    t: t,
  );

  final u = height / 100.0;
  canvas.save();
  canvas.translate(footCenter.dx, footCenter.dy);
  if (!facingRight) canvas.scale(-1, 1);
  canvas.scale(u, u);

  final ink = Paint()
    ..color = const Color(0xFF171321)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final pantsColor = ch.id == 'thalaiva'
      ? const Color(0xFF28283A)
      : (ch.id == 'didi' ? const Color(0xFF166155) : const Color(0xFFF3EAD8));
  final shoeColor = const Color(0xFF3A2418);

  void drawTaperedLimb(Offset a, Offset b, double wA, double wB, Color col) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.1) return;
    final nx = -dy / len;
    final ny = dx / len;
    final p1 = Offset(a.dx + nx * wA / 2, a.dy + ny * wA / 2);
    final p2 = Offset(b.dx + nx * wB / 2, b.dy + ny * wB / 2);
    final p3 = Offset(b.dx - nx * wB / 2, b.dy - ny * wB / 2);
    final p4 = Offset(a.dx - nx * wA / 2, a.dy - ny * wA / 2);
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    final dark = Color.lerp(col, Colors.black, 0.24)!;
    final light = Color.lerp(col, Colors.white, 0.22)!;
    final bounds = Rect.fromPoints(a, b).inflate(math.max(wA, wB));
    final shade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, col, dark],
      ).createShader(bounds);

    // Outline
    canvas.drawPath(path, ink..strokeWidth = 2.4);
    canvas.drawCircle(a, wA / 2, ink..strokeWidth = 2.0);
    canvas.drawCircle(b, wB / 2, ink..strokeWidth = 2.0);
    // Shaded anatomical tapered volume + smooth joint caps
    canvas.drawPath(path, shade);
    canvas.drawCircle(a, wA / 2, shade);
    canvas.drawCircle(b, wB / 2, shade);
    // Soft highlight strip along upper edge
    canvas.drawLine(
      a + Offset(nx * wA * 0.2, ny * wA * 0.2),
      b + Offset(nx * wB * 0.2, ny * wB * 0.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.24)
        ..strokeWidth = math.max(1.2, wB * 0.28)
        ..strokeCap = StrokeCap.round,
    );
  }

  void drawShoe(Offset foot, bool back) {
    final c = back ? Color.lerp(shoeColor, Colors.black, 0.28)! : shoeColor;
    final sole = Color.lerp(c, Colors.black, 0.45)!;
    final rr = RRect.fromRectAndCorners(
      Rect.fromCenter(center: foot + const Offset(4.5, -3.0), width: 15.5, height: 7.2),
      topLeft: const Radius.circular(3.5),
      topRight: const Radius.circular(6.5),
      bottomLeft: const Radius.circular(2.5),
      bottomRight: const Radius.circular(3.0),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(c, Colors.white, 0.2)!, c, sole],
        ).createShader(rr.outerRect),
    );
    canvas.drawRRect(rr, ink..strokeWidth = 1.6);
    // Sole line
    canvas.drawLine(
      foot + const Offset(-2.5, -0.5),
      foot + const Offset(11.5, -0.5),
      Paint()..color = sole..strokeWidth = 1.6,
    );
  }

  void drawLeg(Offset hip, Offset knee, Offset foot, {required bool back}) {
    final col = back ? Color.lerp(pantsColor, Colors.black, 0.16)! : pantsColor;
    drawTaperedLimb(hip, knee, 13.0, 10.6, col);
    drawTaperedLimb(knee, foot, 10.4, 7.6, col);
    drawShoe(foot, back);
  }

  void drawFist(Offset hand, bool glow, bool back) {
    if (glow) {
      canvas.drawCircle(
        hand,
        13,
        Paint()
          ..shader = RadialGradient(
            colors: [AppColors.accent.withValues(alpha: 0.72), Colors.transparent],
          ).createShader(Rect.fromCircle(center: hand, radius: 13)),
      );
    }
    final skinCol = back ? Color.lerp(ch.skin, Colors.black, 0.14)! : ch.skin;
    final rr = RRect.fromRectAndRadius(
      Rect.fromCenter(center: hand, width: 11.4, height: 10.0),
      const Radius.circular(4.2),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          colors: [Color.lerp(skinCol, Colors.white, 0.22)!, skinCol, Color.lerp(skinCol, Colors.black, 0.22)!],
        ).createShader(rr.outerRect),
    );
    canvas.drawRRect(rr, ink..strokeWidth = 1.6);
    // Curled finger crease lines for realistic fist silhouette
    final crease = Paint()
      ..color = Color.lerp(skinCol, Colors.black, 0.35)!
      ..strokeWidth = 1.1;
    canvas.drawLine(hand + const Offset(1.0, -3.5), hand + const Offset(1.0, 3.5), crease);
    canvas.drawLine(hand + const Offset(3.4, -2.8), hand + const Offset(3.4, 2.8), crease);
  }

  void drawArm(Offset shoulder, Offset elbow, Offset hand, {required bool back}) {
    final sleeveColor = ch.id == 'pradhan'
        ? const Color(0xFFF3EAD8)
        : (ch.id == 'harul' ? Colors.white : ch.primary);
    final sleeve = back ? Color.lerp(sleeveColor, Colors.black, 0.16)! : sleeveColor;
    final armSkin = back ? Color.lerp(ch.skin, Colors.black, 0.14)! : ch.skin;
    drawTaperedLimb(shoulder, elbow, 11.2, 9.2, sleeve);
    // Three-quarter folded kurta sleeve ending slightly past elbow
    final midForearm = Offset.lerp(elbow, hand, 0.34)!;
    drawTaperedLimb(elbow, midForearm, 9.2, 8.6, sleeve);
    drawTaperedLimb(midForearm, hand, 7.6, 6.2, armSkin);
    drawFist(hand, pose.glowHands, back);
  }

  // Flowing scarf / pallu behind body
  if (ch.accessory == Accessory.scarf || ch.id == 'didi') {
    final wave = math.sin(t * 7.5) * 4;
    final p = Path()
      ..moveTo(pose.shoulderB.dx, pose.shoulderB.dy)
      ..quadraticBezierTo(pose.shoulderB.dx - 18, pose.shoulderB.dy + 14 + wave,
          pose.shoulderB.dx - 24, pose.shoulderB.dy + 34 + wave)
      ..lineTo(pose.shoulderB.dx - 12, pose.shoulderB.dy + 32 + wave * 0.5)
      ..quadraticBezierTo(pose.shoulderB.dx - 8, pose.shoulderB.dy + 12,
          pose.shoulderB.dx + 4, pose.shoulderB.dy + 4)
      ..close();
    final clothCol = ch.id == 'didi' ? const Color(0xFF47B8A5) : ch.accent;
    canvas.drawPath(p, Paint()..color = clothCol);
    canvas.drawPath(p, ink..strokeWidth = 1.8);
  }

  // ---- Back arm ----
  if (pose.frontArmOnTop) {
    drawArm(pose.shoulderB, pose.elbowB, pose.handB, back: true);
  } else {
    drawArm(pose.shoulderF, pose.elbowF, pose.handF, back: true);
  }

  // ---- Back leg ----
  if (pose.frontLegOnTop) {
    drawLeg(pose.hipB, pose.kneeB, pose.footB, back: true);
  } else {
    drawLeg(pose.hipF, pose.kneeF, pose.footF, back: true);
  }

  // ---- Shaded Torso / Kurta / Nehru Jacket / Saree ----
  final shMid = (pose.shoulderF + pose.shoulderB) / 2;
  final pelvis = pose.pelvis;
  final torsoVec = shMid - pelvis;
  final torsoAngle = math.atan2(torsoVec.dx, -torsoVec.dy);
  canvas.save();
  canvas.translate(pelvis.dx, pelvis.dy);
  canvas.rotate(torsoAngle);
  // Subtle neck connecting collar seamlessly into the HD head
  canvas.drawRect(
    const Rect.fromLTWH(-5, -39, 10, 12),
    Paint()..color = Color.lerp(ch.skin, Colors.black, 0.12)!,
  );
  final torsoPath = Path()
    ..moveTo(-14, -30)
    ..quadraticBezierTo(0, -35, 14, -30)
    ..lineTo(16.5, 10)
    ..quadraticBezierTo(0, 14, -16.5, 10)
    ..close();
  final baseKurta = ch.id == 'pradhan'
      ? const Color(0xFF7B1E2B)
      : (ch.id == 'harul' ? const Color(0xFF1D4E89) : ch.primary);
  canvas.drawPath(
    torsoPath,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color.lerp(baseKurta, Colors.black, 0.24)!,
          Color.lerp(baseKurta, Colors.white, 0.18)!,
          baseKurta,
          Color.lerp(baseKurta, Colors.black, 0.18)!,
        ],
      ).createShader(const Rect.fromLTWH(-17, -34, 34, 48)),
  );
  if (ch.id == 'pradhan' || ch.id == 'harul') {
    // Inner cream/white kurta under Nehru jacket + gold/dark buttons
    canvas.drawRect(
      const Rect.fromLTWH(-3, -31, 10, 41),
      Paint()..color = ch.id == 'pradhan' ? const Color(0xFFF3EAD8) : Colors.white,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(-5.5, -22 + i * 8.0),
        1.6,
        Paint()..color = ch.id == 'pradhan' ? const Color(0xFFD4A03D) : const Color(0xFF222B3A),
      );
    }
  } else if (ch.id == 'didi') {
    // Diagonal white-bordered saree pallu sash
    canvas.drawLine(
      const Offset(-14, -29),
      const Offset(14, 9),
      Paint()..color = const Color(0xFFE6F4F1)..strokeWidth = 6.5,
    );
  } else if (ch.id == 'thalaiva') {
    // Golden shirt V-front & chain
    final vFront = Path()
      ..moveTo(-4, -31)
      ..lineTo(8, -31)
      ..lineTo(4, -5)
      ..close();
    canvas.drawPath(vFront, Paint()..color = const Color(0xFFD4A03D));
  } else {
    // Kurta placket + buttons + pocket accent
    canvas.drawLine(
      const Offset(2, -29),
      const Offset(2, -6),
      Paint()..color = Colors.white.withValues(alpha: 0.55)..strokeWidth = 2.4,
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(2, -22 + i * 6.5), 1.3, Paint()..color = ch.accent);
    }
  }
  // Bottom kurta hem highlight
  canvas.drawLine(
    const Offset(-15, 9),
    const Offset(15, 9),
    Paint()..color = ch.accent.withValues(alpha: 0.85)..strokeWidth = 2.4..strokeCap = StrokeCap.round,
  );
  canvas.drawPath(torsoPath, ink..strokeWidth = 2.2);
  canvas.restore();

  // ---- Real HD Pixar-3D Head (falls back to vector head until decoded) ----
  final headCenter = shMid + Offset(math.sin(torsoAngle) * 18, -math.cos(torsoAngle) * 18);
  canvas.save();
  canvas.translate(headCenter.dx, headCenter.dy);
  canvas.rotate(pose.headTilt + torsoAngle * 0.40);
  final headImg = CharacterSpriteCache.headFor(ch);
  if (headImg != null) {
    final aspect = headImg.width / headImg.height;
    const headH = 38.0;
    final headW = headH * aspect;
    final src = Rect.fromLTWH(0, 0, headImg.width.toDouble(), headImg.height.toDouble());
    final dst = Rect.fromCenter(center: const Offset(1, -2), width: headW, height: headH);
    final p = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    if (pose.hurt) {
      p.colorFilter = ColorFilter.mode(
        const Color(0xFFFF4D4D).withValues(alpha: 0.35),
        BlendMode.srcATop,
      );
    }
    canvas.drawImageRect(headImg, src, dst, p);
  } else {
    _drawHead(canvas, ch, pose, ink);
  }
  canvas.restore();

  // ---- Front leg ----
  if (pose.frontLegOnTop) {
    drawLeg(pose.hipF, pose.kneeF, pose.footF, back: false);
  } else {
    drawLeg(pose.hipB, pose.kneeB, pose.footB, back: false);
  }

  // ---- Front arm ----
  if (pose.frontArmOnTop) {
    drawArm(pose.shoulderF, pose.elbowF, pose.handF, back: false);
  } else {
    drawArm(pose.shoulderB, pose.elbowB, pose.handB, back: false);
  }

  // Guard energy shield arc right in front of forearms when blocking
  if (blocking) {
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(22, -62), width: 32, height: 64),
      -1.15,
      2.3,
      false,
      Paint()
        ..color = const Color(0xFF4CC9F0).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(22, -62), width: 32, height: 64),
      -1.0,
      2.0,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  canvas.restore();
}

void _drawHead(Canvas canvas, NetaCharacter ch, _BodyPose pose, Paint ink) {
  const r = 13.5;
  // Ear
  canvas.drawCircle(const Offset(-r + 1, 1), 3.4, Paint()..color = ch.skin);
  canvas.drawCircle(const Offset(-r + 1, 1), 3.4, ink..strokeWidth = 1.6);
  // Head circle with 3D radial highlight
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.25, -0.3),
        radius: 0.9,
        colors: [Color.lerp(ch.skin, Colors.white, 0.2)!, ch.skin, Color.lerp(ch.skin, Colors.black, 0.16)!],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  canvas.drawCircle(Offset.zero, r, ink..strokeWidth = 2.2);

  // Hair / Beard by archetype
  final hairCol = (ch.id == 'pradhan' || ch.id == 'anna')
      ? const Color(0xFFEAE6DF)
      : const Color(0xFF2B1F18);
  if (ch.accessory != Accessory.pagri && ch.accessory != Accessory.cap && ch.id != 'jhaadu' && ch.id != 'anna') {
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, -1), radius: r),
      math.pi * 1.0,
      math.pi * 0.96,
      false,
      Paint()
        ..color = hairCol
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );
  }
  if (ch.id == 'jogi' || ch.id == 'mota' || ch.id == 'pradhan') {
    // Full beard
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(2, 3), width: 22, height: 18),
      0.08 * math.pi,
      0.86 * math.pi,
      true,
      Paint()..color = hairCol.withValues(alpha: 0.95),
    );
  } else if (ch.id == 'anna' || ch.id == 'jhaadu') {
    // Classic mustache
    canvas.drawLine(const Offset(0, 4.5), const Offset(9, 5.2),
        Paint()..color = hairCol..strokeWidth = 3.0..strokeCap = StrokeCap.round);
  }

  // Face expressions (looking forward +X)
  if (pose.hurt) {
    final xPaint = Paint()..color = Colors.black87..strokeWidth = 2.0..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(2, -4), const Offset(7, 1), xPaint);
    canvas.drawLine(const Offset(7, -4), const Offset(2, 1), xPaint);
    canvas.drawCircle(const Offset(5, 7), 2.8, Paint()..color = const Color(0xFF7A2E2E));
  } else {
    canvas.drawCircle(const Offset(5.2, -1.5), 2.5, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(6.1, -1.5), 1.4, Paint()..color = const Color(0xFF1F1612));
    // Fierce fighting brow
    canvas.drawLine(
      const Offset(1.5, -5.8),
      Offset(8.8, pose.fierce ? -4.2 : -6.0),
      Paint()..color = hairCol..strokeWidth = 2.0..strokeCap = StrokeCap.round,
    );
    if (pose.smile) {
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(5, 4.5), width: 9, height: 6),
        0,
        math.pi,
        true,
        Paint()..color = Colors.white,
      );
    } else if (pose.fierce) {
      // Determined shout mouth
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(5, 6), width: 7, height: 3.4), const Radius.circular(1.5)),
        Paint()..color = const Color(0xFF6E2720),
      );
    }
  }

  // Signature Accessories
  switch (ch.accessory) {
    case Accessory.pagri:
      for (var i = 0; i < 3; i++) {
        canvas.drawArc(
          Rect.fromCenter(center: Offset(0, -4 - i * 3.4), width: r * 2 + 8 - i * 3, height: 17 - i * 2),
          math.pi * 0.96,
          math.pi * 1.08,
          false,
          Paint()
            ..color = i.isEven ? ch.accent : ch.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.4
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawCircle(const Offset(0, -r - 6), 3.8, Paint()..color = ch.primary);
    case Accessory.cap:
      canvas.drawArc(Rect.fromCircle(center: const Offset(0, -2), radius: r + 1), math.pi, math.pi, true,
          Paint()..color = ch.primary);
      canvas.drawOval(Rect.fromCenter(center: const Offset(10, -5), width: 18, height: 5),
          Paint()..color = Colors.white);
    case Accessory.specs:
      canvas.drawCircle(const Offset(5.5, -1.5), 4.6,
          Paint()..color = const Color(0xFF2B2B2B)..style = PaintingStyle.stroke..strokeWidth = 1.7);
      canvas.drawLine(const Offset(1.0, -2.0), const Offset(-10, -2.5),
          Paint()..color = const Color(0xFF2B2B2B)..strokeWidth = 1.5);
    case Accessory.starGlasses:
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(6, -1.5), width: 12, height: 7), const Radius.circular(3)),
        Paint()..color = const Color(0xFF171321),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(6, -1.5), width: 12, height: 7), const Radius.circular(3)),
        Paint()..color = ch.accent..style = PaintingStyle.stroke..strokeWidth = 1.6,
      );
    case Accessory.bun:
      canvas.drawCircle(const Offset(-10, -r + 2), 5.6, Paint()..color = const Color(0xFF2B1F18));
      canvas.drawCircle(const Offset(-10, -r + 2), 2.2, Paint()..color = Colors.white);
      canvas.drawCircle(const Offset(9.5, -5.0), 1.8, Paint()..color = const Color(0xFFD7263D)); // bindi
    case Accessory.sunglasses:
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(6, -1.5), width: 11, height: 6.5), const Radius.circular(2.5)),
        Paint()..color = const Color(0xFF171321),
      );
    case Accessory.jhaadu:
    case Accessory.scarf:
      break;
  }
  if (ch.id == 'jhaadu' || ch.id == 'anna') {
    // White Gandhi topi
    final topi = Path()
      ..moveTo(-12, -5)
      ..lineTo(-10, -16)
      ..lineTo(10, -16)
      ..lineTo(12, -5)
      ..close();
    canvas.drawPath(topi, Paint()..color = Colors.white);
    canvas.drawPath(topi, ink..strokeWidth = 1.8);
  }
}
