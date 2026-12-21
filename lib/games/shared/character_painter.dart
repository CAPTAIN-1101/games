import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:neta_khel/data/characters.dart';

import 'character_sprite.dart';

enum NetaPose {
  idle,
  run,
  jump,
  duck,
  punch,
  kick,
  block,
  hit,
  win,
  drive,
  fly,
  bat,
  pull
}

/// Paints a fictional satire "neta" into [rect]: the 3D-render-style sprite
/// when decoded, otherwise the procedural vector painter below.
/// [t] is animation phase in seconds (bob / limb swing).
void paintNeta(Canvas c, NetaCharacter ch, Rect rect,
    {NetaPose pose = NetaPose.idle, bool facingRight = true, double t = 0}) {
  if (paintCharacterSprite(c, ch, rect,
      pose: pose, facingRight: facingRight, t: t)) {
    return;
  }
  _paintNetaVector(c, ch, rect, pose: pose, facingRight: facingRight, t: t);
}

void _paintNetaVector(Canvas c, NetaCharacter ch, Rect rect,
    {NetaPose pose = NetaPose.idle, bool facingRight = true, double t = 0}) {
  final h = rect.height;
  final u = h / 100.0; // unit: figure is 100 units tall
  c.save();
  c.translate(rect.center.dx, rect.top);
  if (!facingRight) c.scale(-1, 1);
  c.scale(u, u);

  Paint fill(Color col) => Paint()..color = col;
  Paint limb(Color col, double w) => Paint()
    ..color = col
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  void line(Offset a, Offset b, Paint p) => c.drawLine(a, b, p);
  void circ(Offset o, double r, Color col) => c.drawCircle(o, r, fill(col));

  final swing = math.sin(t * 11);
  final bob = switch (pose) {
    NetaPose.run => -math.cos(t * 22).abs() * 3,
    NetaPose.win => -math.sin(t * 6).abs() * 7,
    NetaPose.fly => math.sin(t * 4) * 3,
    NetaPose.idle => math.sin(t * 2.4) * 1.2,
    _ => 0.0,
  };
  final duck = pose == NetaPose.duck;
  final lean = switch (pose) {
    NetaPose.hit => -0.16,
    NetaPose.pull => -0.26,
    NetaPose.run => 0.10,
    NetaPose.fly => 0.22,
    NetaPose.punch => 0.10,
    _ => 0.0,
  };
  c.translate(0, bob + (duck ? 16 : 0));
  c.rotate(lean);

  // Geometry (local units, x centred on 0, y 0..100)
  const headR = 13.0;
  final headC = Offset(duck ? 4 : 0, duck ? 16 : 15);
  final neck = Offset(headC.dx, headC.dy + headR - 2);
  final hipY = pose == NetaPose.drive ? 66.0 : (duck ? 58.0 : 62.0);
  final shoulderY = neck.dy + 4;

  // Scarf tail behind body
  if (ch.accessory == Accessory.scarf) {
    final wave = math.sin(t * 6) * 3;
    final p = Path()
      ..moveTo(-6, neck.dy)
      ..quadraticBezierTo(-20, neck.dy + 12 + wave, -17, neck.dy + 30 + wave)
      ..lineTo(-8, neck.dy + 28)
      ..quadraticBezierTo(-10, neck.dy + 14, -2, neck.dy + 4)
      ..close();
    c.drawPath(p, fill(ch.accent));
  }

  // ---- Legs (pants) + shoes ----
  final pants = const Color(0xFFF3EAD8);
  final shoe = const Color(0xFF3A2E28);
  void leg(Offset hip, Offset knee, Offset foot) {
    line(hip, knee, limb(pants, 9));
    line(knee, foot, limb(pants, 8));
    c.drawOval(
        Rect.fromCenter(
            center: foot + const Offset(2.5, 1), width: 11, height: 5),
        fill(shoe));
  }

  final hipL = Offset(-5, hipY), hipR = Offset(5, hipY);
  switch (pose) {
    case NetaPose.run:
      leg(hipL, Offset(-6 + swing * 12, 80),
          Offset(-6 + swing * 20, 97 - math.max(0, swing) * 6));
      leg(hipR, Offset(6 - swing * 12, 80),
          Offset(6 - swing * 20, 97 - math.max(0, -swing) * 6));
    case NetaPose.jump:
    case NetaPose.win:
      leg(hipL, const Offset(-12, 78), const Offset(-8, 92));
      leg(hipR, const Offset(13, 76), const Offset(16, 90));
    case NetaPose.duck:
      leg(hipL, const Offset(-14, 72), const Offset(-13, 84));
      leg(hipR, const Offset(16, 70), const Offset(15, 84));
    case NetaPose.kick:
      leg(hipL, const Offset(-7, 80), const Offset(-8, 98));
      leg(hipR, const Offset(18, 58), const Offset(34, 52)); // extended kick
    case NetaPose.drive:
      leg(hipL, const Offset(10, 72), const Offset(12, 90));
      leg(hipR, const Offset(16, 70), const Offset(20, 88));
    case NetaPose.fly:
      leg(hipL, Offset(-9, 80), Offset(-12 + swing * 3, 96));
      leg(hipR, Offset(8, 80), Offset(6 - swing * 3, 97));
    case NetaPose.bat:
      leg(hipL, const Offset(-11, 80), const Offset(-14, 98));
      leg(hipR, const Offset(10, 80), const Offset(13, 98));
    case NetaPose.pull:
      leg(hipL, const Offset(-8, 79), const Offset(-2, 98));
      leg(hipR, const Offset(12, 77), const Offset(22, 98));
    default:
      final sway = pose == NetaPose.idle ? math.sin(t * 2.4) * 1.5 : 0.0;
      leg(hipL, Offset(-7, 80), Offset(-8 + sway, 98));
      leg(hipR, Offset(8, 80), Offset(9 + sway, 98));
  }

  // ---- Kurta torso ----
  final kurtaBottom = pose == NetaPose.drive ? hipY + 8 : hipY + 12;
  final torso = Path()
    ..moveTo(-13, shoulderY)
    ..quadraticBezierTo(0, shoulderY - 5, 13, shoulderY)
    ..lineTo(15, kurtaBottom)
    ..quadraticBezierTo(0, kurtaBottom + 4, -15, kurtaBottom)
    ..close();
  c.drawPath(torso, fill(ch.primary));
  // kurta placket + buttons + accent trim
  line(Offset(headC.dx, shoulderY + 2), Offset(0, kurtaBottom - 2),
      limb(Colors.white.withValues(alpha: 0.55), 2));
  for (var i = 0; i < 3; i++) {
    circ(Offset(headC.dx * (1 - i / 3), shoulderY + 8 + i * 9), 1.6,
        ch.accent == Colors.white ? Colors.white : ch.accent);
  }
  line(Offset(-15, kurtaBottom), Offset(15, kurtaBottom),
      limb(ch.accent.withValues(alpha: 0.9), 3));

  // ---- Arms (sleeve = primary, hand = skin) ----
  Offset handF = const Offset(17, 58), handB = const Offset(-17, 58);
  Offset elbowF = const Offset(16, 46), elbowB = const Offset(-16, 46);
  switch (pose) {
    case NetaPose.run:
      elbowF = Offset(14, 46);
      handF = Offset(10 - swing * 12, 56);
      elbowB = Offset(-14, 46);
      handB = Offset(-10 + swing * 12, 56);
    case NetaPose.punch:
      elbowF = Offset(22, shoulderY + 4);
      handF = Offset(36, shoulderY + 3);
      elbowB = const Offset(-15, 46);
      handB = const Offset(-8, 54);
    case NetaPose.kick:
      elbowF = const Offset(16, 42);
      handF = const Offset(24, 34);
      elbowB = const Offset(-16, 44);
      handB = const Offset(-24, 52);
    case NetaPose.block:
      elbowF = const Offset(14, 48);
      handF = const Offset(10, 36);
      elbowB = const Offset(-4, 50);
      handB = const Offset(12, 46);
    case NetaPose.hit:
      elbowF = const Offset(18, 36);
      handF = const Offset(27, 26);
      elbowB = const Offset(-18, 38);
      handB = const Offset(-27, 30);
    case NetaPose.win:
      elbowF = const Offset(16, 30);
      handF = const Offset(20, 14);
      elbowB = const Offset(-16, 30);
      handB = const Offset(-20, 14);
    case NetaPose.jump:
      elbowF = const Offset(18, 34);
      handF = const Offset(26, 24);
      elbowB = const Offset(-18, 36);
      handB = const Offset(-25, 28);
    case NetaPose.duck:
      elbowF = const Offset(16, 52);
      handF = const Offset(20, 64);
      elbowB = const Offset(-15, 52);
      handB = const Offset(-18, 64);
    case NetaPose.drive:
      elbowF = const Offset(16, 48);
      handF = const Offset(26, 52);
      elbowB = const Offset(6, 50);
      handB = const Offset(24, 60);
    case NetaPose.fly:
      final flap = math.sin(t * 9) * 6;
      elbowF = Offset(20, 38 - flap);
      handF = Offset(32, 34 - flap * 1.6);
      elbowB = Offset(-20, 38 + flap);
      handB = Offset(-32, 34 + flap * 1.6);
    case NetaPose.bat:
      elbowF = const Offset(15, 44);
      handF = const Offset(20, 36);
      elbowB = const Offset(2, 48);
      handB = const Offset(17, 40);
    case NetaPose.pull:
      final heave = math.sin(t * 14) * 3;
      elbowF = Offset(18, 48 + heave);
      handF = Offset(30, 50 + heave);
      elbowB = Offset(6, 50 + heave);
      handB = Offset(22, 52 + heave);
    case NetaPose.idle:
      final sway = math.sin(t * 2.4) * 2;
      handF = Offset(17, 58 + sway);
      handB = Offset(-17, 58 - sway);
  }
  void arm(Offset shoulder, Offset elbow, Offset hand) {
    line(shoulder, elbow, limb(ch.primary, 9));
    line(elbow, hand, limb(ch.skin, 7));
    circ(hand, 4.2, ch.skin);
  }

  arm(Offset(-11, shoulderY + 3), elbowB, handB); // back arm first
  arm(Offset(11, shoulderY + 3), elbowF, handF);

  // Bat held in both hands
  if (pose == NetaPose.bat) {
    line(
        handF, handF + const Offset(16, -26), limb(const Color(0xFFC89B6A), 7));
    line(handF + const Offset(9, -15), handF + const Offset(16, -26),
        limb(const Color(0xFFA97C50), 9));
  }
  // Broom (jhaadu) in front hand
  if (ch.accessory == Accessory.jhaadu && pose != NetaPose.drive) {
    final top = handF + const Offset(-4, -22);
    final base = handF + const Offset(10, 30);
    line(top, base, limb(const Color(0xFF8A6238), 3.5));
    for (var i = -3; i <= 3; i++) {
      line(base, base + Offset(i * 3.2, 13 - i.abs() * 1.2),
          limb(const Color(0xFFD9B45B), 2.4));
    }
    line(base + const Offset(-5, 2), base + const Offset(5, 2),
        limb(const Color(0xFFB03A2E), 3));
  }

  // ---- Head ----
  circ(headC + const Offset(-headR, 1), 3.4, ch.skin); // ears
  circ(headC + const Offset(headR, 1), 3.4, ch.skin);
  circ(headC, headR, ch.skin);
  // hair (under accessories that cover it)
  if (ch.accessory != Accessory.pagri && ch.accessory != Accessory.cap) {
    c.drawArc(
        Rect.fromCircle(center: headC + const Offset(0, -1.5), radius: headR),
        math.pi * 1.02,
        math.pi * 0.96,
        false,
        Paint()
          ..color = const Color(0xFF2B2118)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round);
  }
  // cheeks
  circ(headC + const Offset(-7.5, 4.5), 2.6,
      const Color(0xFFE88B7D).withValues(alpha: 0.55));
  circ(headC + const Offset(7.5, 4.5), 2.6,
      const Color(0xFFE88B7D).withValues(alpha: 0.55));
  // eyes / brows / nose / smile
  final eyeY = headC.dy - 1;
  if (pose == NetaPose.hit) {
    for (final ex in [-4.8, 4.8]) {
      final o = Offset(headC.dx + ex, eyeY);
      line(o + const Offset(-2.4, -2.4), o + const Offset(2.4, 2.4),
          limb(Colors.black87, 1.8));
      line(o + const Offset(2.4, -2.4), o + const Offset(-2.4, 2.4),
          limb(Colors.black87, 1.8));
    }
    circ(
        headC + const Offset(0, 6), 2.6, const Color(0xFF7A3B2E)); // ouch mouth
  } else {
    final look = pose == NetaPose.run || pose == NetaPose.drive ? 1.2 : 0.0;
    for (final ex in [-4.8, 4.8]) {
      circ(Offset(headC.dx + ex, eyeY), 2.5, Colors.white);
      circ(Offset(headC.dx + ex + look, eyeY), 1.4, const Color(0xFF241A12));
      line(
          Offset(headC.dx + ex - 2.6, eyeY - 4.4),
          Offset(headC.dx + ex + 2.6, eyeY - 4.8),
          limb(const Color(0xFF2B2118), 1.7));
    }
    line(
        headC + const Offset(0.6, 1),
        headC + const Offset(-0.6, 3.6),
        limb(
            ch.skin.withValues(alpha: 0.0), 1)); // (nose hint omitted visually)
    final smile = pose == NetaPose.win || pose == NetaPose.bat;
    c.drawArc(
        Rect.fromCenter(
            center: headC + const Offset(0, 3.4),
            width: smile ? 13 : 10,
            height: smile ? 10 : 7),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        limb(const Color(0xFF7A3B2E), 1.9));
    if (smile) {
      c.drawArc(
          Rect.fromCenter(
              center: headC + const Offset(0, 3.4), width: 11, height: 9),
          0.2 * math.pi,
          0.6 * math.pi,
          true,
          fill(Colors.white));
    }
  }

  // ---- Accessories ----
  switch (ch.accessory) {
    case Accessory.pagri:
      for (var i = 0; i < 3; i++) {
        c.drawArc(
            Rect.fromCenter(
                center: headC + Offset(0, -3 - i * 3.4),
                width: headR * 2 + 7 - i * 3,
                height: 17 - i * 2),
            math.pi * 0.98,
            math.pi * 1.04,
            false,
            limb(i.isEven ? ch.accent : ch.primary, 5.2));
      }
      circ(headC + const Offset(0, -headR - 6), 3.4, ch.primary); // top knot
      line(headC + const Offset(headR + 1, -6), headC + Offset(headR + 4, 8),
          limb(ch.accent, 4)); // pagri tail
    case Accessory.cap:
      c.drawArc(
          Rect.fromCircle(
              center: headC + const Offset(0, -2), radius: headR + 1),
          math.pi,
          math.pi,
          true,
          fill(ch.primary));
      c.drawOval(
          Rect.fromCenter(
              center: headC + const Offset(9, -5), width: 20, height: 5),
          fill(ch.accent == Colors.white ? ch.primary : ch.accent));
      circ(headC + const Offset(0, -headR - 2), 2.4, ch.accent);
    case Accessory.sunglasses:
      final g = fill(const Color(0xFF171321));
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: headC + const Offset(-5.4, -1), width: 10, height: 7),
              const Radius.circular(3)),
          g);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: headC + const Offset(5.4, -1), width: 10, height: 7),
              const Radius.circular(3)),
          g);
      line(headC + const Offset(-10, -2), headC + const Offset(10, -2),
          limb(const Color(0xFF171321), 2));
      line(headC + const Offset(-7, -3), headC + const Offset(-4, 0.5),
          limb(Colors.white.withValues(alpha: 0.7), 1.6));
    case Accessory.starGlasses:
      for (final ex in [-5.4, 5.4]) {
        final ctr = headC + Offset(ex, -1);
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 6.4 : 2.8;
          final a = -math.pi / 2 + i * math.pi / 5;
          final p = ctr + Offset(math.cos(a) * r, math.sin(a) * r);
          if (i == 0) {
            star.moveTo(p.dx, p.dy);
          } else {
            star.lineTo(p.dx, p.dy);
          }
        }
        star.close();
        c.drawPath(star, fill(ch.accent));
        circ(ctr, 1.6, const Color(0xFF171321));
      }
      line(headC + const Offset(-11, -2), headC + const Offset(11, -2),
          limb(ch.accent, 2));
    case Accessory.specs:
      for (final ex in [-5.0, 5.0]) {
        c.drawCircle(
            headC + Offset(ex, -1),
            4.6,
            Paint()
              ..color = const Color(0xFF333333)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.7);
      }
      line(headC + const Offset(-0.6, -2), headC + const Offset(0.6, -2),
          limb(const Color(0xFF333333), 1.7));
      line(headC + const Offset(-9.6, -2), headC + const Offset(-12.6, -3),
          limb(const Color(0xFF333333), 1.5));
      line(headC + const Offset(9.6, -2), headC + const Offset(12.6, -3),
          limb(const Color(0xFF333333), 1.5));
    case Accessory.bun:
      circ(headC + const Offset(0, -headR - 3), 5.6, const Color(0xFF2B2118));
      circ(headC + const Offset(0, -headR - 3), 2.0, ch.accent); // flower pin
      circ(
          headC + const Offset(0, -5.4), 1.9, const Color(0xFFD7263D)); // bindi
      circ(headC + const Offset(-headR - 0.5, 5), 1.8, ch.accent); // earrings
      circ(headC + const Offset(headR + 0.5, 5), 1.8, ch.accent);
    case Accessory.scarf:
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: neck + const Offset(0, 2), width: 24, height: 8),
              const Radius.circular(4)),
          fill(ch.accent));
      line(neck + const Offset(-9, 5), neck + const Offset(9, 5),
          limb(ch.primary, 2));
    case Accessory.jhaadu:
      break; // broom drawn in hand above
  }
  c.restore();
}

