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

const double kWallW = 400, kWallH = 560;

class _Brick {
  final Rect rect;
  final Color color;
  int hp;
  _Brick(this.rect, this.color, this.hp);
}

/// Paddle bounce: returns velocity for a given hit offset (-1..1) and speed.
Offset paddleBounce(double offset, double speed) {
  final angle = offset.clamp(-1.0, 1.0) * 1.05; // radians from vertical
  return Offset(sin(angle) * speed, -cos(angle) * speed);
}

class WallTodView extends StatefulWidget {
  const WallTodView({super.key});
  @override
  State<WallTodView> createState() => _WallTodViewState();
}

class _Chip {
  Offset pos, vel;
  final Color color;
  double age = 0;
  _Chip(this.pos, this.vel, this.color);
}

class _WallTodViewState extends State<WallTodView> with SingleTickerProviderStateMixin {
  final _rng = Random();
  final _focus = FocusNode();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  NetaCharacter _hero = kCharacters[2];
  List<_Brick> _bricks = [];
  final List<Offset> _trail = [];
  final List<_Chip> _chips = [];
  double _paddleX = kWallW / 2;
  double _prevPaddleX = kWallW / 2;
  bool _facingRight = true, _moving = false;
  double _hitFlash = 0;
  static const double _paddleW = 88, _paddleY = 516;
  Offset _ball = const Offset(kWallW / 2, _paddleY - 12);
  Offset _vel = Offset.zero;
  bool _launched = false, _paused = false, _over = false, _submitted = false;
  int _score = 0, _lives = 3, _level = 1;
  final Set<LogicalKeyboardKey> _held = {};
  double _t = 0;

  double get _speed => 300 + (_level - 1) * 45;

  @override
  void initState() {
    super.initState();
    _buildWall();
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

  void _buildWall() {
    const palette = [
      Color(0xFFE4572E), Color(0xFFF2B705), Color(0xFF1B7A6B),
      Color(0xFF2E7FC2), Color(0xFF6C4AB0), Color(0xFFD7263D),
    ];
    final rows = min(5 + _level - 1, 7);
    const cols = 8;
    const margin = 14.0, gap = 5.0, top = 56.0, bh = 24.0;
    final bw = (kWallW - margin * 2 - gap * (cols - 1)) / cols;
    _bricks = [
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++)
          if (!(_level > 1 && (r + c) % 7 == 3)) // gaps appear in later walls
            _Brick(
              Rect.fromLTWH(margin + c * (bw + gap), top + r * (bh + gap), bw, bh),
              palette[(r + _level - 1) % palette.length],
              (r == 0 || (r + c) % 5 == 0) ? 2 : 1,
            ),
    ];
  }

  void _resetBall() {
    _launched = false;
    _trail.clear();
    _ball = Offset(_paddleX, _paddleY - 12);
    _vel = Offset.zero;
  }

  void _shatter(Offset c, Color col) {
    for (var i = 0; i < 10; i++) {
      final a = _rng.nextDouble() * pi * 2;
      final spd = 60 + _rng.nextDouble() * 140;
      _chips.add(_Chip(c, Offset(cos(a) * spd, sin(a) * spd - 40), col));
    }
  }

  void _restart() {
    setState(() {
      _score = 0;
      _lives = 3;
      _level = 1;
      _over = false;
      _submitted = false;
      _paused = false;
      _paddleX = kWallW / 2;
      _buildWall();
      _resetBall();
    });
  }

