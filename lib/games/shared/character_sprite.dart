import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/data/characters.dart';

import 'character_painter.dart';

/// Cache of decoded 3D-render-style character sprites for canvas games.
/// [paintNeta] uses these automatically once loaded; until then (or if an
/// asset is missing) it falls back to the procedural vector painter.
class CharacterSpriteCache {
  CharacterSpriteCache._();

  static final Map<String, ui.Image> _images = <String, ui.Image>{};
  static bool _loading = false;

  static bool get isReady => _images.isNotEmpty;

  static ui.Image? imageFor(NetaCharacter ch, {required bool action}) {
    return _images[action ? ch.actionSpriteAsset : ch.spriteAsset] ??
        _images[ch.spriteAsset];
  }

  static ui.Image? headFor(NetaCharacter ch) => _images[ch.headSpriteAsset];

  static const List<String> fighterPoses = <String>[
    'guard',
    'punch',
    'kick',
    'uppercut',
    'hit',
  ];

  /// Returns a dedicated full-body Pixar-3D fighting frame if bundled
  /// (`assets/fighters/<id>_<pose>.png`), or null otherwise.
  static ui.Image? fighterPose(NetaCharacter ch, String pose) =>
      _images['assets/fighters/${ch.id}_$pose.png'];

  /// Decode all sprites once. Safe to call repeatedly; failures are ignored
  /// (vector fallback keeps every game playable).
  static Future<void> preload() async {
    if (_loading) return;
    _loading = true;
    for (final ch in kCharacters) {
      for (final asset in <String>[
        ch.spriteAsset,
        ch.actionSpriteAsset,
        ch.headSpriteAsset,
        for (final pose in fighterPoses) 'assets/fighters/${ch.id}_$pose.png',
      ]) {
        if (_images.containsKey(asset)) continue;
        try {
          final data = await rootBundle.load(asset);
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          final frame = await codec.getNextFrame();
          _images[asset] = frame.image;
        } catch (_) {
          // Missing/corrupt sprite: painter fallback handles it.
        }
      }
    }
    _loading = false;
  }
}

bool _isActionPose(NetaPose pose) => switch (pose) {
      NetaPose.run ||
      NetaPose.jump ||
      NetaPose.punch ||
      NetaPose.kick ||
      NetaPose.win ||
      NetaPose.fly ||
      NetaPose.bat ||
      NetaPose.pull =>
        true,
      _ => false,
    };

