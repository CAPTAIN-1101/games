import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/data/services/audio_service.dart';
import 'package:neta_khel/data/services/score_service.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

const double kHeliW = 400, kHeliH = 560, kGroundH = 56;

String heliMedal(int score) => switch (score) {
      >= 30 => '🥇 Sona Medal! Sky champion',
      >= 20 => '🥈 Chandi Medal! Super pilot',
      >= 10 => '🥉 Kansya Medal! Badhiya udaan',
      _ => 'Thoda aur upar, pilot!',
    };

class _Pillar {
  double x;
  final double gapY;
  bool passed = false;
  _Pillar(this.x, this.gapY);
}

class HelicopterHawaView extends StatefulWidget {
  const HelicopterHawaView({super.key});
  @override
  State<HelicopterHawaView> createState() => _HelicopterHawaViewState();
}

class _HelicopterHawaViewState extends State<HelicopterHawaView> with SingleTickerProviderStateMixin {
  final _rng = Random();
  final _focus = FocusNode();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  NetaCharacter _hero = kCharacters[7];
  double _y = 250, _vy = 0, _t = 0, _scroll = 0;
  List<_Pillar> _pillars = [];
  int _score = 0;
  bool _started = false, _paused = false, _over = false, _submitted = false;

  static const double _heliX = 92, _radius = 19;
  double get _gap => max(132.0, 158 - _score * 1.2);
  double get _speed => 152 + min(70.0, _score * 2.4);

  @override
  void initState() {
    super.initState();
    _reset();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sfx(String n) {
    try {
      Get.find<AudioService>().playSfx(n);
    } catch (_) {}
  }

  void _reset() {
    _y = 250;
    _vy = 0;
    _score = 0;
    _started = false;
    _paused = false;
    _over = false;
    _submitted = false;
    _pillars = [_Pillar(430, 250), _Pillar(660, 210), _Pillar(890, 300)];
    if (mounted) setState(() {});
  }

  void _flap() {
    if (_over || _paused) return;
    _started = true;
    _vy = -452;
    _sfx('whoosh');
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!mounted || dt <= 0 || dt > 0.05 || _paused || _over) return;
    _t += dt;
    _scroll += dt * (_started ? _speed : 26);
    if (!_started) {
      _y = 250 + sin(_t * 2.2) * 9;
      setState(() {});
      return;
    }
    _vy += 1420 * dt;
    _y += _vy * dt;
    for (final p in _pillars) {
      p.x -= _speed * dt;
      if (!p.passed && p.x + 64 < _heliX - _radius) {
        p.passed = true;
        _score++;
        _sfx('coin');
        if (_score == 10 || _score == 20 || _score == 30) _sfx('cheer');
      }
    }
    _pillars.removeWhere((p) => p.x < -90);
    while (_pillars.length < 3) {
      final lastX = _pillars.isEmpty ? 430.0 : _pillars.map((p) => p.x).reduce(max);
      _pillars.add(_Pillar(lastX + 232, 130 + _rng.nextDouble() * 270));
    }
    if (_y - _radius < 0) {
      _y = _radius;
      _vy = max(_vy, 0);
    }
    if (_y + _radius >= kHeliH - kGroundH) {
      _y = kHeliH - kGroundH - _radius;
      _crash();
      return;
    }
    for (final p in _pillars) {
      final inX = _heliX + _radius - 4 > p.x && _heliX - _radius + 4 < p.x + 64;
      final inGap = _y - _radius + 3 > p.gapY - _gap / 2 && _y + _radius - 3 < p.gapY + _gap / 2;
      if (inX && !inGap) {
        _crash();
        return;
      }
    }
    setState(() {});
  }