  void _launch() {
    if (_over || _paused || _launched) return;
    _launched = true;
    final a = (_rng.nextDouble() - 0.5) * 0.7;
    _vel = Offset(sin(a) * _speed, -cos(a) * _speed);
    _sfx('whoosh');
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!mounted || dt <= 0 || dt > 0.05 || _paused || _over) return;
    _t += dt;
    var moved = false;
    const paddleSpeed = 460.0;
    if (_held.contains(LogicalKeyboardKey.arrowLeft) || _held.contains(LogicalKeyboardKey.keyA)) {
      _paddleX -= paddleSpeed * dt;
      moved = true;
    }
    if (_held.contains(LogicalKeyboardKey.arrowRight) || _held.contains(LogicalKeyboardKey.keyD)) {
      _paddleX += paddleSpeed * dt;
      moved = true;
    }
    _paddleX = _paddleX.clamp(_paddleW / 2 + 4, kWallW - _paddleW / 2 - 4);
    final pdx = _paddleX - _prevPaddleX;
    _moving = pdx.abs() > 0.3;
    if (pdx > 0.3) _facingRight = true;
    if (pdx < -0.3) _facingRight = false;
    _prevPaddleX = _paddleX;
    _hitFlash = max(0, _hitFlash - dt * 5);
    for (final ch in _chips) {
      ch.age += dt;
      ch.pos += ch.vel * dt;
      ch.vel += Offset(0, 320 * dt);
    }
    _chips.removeWhere((ch) => ch.age > 0.55);
    if (!_launched) {
      _ball = Offset(_paddleX, _paddleY - 12);
      if (moved) setState(() {});
      return;
    }
    _trail.add(_ball);
    if (_trail.length > 9) _trail.removeAt(0);
    // Sub-step so a fast ball cannot tunnel through bricks.
    final steps = max(1, (_vel.distance * dt / 6).ceil());
    for (var i = 0; i < steps; i++) {
      _stepBall(dt / steps);
      if (_over || !_launched) break;
    }
    if (mounted) setState(() {});
  }

  void _stepBall(double dt) {
    const r = 9.0;
    final prev = _ball;
    _ball += _vel * dt;
    if (_ball.dx < r) {
      _ball = Offset(r, _ball.dy);
      _vel = Offset(_vel.dx.abs(), _vel.dy);
      _sfx('bounce');
    } else if (_ball.dx > kWallW - r) {
      _ball = Offset(kWallW - r, _ball.dy);
      _vel = Offset(-_vel.dx.abs(), _vel.dy);
      _sfx('bounce');
    }
    if (_ball.dy < r + 6) {
      _ball = Offset(_ball.dx, r + 6);
      _vel = Offset(_vel.dx, _vel.dy.abs());
      _sfx('bounce');
    }
    // Paddle
    if (_vel.dy > 0 &&
        _ball.dy + r >= _paddleY &&
        _ball.dy - r <= _paddleY + 14 &&
        (_ball.dx - _paddleX).abs() <= _paddleW / 2 + r * 0.6) {
      final offset = ((_ball.dx - _paddleX) / (_paddleW / 2)).clamp(-1.0, 1.0);
      _vel = paddleBounce(offset, _vel.distance);
      _ball = Offset(_ball.dx, _paddleY - r);
      _hitFlash = 1.0;
      _sfx('bounce');
      return;
    }
    // Bricks
    for (final b in _bricks) {
      if (b.hp <= 0) continue;
      final hit = Rect.fromCircle(center: _ball, radius: r).overlaps(b.rect);
      if (!hit) continue;
      final fromSide = prev.dx + r <= b.rect.left || prev.dx - r >= b.rect.right;
      if (fromSide) {
        _vel = Offset(-_vel.dx, _vel.dy);
      } else {
        _vel = Offset(_vel.dx, -_vel.dy);
      }
      b.hp--;
      _shatter(b.rect.center, b.color);
      if (b.hp <= 0) {
        _score += 20;
        _sfx('pop');
      } else {
        _score += 10;
        _sfx('hit');
      }
      break;
    }
    if (_bricks.every((b) => b.hp <= 0)) {
      _level++;
      _score += 100;
      _sfx('cheer');
      _buildWall();
      _resetBall();
      return;
    }
    if (_ball.dy - r > kWallH) {
      _lives--;
      _sfx('crash');
      if (_lives <= 0) {
        _gameOver();
      } else {
        _resetBall();
      }
    }
  }

  void _gameOver() {
    _over = true;
    _sfx('gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('wall_tod', _score);
      } catch (_) {}
    }
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['wall_tod'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent || e is KeyRepeatEvent) {
      _held.add(k);
      if (e is KeyDownEvent) {
        if (k == LogicalKeyboardKey.space) _launch();
        if (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
          setState(() => _paused = !_paused);
        }
      }
      return KeyEventResult.handled;
    }
    if (e is KeyUpEvent) {
      _held.remove(k);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _dragTo(Offset local, Size size) {
    final scale = min(size.width / kWallW, size.height / kWallH);
    final ox = (size.width - kWallW * scale) / 2;
    setState(() {
      _paddleX = ((local.dx - ox) / scale).clamp(_paddleW / 2 + 4, kWallW - _paddleW / 2 - 4);
      if (!_launched) _ball = Offset(_paddleX, _paddleY - 12);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Wall Tod',
      hud: [
        _chip(Icons.star, '$_score'),
        _chip(Icons.favorite, '$_lives'),
        _chip(Icons.layers, 'Lv $_level'),
      ],
      onPause: () => setState(() => _paused = !_paused),
      onRestart: _restart,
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
                            onTap: () {
                              playCharacterSound(c.id);
                              setState(() => _hero = c);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: _hero.id == c.id ? AppColors.primary : Colors.transparent, width: 3),
                              ),
                              child: NetaAvatar(character: c, size: 34, pose: NetaPose.idle),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, cons) {
                      final size = Size(cons.maxWidth, cons.maxHeight);
                      return GestureDetector(
                        onTap: _launch,
                        onPanUpdate: (d) => _dragTo(d.localPosition, size),
                        onPanStart: (d) => _dragTo(d.localPosition, size),
                        child: CustomPaint(
                          size: size,
                          painter: _WallPainter(
                            bricks: _bricks,
                            trail: _trail,
                            chips: _chips,
                            paddleX: _paddleX,
                            paddleW: _paddleW,
                            paddleY: _paddleY,
                            ball: _ball,
                            hero: _hero,
                            launched: _launched,
                            moving: _moving,
                            facingRight: _facingRight,
                            hitFlash: _hitFlash,
                            t: _t,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8, top: 2),
                  child: Text('←/→ or drag · Space / tap to launch · tod do deewaar!',
                      style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            if (_paused && !_over)
              Center(child: _banner('Paused', 'Resume', () => setState(() => _paused = false))),
            if (_over)
              Center(
                child: GameOverPanel(
                  title: 'Deewaar Jeet Gayi!',
                  score: _score,
                  best: _best,
                  subtitle: 'Reached level $_level',
                  onRestart: _restart,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _banner(String title, String btn, VoidCallback onTap) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: onTap, child: Text(btn)),
        ]),
      );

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

class _WallPainter extends CustomPainter {
  final List<_Brick> bricks;
  final List<Offset> trail;
  final List<_Chip> chips;
  final double paddleX, paddleW, paddleY, hitFlash, t;
  final Offset ball;
  final NetaCharacter hero;
  final bool launched, moving, facingRight;
  const _WallPainter({
    required this.bricks,
    required this.trail,
    required this.chips,
    required this.paddleX,
    required this.paddleW,
    required this.paddleY,
    required this.ball,
    required this.hero,
    required this.launched,
    required this.moving,
    required this.facingRight,
    required this.hitFlash,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / kWallW, size.height / kWallH);
    canvas.translate((size.width - kWallW * scale) / 2, (size.height - kWallH * scale) / 2);
    canvas.scale(scale);
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, kWallW, kWallH), const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(board);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kWallW, kWallH),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1F1735), Color(0xFF342657), Color(0xFF1F1735)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(0, 0, kWallW, kWallH)),
    );
    // Subtle moving arena glow
    final gx = kWallW * (0.5 + sin(t * 0.9) * 0.35);
    canvas.drawCircle(
      Offset(gx, 220),
      150,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.primary.withValues(alpha: 0.14), Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(gx, 220), radius: 150)),
    );
    // Bunting swaying
    for (var i = 0; i < 10; i++) {
      final x = i * 44.0;
      final sag = sin(t * 2.5 + i * 0.6) * 2;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 22, 26 + sag)
        ..lineTo(x + 44, 0)
        ..close();
      canvas.drawPath(path, Paint()..color = [AppColors.primary, AppColors.accent, AppColors.secondary][i % 3]);
    }
    // Poster bricks with crisp bevel
    for (final b in bricks) {
      if (b.hp <= 0) continue;
      final rr = RRect.fromRectAndRadius(b.rect, const Radius.circular(5));
      canvas.drawRRect(rr, Paint()..color = b.hp == 2 ? b.color : b.color.withValues(alpha: 0.72));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(b.rect.left + 2, b.rect.top + 2, b.rect.width - 4, 6),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
      canvas.drawRRect(rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.75));
      canvas.drawCircle(Offset(b.rect.left + 12, b.rect.center.dy), 5.5, Paint()..color = Colors.white);
      final line = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(b.rect.left + 23, b.rect.center.dy - 4), Offset(b.rect.right - 7, b.rect.center.dy - 4), line);
      canvas.drawLine(Offset(b.rect.left + 23, b.rect.center.dy + 4), Offset(b.rect.right - 14, b.rect.center.dy + 4), line);
    }
    // Shatter chips
    for (final ch in chips) {
      final a = (1 - ch.age / 0.55).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromCenter(center: ch.pos, width: 7 * a, height: 5 * a),
        Paint()..color = ch.color.withValues(alpha: a),
      );
    }
    // Hero reacting dynamically on the paddle
    paintNeta(
      canvas,
      hero,
      Rect.fromLTWH(paddleX - 28, paddleY - 68, 56, 68),
      pose: hitFlash > 0.2 ? NetaPose.win : (moving ? NetaPose.run : NetaPose.idle),
      facingRight: facingRight,
      t: t,
    );
    // Plank paddle with hit glow
    final plank = RRect.fromRectAndRadius(
        Rect.fromLTWH(paddleX - paddleW / 2, paddleY + hitFlash * 4, paddleW, 14), const Radius.circular(7));
    canvas.drawRRect(plank, Paint()..color = hitFlash > 0.2 ? AppColors.accent : const Color(0xFFB07D4F));
    canvas.drawRRect(plank, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = hitFlash > 0.2 ? Colors.white : const Color(0xFF7A4E26));
    // Ball motion trail
    for (var i = 0; i < trail.length; i++) {
      final f = (i + 1) / (trail.length + 1);
      canvas.drawCircle(trail[i], 8 * f,
          Paint()..color = AppColors.accent.withValues(alpha: 0.35 * f));
    }
    // Ball (cricket ball)
    canvas.drawCircle(ball, 9, Paint()..color = Colors.white);
    canvas.drawCircle(ball, 9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = AppColors.danger);
    canvas.drawArc(Rect.fromCircle(center: ball, radius: 6), -1.1, 2.2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = AppColors.danger);
    if (!launched) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Tap / Space to launch!',
          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((kWallW - tp.width) / 2, kWallH - 120));
    }
    canvas.restore();
    canvas.drawRRect(board, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(covariant _WallPainter old) => true;
}
