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

const double kSixW = 400, kSixH = 560;
const double kIdealTiming = 0.85;

enum ShotKind { perfectSix, six, four, runs, dot, bowled, caught }

class ShotResult {
  final ShotKind kind;
  final int runs;
  final int distance; // metres, sixes only
  final String label;
  const ShotResult(this.kind, this.runs, this.distance, this.label);
}

/// Pure timing judge: [progress] 0..1 of ball travel, ideal at [kIdealTiming].
ShotResult judgeShot(double progress, Random rng) {
  final diff = (progress - kIdealTiming).abs();
  if (diff <= 0.035) {
    final d = 92 + rng.nextInt(22);
    return ShotResult(ShotKind.perfectSix, 6, d, 'PERFECT SIX! $d metres!');
  }
  if (diff <= 0.08) {
    final d = 72 + rng.nextInt(18);
    return ShotResult(ShotKind.six, 6, d, 'SIX! $d metres — stadium ke bahar!');
  }
  if (diff <= 0.13) return const ShotResult(ShotKind.four, 4, 0, 'FOUR! Boundary tak gaya!');
  if (diff <= 0.19) {
    final r = 2 + rng.nextInt(2);
    return ShotResult(ShotKind.runs, r, 0, '$r runs — achhi running!');
  }
  if (diff <= 0.26) return const ShotResult(ShotKind.runs, 1, 0, '1 run — strike rotate');
  if (progress > kIdealTiming) {
    return const ShotResult(ShotKind.bowled, 0, 0, 'BOWLED! Bahut late swing!');
  }
  return const ShotResult(ShotKind.caught, 0, 0, 'CAUGHT! Bahut jaldi swing!');
}

enum _Phase { ready, bowling, result, over }

class SixerChallengeView extends StatefulWidget {
  const SixerChallengeView({super.key});
  @override
  State<SixerChallengeView> createState() => _SixerChallengeViewState();
}

class _SixerChallengeViewState extends State<SixerChallengeView> with SingleTickerProviderStateMixin {
  final _rng = Random();
  final _focus = FocusNode();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  NetaCharacter _hero = kCharacters.first;
  NetaCharacter _bowler = kCharacters[4];
  _Phase _phase = _Phase.ready;
  double _progress = 0, _phaseT = 0, _t = 0, _swingT = 9;
  int _balls = 0, _wickets = 0, _runs = 0, _distance = 0, _sixes = 0;
  ShotResult? _lastShot;
  bool _paused = false, _submitted = false;

  static const int _maxBalls = 10, _maxWickets = 3;
  int get _score => _runs * 10 + _distance;
  double get _ballDuration => max(0.85, 1.55 - _balls * 0.07); // seconds, gets quicker

  @override
  void initState() {
    super.initState();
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

  void _restart() {
    setState(() {
      _balls = 0;
      _wickets = 0;
      _runs = 0;
      _distance = 0;
      _sixes = 0;
      _lastShot = null;
      _phase = _Phase.ready;
      _phaseT = 0;
      _paused = false;
      _submitted = false;
      _bowler = kCharacters[_rng.nextInt(kCharacters.length)];
    });
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!mounted || dt <= 0 || dt > 0.05 || _paused) return;
    _t += dt;
    _swingT += dt;
    _phaseT += dt;
    switch (_phase) {
      case _Phase.ready:
        if (_phaseT > 1.1) {
          _phase = _Phase.bowling;
          _phaseT = 0;
          _progress = 0;
          _sfx('whoosh');
        }
      case _Phase.bowling:
        _progress = (_phaseT / _ballDuration).clamp(0.0, 1.0);
        if (_progress >= 1.0) {
          _resolve(const ShotResult(ShotKind.bowled, 0, 0, 'BOWLED! Swing hi nahi kiya!'));
        }
      case _Phase.result:
        if (_phaseT > 1.9) {
          if (_balls >= _maxBalls || _wickets >= _maxWickets) {
            _finish();
          } else {
            _phase = _Phase.ready;
            _phaseT = 0;
            _progress = 0;
          }
        }
      case _Phase.over:
        break;
    }
    setState(() {});
  }