  void _crash() {
    if (_over) return;
    _over = true;
    _sfx('crash');
    _sfx('gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('helicopter_hawa', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['helicopter_hawa'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      _flap();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
      setState(() => _paused = !_paused);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Helicopter Hawa',
      hud: [_chip(Icons.star, '$_score'), _chip(Icons.emoji_events, _score >= 30 ? 'Sona' : _score >= 20 ? 'Chandi' : _score >= 10 ? 'Kansya' : '10 = medal')],
      onPause: () => setState(() => _paused = !_paused),
      onRestart: _reset,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    children: [
                      for (final c in kCharacters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _hero = c),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: _hero.id == c.id ? AppColors.primary : Colors.transparent, width: 3),
                              ),
                              child: NetaAvatar(character: c, size: 34, pose: NetaPose.fly),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: _flap,
                    behavior: HitTestBehavior.opaque,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _HeliPainter(
                        y: _y,
                        vy: _vy,
                        pillars: _pillars,
                        gap: _gap,
                        hero: _hero,
                        t: _t,
                        scroll: _scroll,
                        started: _started,
                        score: _score,
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8, top: 2),
                  child: Text('Tap / Space to flap · slip between the rally pillars',
                      style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            if (_paused && !_over)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Paused', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                        onPressed: () => setState(() => _paused = false), child: const Text('Resume')),
                  ]),
                ),
              ),
            if (_over)
              Center(
                child: GameOverPanel(
                  title: 'Hawa Mein Takkar!',
                  score: _score,
                  best: _best,
                  subtitle: heliMedal(_score),
                  onRestart: _reset,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: AppColors.accent),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );
}