/// Circular bust avatar of a character.
class NetaAvatar extends StatelessWidget {
  final NetaCharacter character;
  final double size;
  final NetaPose pose;
  const NetaAvatar(
      {super.key,
      required this.character,
      this.size = 56,
      this.pose = NetaPose.idle});

  @override
  Widget build(BuildContext context) {
    final tint = (character.accent == Colors.white
            ? character.primary
            : character.accent)
        .withValues(alpha: 0.28);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint,
        border: Border.all(color: character.primary, width: size * 0.045),
      ),
      child: ClipOval(
        child: OverflowBox(
          maxHeight: size * 2.1,
          alignment: Alignment.topCenter,
          child: Image.asset(
            character.spriteAsset,
            height: size * 2.1,
            fit: BoxFit.contain,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stack) => CustomPaint(
              size: Size(size, size),
              painter: _AvatarPainter(character, pose),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  final NetaCharacter ch;
  final NetaPose pose;
  const _AvatarPainter(this.ch, this.pose);
  @override
  void paint(Canvas canvas, Size size) {
    // Oversized rect so only head + torso (bust) shows inside the circle.
    paintNeta(
        canvas,
        ch,
        Rect.fromLTWH(-size.width * 0.22, size.height * 0.04, size.width * 1.44,
            size.height * 1.44),
        pose: pose,
        t: 0.6);
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.ch != ch || old.pose != pose;
}