  void _swing() {
    if (_paused || _phase != _Phase.bowling) return;
    _swingT = 0;
    if (_progress < 0.45) {
      _sfx('whoosh'); // wild early whiff — ball still coming, swing again!
      setState(() {});
      return;
    }
    _sfx('hit');
    _resolve(judgeShot(_progress, _rng));
  }

  void _resolve(ShotResult shot) {
    _lastShot = shot;
    _balls++;
    _runs += shot.runs;
    _distance += shot.distance;
    if (shot.kind == ShotKind.six || shot.kind == ShotKind.perfectSix) {
      _sixes++;
      _sfx('cheer');
    } else if (shot.kind == ShotKind.four) {
      _sfx('coin');
    } else if (shot.kind == ShotKind.bowled || shot.kind == ShotKind.caught) {
      _wickets++;
      _sfx('whistle');
    }
    _phase = _Phase.result;
    _phaseT = 0;
    setState(() {});
  }

  void _finish() {
    _phase = _Phase.over;
    _sfx(_runs >= 30 ? 'win' : 'gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('sixer_challenge', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['sixer_challenge'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space) {
      _swing();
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
    final ballsLeft = _maxBalls - _balls;
    return GameShell(
      title: 'Sixer Challenge',
      hud: [
        _chip(Icons.sports_cricket, '$_runs/$_wickets'),
        _chip(Icons.sports_baseball, '$ballsLeft balls'),
        _chip(Icons.star, '$_score'),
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
                      const Padding(
                        padding: EdgeInsets.only(right: 6, top: 10),
                        child: Text('Batsman:', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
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
                              child: NetaAvatar(character: c, size: 34, pose: NetaPose.bat),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: _swing,
                    behavior: HitTestBehavior.opaque,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _SixPainter(
                        hero: _hero,
                        bowler: _bowler,
                        phase: _phase,
                        progress: _progress,
                        phaseT: _phaseT,
                        t: _t,
                        swingT: _swingT,
                        lastShot: _lastShot,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _swing,
                      icon: const Icon(Icons.sports_cricket),
                      label: const Text('SWING! (Space / tap)'),
                    ),
                  ),
                ),
              ],
            ),
            if (_phase == _Phase.result && _lastShot != null)
              Positioned(
                top: 64,
                left: 16,
                right: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: _lastShot!.runs >= 6
                          ? AppColors.accent
                          : _lastShot!.runs > 0
                              ? AppColors.secondary
                              : AppColors.danger,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.3), blurRadius: 12)],
                    ),
                    child: Text(
                      _lastShot!.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _lastShot!.runs >= 6 ? AppColors.ink : Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            if (_paused && _phase != _Phase.over)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Paused', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: () => setState(() => _paused = false), child: const Text('Resume')),
                  ]),
                ),
              ),
            if (_phase == _Phase.over)
              Center(
                child: GameOverPanel(
                  title: _runs >= 36 ? 'Century Mood! 🏏' : 'Innings Khatam!',
                  score: _score,
                  best: _best,
                  subtitle: '$_runs runs · $_sixes sixes · longest shots $_distance m total',
                  onRestart: _restart,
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

class _SixPainter extends CustomPainter {
  final NetaCharacter hero, bowler;
  final _Phase phase;
  final double progress, phaseT, t, swingT;
  final ShotResult? lastShot;
  const _SixPainter({
    required this.hero,
    required this.bowler,
    required this.phase,
    required this.progress,
    required this.phaseT,
    required this.t,
    required this.swingT,
    required this.lastShot,
  });

  // Ball travels from bowler hand (top) to crease (bottom).
  Offset get _ballPos {
    if (phase == _Phase.result && lastShot != null && lastShot!.runs >= 4) {
      final k = (phaseT / 1.2).clamp(0.0, 1.0);
      return Offset.lerp(const Offset(215, 438), const Offset(330, 60), Curves.easeOut.transform(k))!;
    }
    final p = phase == _Phase.bowling ? progress : (phase == _Phase.result ? 1.0 : 0.0);
    final x = 200 + sin(p * 2.2) * 6; // a hint of swing
    final y = 168 + (438 - 168) * p;
    // Bounce dip around p=0.72
    final bounce = p > 0.6 ? -sin((p - 0.6) / 0.4 * pi) * 16 : 0.0;
    return Offset(x, y + bounce);
  }

  double get _ballR {
    if (phase == _Phase.result && lastShot != null && lastShot!.runs >= 4) return 7;
    final p = phase == _Phase.bowling ? progress : 0.0;
    return 4 + p * 10;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / kSixW, size.height / kSixH);
    canvas.translate((size.width - kSixW * scale) / 2, (size.height - kSixH * scale) / 2);
    canvas.scale(scale);
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, kSixW, kSixH), const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(board);
    // Stadium sky gradient + floodlight cones
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kSixW, 190),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1F3B73), Color(0xFF5FA8D3)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(0, 0, kSixW, 190)),
    );
    for (final fx in [36.0, 364.0]) {
      final beam = Path()
        ..moveTo(fx, 40)
        ..lineTo(fx == 36.0 ? 220 : 180, 480)
        ..lineTo(fx == 36.0 ? 90 : 310, 480)
        ..close();
      canvas.drawPath(beam, Paint()..color = const Color(0xFFFFF6C9).withValues(alpha: 0.08));
    }
    canvas.drawRect(const Rect.fromLTWH(0, 58, kSixW, 92), Paint()..color = const Color(0xFF2D2754));
    final crowdColors = [AppColors.accent, Colors.white, AppColors.primary, const Color(0xFF8ED8F2)];
    final celebrating = phase == _Phase.result && lastShot != null && lastShot!.runs >= 4;
    for (var row = 0; row < 5; row++) {
      for (var i = 0; i < 26; i++) {
        final bob = sin(t * (celebrating ? 16 : 5) + i * 1.3 + row).abs() * (celebrating ? 5.5 : 2.2);
        canvas.drawCircle(
          Offset(10 + i * 15.2, 72 + row * 16 - bob),
          4.4,
          Paint()..color = crowdColors[(i + row) % crowdColors.length],
        );
      }
    }
    // Floodlights
    for (final fx in [36.0, 364.0]) {
      canvas.drawLine(Offset(fx, 150), Offset(fx, 40),
          Paint()
            ..color = AppColors.ink
            ..strokeWidth = 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(fx, 34), width: 44, height: 24), const Radius.circular(5)),
        Paint()..color = AppColors.ink,
      );
      for (var i = 0; i < 4; i++) {
        canvas.drawCircle(Offset(fx - 15 + i * 10, 34), 3.6, Paint()..color = const Color(0xFFFFF6C9));
      }
    }
    // Outfield + pitch trapezoid
    canvas.drawRect(const Rect.fromLTWH(0, 150, kSixW, kSixH - 150), Paint()..color = const Color(0xFF4E9B47));
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(i * 80, 150, 40, kSixH - 150),
          Paint()..color = Colors.white.withValues(alpha: 0.05));
    }
    final pitch = Path()
      ..moveTo(168, 168)
      ..lineTo(232, 168)
      ..lineTo(282, 520)
      ..lineTo(118, 520)
      ..close();
    canvas.drawPath(pitch, Paint()..color = const Color(0xFFE3C188));
    canvas.drawPath(pitch, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.7));
    // Crease lines
    final crease = Paint()
      ..color = Colors.white
      ..strokeWidth = 3;
    canvas.drawLine(const Offset(158, 196), const Offset(242, 196), crease);
    canvas.drawLine(const Offset(112, 470), const Offset(288, 470), crease);
    // Timing zone hint near crease
    canvas.drawRect(const Rect.fromLTWH(150, 414, 100, 34),
        Paint()..color = AppColors.accent.withValues(alpha: 0.28));

    // Bowler (small, far end) clearly behind far stumps, running straight in
    final bowlerRun = phase == _Phase.ready ? sin(t * 10).abs() * -8 : (phase == _Phase.bowling ? progress * 14 : 0.0);
    paintNeta(canvas, bowler, Rect.fromLTWH(200 - 27, 96 + bowlerRun, 54, 72),
        pose: phase == _Phase.bowling ? NetaPose.punch : NetaPose.run, facingRight: false, t: t);
    // Far stumps
    _stumps(canvas, const Offset(200, 182), 0.55);
    // Near stumps centered clearly on the crease
    _stumps(canvas, const Offset(200, 488), 1.0);
    // Batsman positioned cleanly beside the stumps (never covering them!)
    final swinging = swingT < 0.45;
    final batPose = celebrating
        ? NetaPose.win
        : (swinging ? NetaPose.punch : NetaPose.bat);
    paintNeta(canvas, hero, const Rect.fromLTWH(68, 354, 102, 138),
        pose: batPose, facingRight: true, t: swinging ? swingT * 4 : t);
    // Bat swing arc with bright smear
    if (swinging) {
      final k = swingT / 0.45;
      final angle = -2.2 + k * 2.8;
      final hand = const Offset(158, 428);
      final tip = hand + Offset(cos(angle) * 82, sin(angle) * 82);
      canvas.drawArc(Rect.fromCircle(center: hand, radius: 82), -2.2, k * 2.8, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10
            ..strokeCap = StrokeCap.round
            ..color = AppColors.accent.withValues(alpha: 0.45 * (1 - k)));
      canvas.drawLine(hand, tip,
          Paint()
            ..color = const Color(0xFFD9A45B)
            ..strokeWidth = 13
            ..strokeCap = StrokeCap.round);
    }
    // Live timing bar along right edge of pitch during bowling
    if (phase == _Phase.bowling) {
      const bx = 342.0, by = 220.0, bw = 18.0, bh = 210.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(bx, by, bw, bh), const Radius.circular(9)),
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
      // Sweet spot green/gold band around kIdealTiming
      final idealY = by + bh * kIdealTiming;
      canvas.drawRect(
        Rect.fromCenter(center: Offset(bx + bw / 2, idealY), width: bw - 4, height: bh * 0.16),
        Paint()..color = AppColors.accent.withValues(alpha: 0.85),
      );
      // Moving ball marker
      final my = by + bh * progress;
      canvas.drawCircle(Offset(bx + bw / 2, my), 10, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(bx + bw / 2, my), 6, Paint()..color = AppColors.danger);
    }
    // Confetti burst on boundary / six!
    if (celebrating) {
      final colors = [AppColors.accent, AppColors.primary, Colors.white, const Color(0xFF4CC9F0)];
      for (var i = 0; i < 20; i++) {
        final a = i / 20 * pi * 2 + phaseT * 2;
        final d = 30 + phaseT * 140;
        final p = Offset(200 + cos(a) * d, 190 + sin(a) * d * 0.6);
        canvas.drawCircle(p, 5 * (1 - (phaseT / 1.9).clamp(0.0, 1.0)),
            Paint()..color = colors[i % colors.length]);
      }
    }
    // Ball + motion trail + shadow
    if (phase != _Phase.ready) {
      final bp = _ballPos;
      if (phase == _Phase.result && lastShot != null && lastShot!.runs >= 4) {
        for (var i = 1; i <= 5; i++) {
          final tk = ((phaseT - i * 0.04) / 1.2).clamp(0.0, 1.0);
          final tp = Offset.lerp(const Offset(215, 438), const Offset(330, 60), Curves.easeOut.transform(tk))!;
          canvas.drawCircle(tp, (_ballR - i * 0.8).clamp(2.0, 8.0),
              Paint()..color = AppColors.accent.withValues(alpha: 0.45 - i * 0.08));
        }
      }
      canvas.drawOval(
        Rect.fromCenter(center: Offset(bp.dx, min(bp.dy + 26, 500)), width: _ballR * 1.7, height: _ballR * 0.55),
        Paint()..color = Colors.black.withValues(alpha: 0.22),
      );
      canvas.drawCircle(bp, _ballR, Paint()..color = Colors.white);
      canvas.drawCircle(bp, _ballR, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = AppColors.danger);
      canvas.drawArc(Rect.fromCircle(center: bp, radius: _ballR * 0.66), -1.1, 2.2, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = AppColors.danger);
    } else {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Bowler aa raha hai… ready!',
          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((kSixW - tp.width) / 2, 240));
    }
    canvas.restore();
    canvas.drawRRect(board, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink);
  }

  void _stumps(Canvas canvas, Offset base, double s) {
    final p = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 5 * s
      ..strokeCap = StrokeCap.round;
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(base.translate(i * 11 * s, 0), base.translate(i * 11 * s, -34 * s), p);
    }
  }

  @override
  bool shouldRepaint(covariant _SixPainter old) => true;
}
