import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class SansadSprintView extends StatefulWidget {
  const SansadSprintView({super.key});
  @override
  State<SansadSprintView> createState() => _State();
}

class _Thing {
  final int lane;
  final double dist;
  final int kind; // 0 barricade(jump) 1 banner(slide) 2 block(switch) 3 coin 4 shield
  bool done = false;
  _Thing(this.lane, this.dist, this.kind);
}

class _State extends State<SansadSprintView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  int _sel = 3;
  bool _started = false, _paused = false, _over = false, _submitted = false;
  bool _shield = false;
  double _t = 0, _dist = 0, _speed = 11, _laneX = 1, _jumpY = 0, _vy = 0;
  double _slideT = 0, _nextSpawn = 40, _shake = 0, _invuln = 0;
  int _lane = 1, _coins = 0, _score = 0, _best = 0;
  final List<_Thing> _things = [];

  @override
  void initState() {
    super.initState();
    _best = bestFor('sansad_sprint');
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _setPaused(bool v) {
    if (_over || !_started) return;
    setState(() => _paused = v);
    if (v) {
      _ticker.stop();
    } else {
      _last = null;
      if (!_ticker.isActive) _ticker.start();
      _focus.requestFocus();
    }
  }

  void _start() {
    _things.clear();
    _dist = 0; _speed = 11; _lane = 1; _laneX = 1; _jumpY = 0; _vy = 0;
    _slideT = 0; _coins = 0; _nextSpawn = 42; _shield = false; _invuln = 0;
    _started = true; _over = false; _submitted = false; _paused = false;
    playSfx('whistle');
    setState(() {});
    _focus.requestFocus();
  }

  void _end() {
    _over = true;
    _score = _dist.round() * 2 + _coins * 25;
    playSfx('crash');
    playSfx('gameover');
    if (!_submitted) {
      _submitted = true;
      submitGameScore('sansad_sprint', _score);
      _best = math.max(_best, _score);
    }
    setState(() {});
  }

  void _move(int d) {
    if (!_started || _over || _paused) return;
    final nl = (_lane + d).clamp(0, 2);
    if (nl != _lane) {
      _lane = nl;
      playSfx('whoosh');
    }
  }

  void _jump() {
    if (!_started || _over || _paused || _jumpY > 0) return;
    _vy = 5.6;
    _jumpY = 0.01;
    _slideT = 0;
    playSfx('jump');
  }

  void _slide() {
    if (!_started || _over || _paused) return;
    if (_jumpY > 0) {
      _vy = -9; // slam down
    }
    _slideT = 0.65;
    playSfx('whoosh');
  }

  void _tick(Duration elapsed) {
    final dt = _last == null
        ? 0.016
        : math.min(0.05, (elapsed - _last!).inMicroseconds / 1e6);
    _last = elapsed;
    if (!mounted || _paused) return;
    _t += dt;
    if (_started && !_over) {
      _speed = math.min(30, _speed + dt * 0.32); // difficulty ramp
      _dist += _speed * dt;
      _laneX += (_lane - _laneX) * math.min(1, dt * 10);
      if (_jumpY > 0 || _vy > 0) {
        _jumpY += _vy * dt;
        _vy -= 15 * dt;
        if (_jumpY <= 0) {
          _jumpY = 0;
          _vy = 0;
        }
      }
      _slideT = math.max(0, _slideT - dt);
      _invuln = math.max(0, _invuln - dt);
      _shake = math.max(0, _shake - dt * 2.5);
      // spawn rows: obstacles in 1-2 lanes (always a way through) + coins
      while (_nextSpawn < _dist + 150) {
        final lanes = [0, 1, 2]..shuffle(_rnd);
        final nObs = _dist > 350 && _rnd.nextDouble() < 0.55 ? 2 : 1;
        for (var i = 0; i < nObs; i++) {
          _things.add(_Thing(lanes[i], _nextSpawn, _rnd.nextInt(3)));
        }
        // coin trail in a free lane
        if (_rnd.nextDouble() < 0.75) {
          for (var i = 0; i < 4; i++) {
            _things.add(_Thing(lanes[2], _nextSpawn + 4 + i * 3.5, 3));
          }
        }
        if (_rnd.nextDouble() < 0.045) {
          _things.add(_Thing(lanes[2], _nextSpawn + 10, 4)); // shield
        }
        _nextSpawn += math.max(17, 30 - _speed * 0.45) + _rnd.nextDouble() * 8;
      }
      for (final th in _things) {
        if (th.done) continue;
        final rel = th.dist - _dist;
        if (rel < -3) {
          th.done = true;
          continue;
        }
        if (rel.abs() < 1.1 && (_laneX - th.lane).abs() < 0.5) {
          if (th.kind == 3) {
            th.done = true;
            _coins++;
            playSfx('coin');
          } else if (th.kind == 4) {
            th.done = true;
            _shield = true;
            playSfx('select');
          } else {
            final cleared = switch (th.kind) {
              0 => _jumpY > 0.55, // barricade: jump
              1 => _slideT > 0, // banner: slide
              _ => false, // block: must switch lane
            };
            if (!cleared && _invuln <= 0) {
              th.done = true;
              if (_shield) {
                _shield = false;
                _invuln = 1.4;
                _shake = 0.8;
                playSfx('block');
              } else {
                _shake = 1;
                _end();
                break;
              }
            } else if (cleared) {
              th.done = true;
            }
          }
        }
      }
      _things.removeWhere((th) => th.done && th.dist < _dist - 8);
    }
    if (mounted) setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.handled;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) _move(-1);
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) _move(1);
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW || k == LogicalKeyboardKey.space) _jump();
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) _slide();
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) _setPaused(!_paused);
    if (!_started && k == LogicalKeyboardKey.enter) _start();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final liveScore = _dist.round() * 2 + _coins * 25;
    return GameShell(
      title: 'Sansad Sprint',
      onPause: _started && !_over ? () => _setPaused(true) : null,
      onRestart: _started ? _start : null,
      hud: [
        HudChip(icon: Icons.star, label: '$liveScore'),
        HudChip(icon: Icons.emoji_events, label: 'Best $_best', color: Colors.white),
      ],
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragEnd: (d) {
                          if ((d.primaryVelocity ?? 0).abs() > 100) {
                            _move(d.primaryVelocity! > 0 ? 1 : -1);
                          }
                        },
                        onVerticalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          if (v < -100) _jump();
                          if (v > 100) _slide();
                        },
                        onTap: _jump,
                        child: CustomPaint(
                          painter: _RunnerPainter(
                            ch: kCharacters[_sel],
                            laneX: _laneX,
                            jumpY: _jumpY,
                            sliding: _slideT > 0,
                            dist: _dist,
                            things: _things,
                            t: _t,
                            shake: _shake,
                            shield: _shield,
                            running: _started && !_over,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: HudChip(
                        icon: Icons.directions_run,
                        label: '${_dist.floor()}m',
                        color: AppColors.ink),
                  ),
                  Positioned(
                    top: 10,
                    right: 12,
                    child: HudChip(
                        icon: Icons.monetization_on,
                        label: 'Votes $_coins${_shield ? '  🛡' : ''}',
                        color: AppColors.ink),
                  ),
                  if (!_started) _selectOverlay(),
                  if (_paused)
                    PauseOverlay(onResume: () => _setPaused(false), onRestart: () {
                      _setPaused(false);
                      _start();
                    }),
                  if (_over)
                    GameOverPanel(
                      title: 'Thak Gaye, Neta Ji!',
                      score: _score,
                      best: _best,
                      subtitle: '${_dist.floor()}m dauda · $_coins vote coins',
                      onRestart: () => setState(() {
                        _started = false;
                        _over = false;
                      }),
                    ),
                ],
              ),
            ),
            _controls(),
          ],
        ),
      ),
    );
  }

  Widget _selectOverlay() {
    final ch = kCharacters[_sel];
    return Positioned.fill(
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.45),
        child: Center(
          child: SingleChildScrollView(
            child: Card(
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Runner Chuno!',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        for (var i = 0; i < kCharacters.length; i++)
                          GestureDetector(
                            onTap: () {
                              playCharacterSound(kCharacters[i].id);
                              setState(() => _sel = i);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: i == _sel ? AppColors.primary : Colors.transparent,
                                    width: 3),
                              ),
                              child: NetaAvatar(character: kCharacters[i], size: 54),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('${ch.name} — “${ch.catchphrase}”',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const Text(
                        '←/→ lane · ↑ jump · ↓ slide · swipe bhi chalega\nBarricade = koodo, Banner = slide, Bada block = lane badlo!\nVote coins ikatthe karo, speed badhti jayegi!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.directions_run),
                        label: const Text('START SPRINT')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    Widget btn(IconData icon, String label, VoidCallback onTap,
        [Color color = AppColors.ink]) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTapDown: (_) => onTap(),
            child: Container(
              height: 58,
              decoration:
                  BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 24),
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
      child: Row(
        children: [
          btn(Icons.arrow_left, 'LEFT', () => _move(-1)),
          btn(Icons.arrow_upward, 'JUMP', _jump, AppColors.primary),
          btn(Icons.arrow_downward, 'SLIDE', _slide, AppColors.secondary),
          btn(Icons.arrow_right, 'RIGHT', () => _move(1)),
        ],
      ),
    );
  }
}

class _RunnerPainter extends CustomPainter {
  final NetaCharacter ch;
  final double laneX, jumpY, dist, t, shake;
  final List<_Thing> things;
  final bool sliding, shield, running;
  const _RunnerPainter({
    required this.ch,
    required this.laneX,
    required this.jumpY,
    required this.dist,
    required this.things,
    required this.t,
    required this.shake,
    required this.sliding,
    required this.shield,
    required this.running,
  });

  double _yFrac(double rel) {
    final f = (1 - rel / 95).clamp(0.0, 1.0);
    return math.pow(f, 1.65).toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    if (shake > 0) canvas.translate(math.sin(t * 65) * shake * 8, 0);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFF28609A), Color(0xFF7ED3F7), Color(0xFFFFE5B4)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(Offset.zero & size));
    final horizon = h * 0.21;
    // warm glowing sun + clouds
    final sunPos = Offset(w * 0.80, h * 0.09);
    canvas.drawCircle(
      sunPos,
      72,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFF5C2).withValues(alpha: 0.65), Colors.transparent],
        ).createShader(Rect.fromCircle(center: sunPos, radius: 72)),
    );
    canvas.drawCircle(sunPos, 24, Paint()..color = const Color(0xFFFFF8DC));
    for (var i = 0; i < 4; i++) {
      final cx = ((i * w * 0.31 - t * (10 + i * 2)) % (w + 130)) - 65;
      final cy = h * (0.055 + (i % 2) * 0.045);
      final cl = Paint()..color = Colors.white.withValues(alpha: 0.56);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 88, height: 22), cl);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx + 22, cy - 8), width: 48, height: 18), cl);
    }
    // parliament-style dome silhouette (generic civic building) with warm depth
    final dome = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFC99B72), Color(0xFF8C6245)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(w * 0.28, horizon - 90, w * 0.44, 90));
    canvas.drawRect(Rect.fromLTWH(w * 0.30, horizon - 34, w * 0.40, 34), dome);
    canvas.drawArc(
        Rect.fromCenter(center: Offset(w / 2, horizon - 34), width: w * 0.22, height: 64),
        math.pi, math.pi, true, dome);
    canvas.drawRect(Rect.fromLTWH(w / 2 - 2, horizon - 88, 4, 24), dome);
    // fluttering flag on dome
    final fwave = math.sin(t * 7) * 4;
    final domeFlag = Path()
      ..moveTo(w / 2 + 2, horizon - 88)
      ..lineTo(w / 2 + 24, horizon - 82 + fwave)
      ..lineTo(w / 2 + 2, horizon - 74)
      ..close();
    canvas.drawPath(domeFlag, Paint()..color = AppColors.primary);
    for (var i = 0; i < 7; i++) {
      canvas.drawRect(
          Rect.fromLTWH(w * 0.33 + i * w * 0.055, horizon - 28, 7, 28),
          Paint()..color = Colors.white.withValues(alpha: 0.62));
    }
    // shaded lush lawns
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, w, h - horizon),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF3E8E5A), Color(0xFF66B96E), Color(0xFF327044)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    final trackTopW = w * 0.26, trackBotW = w * 0.98;
    double half(double yFrac) => (trackTopW + (trackBotW - trackTopW) * yFrac) / 2;
    final track = Path()
      ..moveTo(w / 2 - trackTopW / 2, horizon)
      ..lineTo(w / 2 + trackTopW / 2, horizon)
      ..lineTo(w / 2 + trackBotW / 2, h)
      ..lineTo(w / 2 - trackBotW / 2, h)
      ..close();
    canvas.drawPath(
      track,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFD6865B), Color(0xFFB55635), Color(0xFF8C3F24)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    for (var i = 0; i < 20; i++) {
      final seg = ((i * 7 - dist % 7) / 140).clamp(0.0, 1.0);
      final yFrac = math.pow(seg, 1.6).toDouble();
      final y = horizon + yFrac * (h - horizon);
      final hf = half(yFrac);
      // lane lines + edge curbs
      for (final side in [-1, 1]) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 + side * hf - 4, y, 8, 3 + yFrac * 15),
            Paint()..color = (i + (dist ~/ 7)).isEven ? Colors.white : AppColors.accent);
      }
      for (final div in [-1 / 3, 1 / 3]) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 + div * hf - 2, y, 4, 3 + yFrac * 13),
            Paint()..color = Colors.white.withValues(alpha: 0.88));
      }
      for (final side in [-1, 1]) {
        final tx = w / 2 + side * (hf + 16 + yFrac * 32);
        final ts = 0.3 + yFrac;
        canvas.drawOval(Rect.fromCenter(center: Offset(tx, y + 2), width: 22 * ts, height: 6 * ts),
            Paint()..color = Colors.black.withValues(alpha: 0.22));
        canvas.drawRect(Rect.fromLTWH(tx - 2.5 * ts, y - 24 * ts, 5 * ts, 26 * ts),
            Paint()..color = const Color(0xFF6B3E1B));
        canvas.drawCircle(Offset(tx, y - 34 * ts), 18 * ts,
            Paint()..color = const Color(0xFF22692B));
        canvas.drawCircle(Offset(tx - 5 * ts, y - 40 * ts), 11 * ts,
            Paint()..color = const Color(0xFF47A84E));
      }
    }
    // subtle speed streaks when sprinting
    if (running) {
      final sp = Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final phase = ((t * (3.0 + i * 0.18) + i * 0.37) % 1.0);
        final side = i.isEven ? -1.0 : 1.0;
        final sx = w / 2 + side * (trackTopW * 0.55 + phase * w * 0.44);
        final sy = horizon + phase * (h - horizon);
        canvas.drawLine(Offset(sx, sy), Offset(sx + side * 20 * phase, sy + 28 * phase), sp);
      }
    }
    Offset posFor(int lane, double rel) {
      final yFrac = _yFrac(rel);
      final y = horizon + yFrac * (h - horizon);
      return Offset(w / 2 + (lane - 1) * (half(yFrac) * 2 / 3), y);
    }

    final sorted = things.where((th) => th.dist - dist > -4 && th.dist - dist < 95).toList()
      ..sort((a, b) => b.dist.compareTo(a.dist));
    for (final th in sorted) {
      final rel = th.dist - dist;
      final pos = posFor(th.lane, rel);
      final s = 0.22 + _yFrac(rel) * 1.15;
      switch (th.kind) {
        case 0: // barricade — jump
          final bw = 96 * s, bh = 46 * s;
          for (final dx in [-0.4, 0.4]) {
            canvas.drawRect(
                Rect.fromCenter(
                    center: pos + Offset(dx * bw, -bh * 0.25), width: 8 * s, height: bh * 0.55),
                Paint()..color = const Color(0xFF6B7280));
          }
          canvas.save();
          canvas.clipRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: pos + Offset(0, -bh * 0.62), width: bw, height: bh * 0.52),
              Radius.circular(5 * s)));
          canvas.drawRect(
              Rect.fromCenter(center: pos + Offset(0, -bh * 0.62), width: bw, height: bh * 0.52),
              Paint()..color = Colors.white);
          for (var i = -2; i < 5; i++) {
            final stripe = Path()
              ..moveTo(pos.dx - bw / 2 + i * 26 * s, pos.dy - bh * 0.36)
              ..lineTo(pos.dx - bw / 2 + i * 26 * s + 15 * s, pos.dy - bh * 0.88)
              ..lineTo(pos.dx - bw / 2 + i * 26 * s + 28 * s, pos.dy - bh * 0.88)
              ..lineTo(pos.dx - bw / 2 + i * 26 * s + 13 * s, pos.dy - bh * 0.36)
              ..close();
            canvas.drawPath(stripe, Paint()..color = AppColors.primary);
          }
          canvas.restore();
          _label(canvas, 'KOODO ↑', pos + Offset(0, -bh - 12 * s), 13 * s);
        case 1: // overhead banner — slide
          final bw = 104 * s;
          for (final dx in [-0.48, 0.48]) {
            canvas.drawRect(
                Rect.fromCenter(
                    center: pos + Offset(dx * bw, -52 * s), width: 7 * s, height: 104 * s),
                Paint()..color = const Color(0xFF6B4A2B));
          }
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: pos + Offset(0, -86 * s), width: bw, height: 40 * s),
                  Radius.circular(6 * s)),
              Paint()..color = AppColors.secondary);
          _label(canvas, 'SLIDE ↓', pos + Offset(0, -86 * s), 17 * s, Colors.white);
        case 2: // big block — switch lane
          final bw = 88 * s, bh = 108 * s;
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(center: pos + Offset(0, -bh / 2), width: bw, height: bh),
                  Radius.circular(8 * s)),
              Paint()..color = const Color(0xFF8D6E63));
          for (var r = 0; r < 4; r++) {
            canvas.drawLine(
                pos + Offset(-bw / 2, -bh + r * bh / 4 + bh / 8),
                pos + Offset(bw / 2, -bh + r * bh / 4 + bh / 8),
                Paint()
                  ..color = Colors.black.withValues(alpha: 0.22)
                  ..strokeWidth = 2.5 * s);
          }
          _label(canvas, '✋', pos + Offset(0, -bh * 0.62), 34 * s);
          _label(canvas, 'LANE BADLO', pos + Offset(0, -bh - 12 * s), 13 * s);
        case 3: // vote coin
          final bob = math.sin(t * 5 + th.dist) * 4 * s;
          final ctr = pos + Offset(0, -30 * s + bob);
          final squish = 0.35 + 0.65 * math.cos(t * 4 + th.dist).abs();
          canvas.drawOval(
              Rect.fromCenter(center: ctr, width: 34 * s * squish, height: 34 * s),
              Paint()..color = AppColors.accent);
          canvas.drawOval(
              Rect.fromCenter(center: ctr, width: 26 * s * squish, height: 26 * s),
              Paint()..color = const Color(0xFFFFD54F));
          _label(canvas, '✓', ctr, 19 * s, AppColors.ink);
        case 4: // shield pickup
          final ctr = pos + Offset(0, -36 * s + math.sin(t * 4) * 4 * s);
          canvas.drawCircle(ctr, 24 * s,
              Paint()..color = const Color(0xFF2E7FC2).withValues(alpha: 0.3));
          _label(canvas, '🛡', ctr, 34 * s);
      }
    }
    // player
    final yFracP = _yFrac(0);
    final groundY = horizon + yFracP * (h - horizon) - 6;
    final px = w / 2 + (laneX - 1) * (half(yFracP) * 2 / 3);
    final fh = sliding ? 96.0 : 148.0;
    final lift = jumpY * 78;
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(px, groundY + 4),
            width: 74 * (1 - jumpY * 0.35),
            height: 14),
        Paint()..color = Colors.black.withValues(alpha: 0.3));
    if (shield) {
      canvas.drawCircle(Offset(px, groundY - fh / 2 - lift), fh * 0.62,
          Paint()
            ..color = const Color(0xFF2E7FC2).withValues(alpha: 0.22)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5);
    }
    paintNeta(
      canvas,
      ch,
      Rect.fromLTWH(px - fh * 0.36, groundY - fh - lift, fh * 0.72, fh),
      pose: jumpY > 0
          ? NetaPose.jump
          : sliding
              ? NetaPose.duck
              : running
                  ? NetaPose.run
                  : NetaPose.idle,
      t: t,
    );
    canvas.restore();
  }

  void _label(Canvas canvas, String s, Offset c, double size,
      [Color col = AppColors.ink]) {
    if (size < 7) return;
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(fontSize: size, color: col, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_RunnerPainter old) => true;
}