/// Draws the 3D-style sprite into [rect] with expressive squash-and-stretch,
/// pose kinematics, lunge/recoil offsets, motion arcs, dust puffs and sparks
/// so characters feel alive in every game.
/// Returns false when the sprite is not decoded yet (caller falls back).
bool paintCharacterSprite(
  Canvas canvas,
  NetaCharacter ch,
  Rect rect, {
  NetaPose pose = NetaPose.idle,
  bool facingRight = true,
  double t = 0,
}) {
  final image = CharacterSpriteCache.imageFor(ch, action: _isActionPose(pose));
  if (image == null) return false;

  final w = rect.width;
  final h = rect.height;

  // Dynamic pose kinematics (in local space where +X is facing direction).
  double bobY = 0;
  double lungeX = 0;
  double lean = 0;
  double scaleX = 1;
  double scaleY = 1;
  double shadowScale = 1;

  switch (pose) {
    case NetaPose.idle:
      final breath = math.sin(t * 2.8);
      bobY = breath * h * 0.014;
      scaleY = 1.0 + breath * 0.018;
      scaleX = 1.0 - breath * 0.012;
      lean = math.sin(t * 1.4) * 0.025;
    case NetaPose.run:
      final phase = t * 14.0;
      final hop = math.cos(phase).abs();
      bobY = -hop * h * 0.095;
      lean = 0.14 + math.sin(phase) * 0.07;
      scaleY = 0.94 + hop * 0.11;
      scaleX = 1.05 - hop * 0.08;
      shadowScale = 0.72 + (1 - hop) * 0.28;
    case NetaPose.jump:
      bobY = -h * 0.06;
      lean = 0.08 + math.sin(t * 8) * 0.04;
      scaleY = 1.09;
      scaleX = 0.92;
      shadowScale = 0.56;
    case NetaPose.duck:
      bobY = h * 0.03;
      lean = 0.12;
      scaleY = 0.68;
      scaleX = 1.18;
      shadowScale = 1.16;
    case NetaPose.punch:
      final snap = 0.65 + 0.35 * math.sin(t * 32).abs();
      lungeX = w * 0.24 * snap;
      lean = 0.20 * snap;
      scaleX = 1.08;
      scaleY = 0.95;
      bobY = -h * 0.02;
    case NetaPose.kick:
      lungeX = w * 0.18;
      bobY = -h * 0.09;
      lean = -0.22;
      scaleY = 1.06;
      scaleX = 1.04;
      shadowScale = 0.68;
    case NetaPose.block:
      lungeX = -w * 0.05;
      lean = -0.09;
      scaleY = 0.94;
      scaleX = 1.05;
    case NetaPose.hit:
      final jitter = math.sin(t * 58) * w * 0.06;
      lungeX = -w * 0.16 + jitter;
      lean = -0.24;
      scaleY = 0.90;
      scaleX = 1.10;
    case NetaPose.win:
      final jump = math.sin(t * 7.5).abs();
      bobY = -jump * h * 0.13;
      lean = math.sin(t * 3.8) * 0.09;
      scaleY = 0.96 + jump * 0.09;
      scaleX = 1.03 - jump * 0.06;
      shadowScale = 0.65 + (1 - jump) * 0.35;
    case NetaPose.drive:
      final vib = math.sin(t * 36) * h * 0.012;
      bobY = vib;
      lean = math.sin(t * 6) * 0.035;
      scaleY = 0.98;
      scaleX = 1.02;
    case NetaPose.fly:
      bobY = math.sin(t * 5.2) * h * 0.05;
      lean = 0.20 + math.cos(t * 5.2) * 0.05;
      scaleY = 0.98;
      scaleX = 1.03;
      shadowScale = 0.5;
    case NetaPose.bat:
      final ready = math.sin(t * 4.5);
      bobY = ready.abs() * -h * 0.02;
      lean = 0.06 + ready * 0.05;
      scaleY = 0.98;
      scaleX = 1.02;
    case NetaPose.pull:
      final heave = math.sin(t * 11).abs();
      lungeX = -w * (0.10 + heave * 0.06);
      lean = -0.24 - heave * 0.10;
      bobY = heave * h * 0.02;
      scaleY = 0.93 + (1 - heave) * 0.04;
      scaleX = 1.06;
  }

  final dir = facingRight ? 1.0 : -1.0;

  // Soft grounded shadow that responds to height/squash.
  final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.24);
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(rect.center.dx + lungeX * dir * 0.4, rect.bottom - h * 0.015),
      width: w * 0.72 * shadowScale,
      height: math.max(4.0, h * 0.06 * shadowScale),
    ),
    shadowPaint,
  );

  // Trailing dust puffs for running / pulling.
  if (pose == NetaPose.run || pose == NetaPose.pull) {
    final dustColor = Colors.white.withValues(alpha: 0.45);
    for (var i = 0; i < 3; i++) {
      final p = ((t * 3.0 + i / 3) % 1.0);
      final dx = -dir * (w * 0.18 + p * w * 0.36);
      final dy = -p * h * 0.10;
      canvas.drawCircle(
        Offset(rect.center.dx + dx, rect.bottom - h * 0.04 + dy),
        (3.5 + p * 6.0) * (h / 120).clamp(0.5, 1.4),
        Paint()..color = dustColor.withValues(alpha: (1 - p) * 0.48),
      );
    }
  }

  final src = Rect.fromLTWH(
    0,
    0,
    image.width.toDouble(),
    image.height.toDouble(),
  );
  // Fit sprite height to rect height, preserving aspect, anchored to feet.
  final aspect = image.width / image.height;
  final drawH = h;
  final drawW = drawH * aspect;
  final dst = Rect.fromLTWH(
    -drawW / 2,
    -drawH,
    drawW,
    drawH,
  );

  canvas.save();
  canvas.translate(rect.center.dx + lungeX * dir, rect.bottom + bobY);
  if (!facingRight) canvas.scale(-1, 1);
  canvas.rotate(lean);
  canvas.scale(scaleX, scaleY);

  final paint = Paint()
    ..filterQuality = FilterQuality.medium
    ..isAntiAlias = true;
  if (pose == NetaPose.hit) {
    // Crisp brief warm flash instead of ghostly white wash.
    paint.colorFilter = ColorFilter.mode(
      const Color(0xFFFF6B4A).withValues(alpha: 0.38),
      BlendMode.srcATop,
    );
  }
  canvas.drawImageRect(image, src, dst, paint);

  // Foreground pose FX painted in character-local coordinates.
  if (pose == NetaPose.punch) {
    // Fist motion smear arc + impact rays
    final fx = drawW * 0.46;
    final fy = -drawH * 0.54;
    final arc = Paint()
      ..color = const Color(0xFFFFE066).withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(3.0, h * 0.032)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(fx - drawW * 0.14, fy), width: drawW * 0.52, height: drawH * 0.24),
      -0.7,
      1.4,
      false,
      arc,
    );
    final burst = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..strokeWidth = math.max(2.0, h * 0.02)
      ..strokeCap = StrokeCap.round;
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(
        Offset(fx, fy + i * h * 0.04),
        Offset(fx + w * 0.22, fy + i * h * 0.09),
        burst,
      );
    }
  } else if (pose == NetaPose.kick) {
    // Sweeping kick slash crescent
    final slash = Paint()
      ..color = ch.accent == Colors.white ? const Color(0xFFFFE066) : ch.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(3.5, h * 0.038)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(drawW * 0.12, -drawH * 0.34), width: drawW * 0.95, height: drawH * 0.42),
      -0.95,
      1.75,
      false,
      slash,
    );
  } else if (pose == NetaPose.block) {
    // Glowing curved energy shield
    final shieldRect = Rect.fromCenter(
      center: Offset(drawW * 0.22, -drawH * 0.50),
      width: drawW * 0.55,
      height: drawH * 0.78,
    );
    canvas.drawArc(
      shieldRect,
      -1.1,
      2.2,
      false,
      Paint()
        ..color = const Color(0xFF4CC9F0).withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(5.0, h * 0.065)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      shieldRect,
      -1.05,
      2.1,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, h * 0.018)
        ..strokeCap = StrokeCap.round,
    );
  } else if (pose == NetaPose.hit) {
    // Comic impact star burst
    final ctr = Offset(drawW * 0.08, -drawH * 0.62);
    final star = Paint()
      ..color = const Color(0xFFFFD166)
      ..strokeWidth = math.max(2.0, h * 0.022)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + t * 8;
      canvas.drawLine(
        ctr + Offset(math.cos(a) * h * 0.05, math.sin(a) * h * 0.05),
        ctr + Offset(math.cos(a) * h * 0.14, math.sin(a) * h * 0.14),
        star,
      );
    }
  } else if (pose == NetaPose.pull) {
    // Effort sweat drops flicking off while heaving
    final dropP = (t * 2.5) % 1.0;
    final dropPaint = Paint()
      ..color = const Color(0xFF7AD7F0).withValues(alpha: (1 - dropP) * 0.9);
    canvas.drawCircle(
      Offset(-drawW * 0.28 - dropP * drawW * 0.12, -drawH * 0.84 - dropP * drawH * 0.08),
      math.max(2.2, h * 0.026),
      dropPaint,
    );
  } else if (pose == NetaPose.win) {
    // Celebratory sparkles
    for (var i = 0; i < 4; i++) {
      final a = t * 3.5 + i * math.pi / 2;
      final sx = math.cos(a) * drawW * 0.56;
      final sy = -drawH * 0.58 + math.sin(a * 1.4) * drawH * 0.30;
      final sr = math.max(2.5, h * 0.028 * (0.6 + 0.4 * math.sin(t * 9 + i)));
      canvas.drawCircle(Offset(sx, sy), sr, Paint()..color = const Color(0xFFFFD166));
    }
  } else if (pose == NetaPose.jump) {
    // Subtle vertical air streaks
    final streak = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = math.max(1.5, h * 0.015)
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.28, 0.26]) {
      canvas.drawLine(
        Offset(drawW * dx, -drawH * 0.12),
        Offset(drawW * dx, drawH * 0.04),
        streak,
      );
    }
  }

  canvas.restore();
  return true;
}

/// Widget version of the 3D-style sprite with vector-painter fallback.
class CharacterSprite extends StatelessWidget {
  final NetaCharacter character;
  final double height;
  final bool action;
  final bool flip;

  const CharacterSprite({
    super.key,
    required this.character,
    this.height = 140,
    this.action = false,
    this.flip = false,
  });

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      action ? character.actionSpriteAsset : character.spriteAsset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stack) =>
          NetaAvatar(character: character, size: height * 0.72),
    );
    return flip
        ? Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY(math.pi),
            child: image,
          )
        : image;
  }
}