class _HeliPainter extends CustomPainter {
  final double y, vy, gap, t, scroll;
  final List<_Pillar> pillars;
  final NetaCharacter hero;
  final bool started;
  final int score;
  const _HeliPainter({
    required this.y,
    required this.vy,
    required this.pillars,
    required this.gap,
    required this.hero,
    required this.t,
    required this.scroll,
    required this.started,
    required this.score,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / kHeliW, size.height / kHeliH);
    canvas.translate((size.width - kHeliW * scale) / 2, (size.height - kHeliH * scale) / 2);
    canvas.scale(scale);
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, kHeliW, kHeliH), const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(board);
    // Sky with rich golden-hour atmosphere
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kHeliW, kHeliH),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF2B6CB0), Color(0xFF7BC8F6), Color(0xFFFFE6B8)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(0, 0, kHeliW, kHeliH)),
    );
    // Glowing Sun
    canvas.drawCircle(
      const Offset(338, 66),
      68,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFF5B8).withValues(alpha: 0.7), Colors.transparent],
        ).createShader(Rect.fromCircle(center: const Offset(338, 66), radius: 68)),
    );
    canvas.drawCircle(const Offset(338, 66), 28, Paint()..color = const Color(0xFFFFF8DC));
    // Parallax clouds (slow) + distant mountains + city skyline + hills (faster)
    for (var i = 0; i < 6; i++) {
      final cx = ((i * 137 - scroll * 0.22) % 520) - 60;
      final cy = 46.0 + (i % 3) * 52;
      final cloud = Paint()..color = Colors.white.withValues(alpha: 0.88);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 88, height: 28), cloud);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx + 24, cy - 10), width: 54, height: 26), cloud);
    }
    for (var i = 0; i < 6; i++) {
      final mx = ((i * 115 - scroll * 0.35) % 690) - 100;
      final peak = Path()
        ..moveTo(mx, kHeliH - kGroundH)
        ..lineTo(mx + 68, kHeliH - kGroundH - 132 - (i % 2) * 32)
        ..lineTo(mx + 136, kHeliH - kGroundH)
        ..close();
      canvas.drawPath(peak, Paint()..color = const Color(0xFF5D7FA3).withValues(alpha: 0.42));
    }
    final hill = Paint()..color = const Color(0xFF4F9B68).withValues(alpha: 0.85);
    for (var i = 0; i < 5; i++) {
      final hx = ((i * 170 - scroll * 0.55) % 680) - 140;
      canvas.drawOval(Rect.fromLTWH(hx, kHeliH - kGroundH - 76, 240, 120), hill);
    }
    // Pillars: rally poles with banners
    for (final p in pillars) {
      _pillar(canvas, p.x, 0, p.gapY - gap / 2, top: true);
      _pillar(canvas, p.x, p.gapY + gap / 2, kHeliH - kGroundH - (p.gapY + gap / 2), top: false);
    }
    // Ground: rally ground stripes
    canvas.drawRect(const Rect.fromLTWH(0, kHeliH - kGroundH, kHeliW, kGroundH),
        Paint()..color = const Color(0xFF57A773));
    for (var i = 0; i < 12; i++) {
      final gx = ((i * 48 - scroll) % 576) - 48;
      canvas.drawRect(Rect.fromLTWH(gx, kHeliH - kGroundH, 24, 10), Paint()..color = AppColors.accent);
    }
    _helicopter(canvas);
    if (!started) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Tap / Space — Udo!',
          style: TextStyle(color: AppColors.ink, fontSize: 26, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((kHeliW - tp.width) / 2, 120));
    }
    // Big score
    final sp = TextPainter(
      text: TextSpan(
        text: '$score',
        style: TextStyle(
          color: Colors.white,
          fontSize: 52,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: AppColors.ink.withValues(alpha: 0.45), blurRadius: 6, offset: const Offset(0, 3))],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    sp.paint(canvas, Offset((kHeliW - sp.width) / 2, 18));
    canvas.restore();
    canvas.drawRRect(board, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink);
  }

  void _pillar(Canvas canvas, double x, double topY, double height, {required bool top}) {
    if (height <= 0) return;
    const w = 64.0;
    final rect = Rect.fromLTWH(x, topY, w, height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFD6C2A5), Color(0xFFFFF8EC), Color(0xFFBFA685)],
        ).createShader(rect),
    );
    // Pole stripes
    for (var yy = topY; yy < topY + height; yy += 34) {
      canvas.drawRect(Rect.fromLTWH(x, yy, w, 13),
          Paint()..color = ((yy / 34).floor().isEven) ? AppColors.primary : AppColors.secondary);
    }
    canvas.drawRect(rect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = AppColors.ink);
    // Cap + hanging banner near the gap
    final capY = top ? topY + height - 20 : topY;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 6, capY, w + 12, 20), const Radius.circular(6)),
      Paint()..color = AppColors.accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x - 6, capY, w + 12, 20), const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.ink,
    );
    // Bunting triangles on the banner
    for (var i = 0; i < 4; i++) {
      final bx = x - 2 + i * 19.0;
      final path = Path()
        ..moveTo(bx, capY + 3)
        ..lineTo(bx + 9, capY + 15)
        ..lineTo(bx + 18, capY + 3)
        ..close();
      canvas.drawPath(path, Paint()..color = [AppColors.primary, AppColors.secondary, Colors.white][i % 3]);
    }
  }

  void _helicopter(Canvas canvas) {
    const cx = 92.0;
    canvas.save();
    canvas.translate(cx, y);
    canvas.rotate((vy / 900).clamp(-0.32, 0.45));
    // Exhaust / wind puffs behind helicopter
    for (var i = 0; i < 4; i++) {
      final p = ((t * 3.0 + i / 4) % 1.0);
      canvas.drawCircle(
        Offset(-48 - p * 34, -4 + sin(t * 14 + i) * 6),
        4 + p * 7,
        Paint()..color = Colors.white.withValues(alpha: 0.36 * (1 - p)),
      );
    }
    // Tail
    canvas.drawLine(const Offset(-16, -2), const Offset(-52, -12),
        Paint()
          ..color = hero.primary
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(const Offset(-54, -12), 14,
        Paint()..color = Colors.white.withValues(alpha: 0.28));
    final tailSpin = sin(t * 44) * 13;
    canvas.drawLine(Offset(-54, -12 - tailSpin), Offset(-54, -12 + tailSpin),
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round);
    // Shaded 3D fuselage body
    final bodyRect = Rect.fromCenter(center: Offset.zero, width: 68, height: 44);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(hero.primary, Colors.white, 0.28)!,
            hero.primary,
            Color.lerp(hero.primary, Colors.black, 0.26)!,
          ],
        ).createShader(bodyRect),
    );
    canvas.drawOval(bodyRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = AppColors.ink);
    // Pilot inside
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCenter(center: const Offset(8, -2), width: 52, height: 36)),
    );
    paintNeta(canvas, hero, const Rect.fromLTWH(-14, -30, 46, 52), pose: NetaPose.fly, t: t);
    canvas.restore();
    // Canopy glass reflection
    canvas.drawArc(Rect.fromCenter(center: const Offset(10, -3), width: 54, height: 38), -1.5, 2.4, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 0.85));
    // Rotor mast + motion-blurred spinning blade disc
    canvas.drawLine(const Offset(0, -20), const Offset(0, -30),
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 4);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -31), width: 108, height: 9),
      Paint()..color = Colors.white.withValues(alpha: 0.42),
    );
    final blade = 46 + sin(t * 50).abs() * 8;
    canvas.drawLine(Offset(-blade, -31), Offset(blade, -31),
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round);
    canvas.drawCircle(const Offset(0, -31), 4.5, Paint()..color = AppColors.accent);
    // Skids
    final skid = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-14, 18), const Offset(-18, 27), skid);
    canvas.drawLine(const Offset(16, 18), const Offset(20, 27), skid);
    canvas.drawLine(const Offset(-28, 28), const Offset(32, 28), skid);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HeliPainter old) => true;
}
