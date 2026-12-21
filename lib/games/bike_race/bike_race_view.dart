import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class BikeRallyView extends StatefulWidget {
  const BikeRallyView({super.key});
  @override
  State<BikeRallyView> createState() => _State();
}

class _Popup {
  double x, age = 0;
  final String text;
  final Color color;
  _Popup(this.x, this.text, this.color);
}
class _Obstacle {
  final double x; // -1..1
  final double dist;
  final int kind; // 0 pothole, 1 barricade
  bool judged = false;
  _Obstacle(this.x, this.dist, this.kind);
}

class _State extends State<BikeRallyView> with SingleTickerProviderStateMixin {
  static const _finish = 800.0;
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  int _sel = 4;
  bool _started = false, _paused = false, _over = false, _submitted = false;
  bool _wheelieHeld = false;
  final Set<LogicalKeyboardKey> _held = {};
  double _t = 0, _time = 0, _dist = 0, _speed = 0, _x = 0, _lean = 0;
  double _shake = 0, _invuln = 0, _nextSpawn = 55, _wheeliePts = 0;
  int _crashes = 0, _nearMiss = 0, _score = 0, _best = 0;
  final List<_Obstacle> _obs = [];
  final List<_Popup> _popups = [];
  double _dragLean = 0;

  @override
  void initState() {
    super.initState();
    _best = bestFor('bike_rally');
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
    _obs.clear();
    _popups.clear();
    _dist = 0; _speed = 0; _x = 0; _lean = 0; _dragLean = 0; _time = 0;
    _crashes = 0; _nearMiss = 0; _wheeliePts = 0; _nextSpawn = 55; _invuln = 0;
    _started = true; _over = false; _submitted = false; _paused = false;
    playSfx('engine');
    playSfx('whistle');
    setState(() {});
    _focus.requestFocus();
  }

  void _end(bool finished) {
    _over = true;
    _score = (_dist * 2).round() +
        _wheeliePts.round() +
        _nearMiss * 150 +
        (finished ? 1500 : 0) -
        _crashes * 200;
    _score = math.max(0, _score);
    playSfx(finished ? 'win' : 'gameover');
    if (!_submitted) {
      _submitted = true;
      submitGameScore('bike_rally', _score);
      _best = math.max(_best, _score);
    }
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final dt = _last == null
        ? 0.016
        : math.min(0.05, (elapsed - _last!).inMicroseconds / 1e6);
    _last = elapsed;
    if (!mounted || _paused) return;
    _t += dt;
    if (_started && !_over) {
      _time += dt;
      final wheelie = _wheelieHeld;
      final target = 30 + math.min(9, _dist / 110) + (wheelie ? 3 : 0);
      _speed += (target - _speed) * math.min(1, dt * 0.7);
      _dist += _speed * dt;
      if (wheelie && _speed > 14) _wheeliePts += dt * 60;
      // steering: smooth lean; wheelie makes it twitchier / weaker
      var steer = 0.0;
      if (_held.contains(LogicalKeyboardKey.arrowLeft) ||
          _held.contains(LogicalKeyboardKey.keyA) ||
          _touchDir < 0) {
        steer -= 1;
      }
      if (_held.contains(LogicalKeyboardKey.arrowRight) ||
          _held.contains(LogicalKeyboardKey.keyD) ||
          _touchDir > 0) {
        steer += 1;
      }
      final authority = wheelie ? 0.55 : 1.15;
      final targetLean = steer != 0 ? steer * 0.55 : _dragLean;
      _lean += (targetLean - _lean) * math.min(1, dt * 9);
      _dragLean *= math.max(0, 1 - dt * 8);
      _x = (_x + steer * authority * dt).clamp(-0.92, 0.92);
      _invuln = math.max(0, _invuln - dt);
      _shake = math.max(0, _shake - dt * 2.5);
      for (final p in _popups) {
        p.age += dt;
      }
      _popups.removeWhere((p) => p.age > 0.85);
      while (_nextSpawn < _dist + 240) {
        final spots = [-0.66, 0.0, 0.66]..shuffle(_rnd);
        _obs.add(_Obstacle(spots[0], _nextSpawn, _rnd.nextBool() ? 1 : 0));
        if (_rnd.nextDouble() < 0.45) {
          _obs.add(_Obstacle(spots[1], _nextSpawn + 3, _rnd.nextBool() ? 1 : 0));
        }
        _nextSpawn += 38 + _rnd.nextDouble() * 26 - math.min(12, _dist / 100);
      }
      for (final o in _obs) {
        if (o.judged) continue;
        final rel = o.dist - _dist;
        if (rel < -4) {
          o.judged = true;
          continue;
        }
        if (rel.abs() < 2.6) {
          final dx = (_x - o.x).abs();
          if (dx < 0.34 && _invuln <= 0) {
            o.judged = true;
            _crashes++;
            _speed = 8;
            _shake = 1;
            _invuln = 1.4;
            _popups.add(_Popup(_x, 'CRASH!', AppColors.danger));
            playSfx('crash');
            if (_crashes >= 3) {
              _end(false);
              break;
            }
          } else if (dx >= 0.34 && dx < 0.58) {
            o.judged = true;
            _nearMiss++;
            _popups.add(_Popup(_x, 'NEAR MISS! +150', AppColors.accent));
            playSfx('whoosh');
          }
        }
      }
      _obs.removeWhere((o) => o.judged && o.dist < _dist - 12);
      if (!_over && _dist >= _finish) _end(true);
    }
    if (mounted) setState(() {});
  }

  double _touchDir = 0;

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent) {
      _held.add(k);
      if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
        _wheelieHeld = true;
      }
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        _setPaused(!_paused);
      }
      if (!_started && (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space)) {
        _start();
      }
    } else if (e is KeyUpEvent) {
      _held.remove(k);
      if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
        _wheelieHeld = false;
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final lives = 3 - _crashes;
    return GameShell(
      title: 'Bike Rally Rush',
      onPause: _started && !_over ? () => _setPaused(true) : null,
      onRestart: _started ? _start : null,
      hud: [
        HudChip(icon: Icons.flag, label: '${_dist.floor()}/${_finish.floor()}m'),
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
                        onHorizontalDragUpdate: (d) {
                          if (!_started || _over || _paused) return;
                          final w = context.size?.width ?? 400;
                          _x = (_x + d.delta.dx / w * 2.6).clamp(-0.92, 0.92);
                          _dragLean = (d.delta.dx * 0.06).clamp(-0.65, 0.65);
                        },
                        child: CustomPaint(
                          painter: _BikePainter(
                            rider: kCharacters[_sel],
                            x: _x,
                            lean: _lean,
                            speed: _speed,
                            dist: _dist,
                            obs: _obs,
                            popups: _popups,
                            t: _t,
                            shake: _shake,
                            wheelie: _wheelieHeld && _started && !_over,
                            invuln: _invuln,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: HudChip(
                        icon: Icons.favorite,
                        label: '❤' * lives + '🖤' * _crashes,
                        color: AppColors.danger),
                  ),
                  Positioned(
                    top: 10,
                    right: 12,
                    child: HudChip(
                        icon: Icons.speed,
                        label: '${(_speed * 3.4).round()} km/h',
                        color: AppColors.ink),
                  ),
                  Positioned(
                    top: 48,
                    right: 12,
                    child: HudChip(
                        icon: Icons.star,
                        label:
                            'Wheelie ${_wheeliePts.round()} · Near $_nearMiss',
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
                      title: _dist >= _finish ? 'Rally Finish! 🏍️' : 'Bike Band Ho Gayi!',
                      score: _score,
                      best: _best,
                      subtitle:
                          '${_dist.floor()}m · wheelie ${_wheeliePts.round()} pts · $_nearMiss near misses · ${_time.toStringAsFixed(0)}s',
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
                    const Text('Rider Chuno!',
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
                        '←/→ lean karo (ya drag) · ↑ dabaye rakho = WHEELIE bonus!\nGaddhe aur barricade se bacho — 3 crash = khatam. Paas se niklo = near-miss bonus!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.two_wheeler),
                        label: const Text('START RALLY')),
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
    Widget btn(IconData icon, String label,
        {void Function(bool)? onHold, Color color = AppColors.ink}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTapDown: (_) => onHold?.call(true),
            onTapUp: (_) => onHold?.call(false),
            onTapCancel: () => onHold?.call(false),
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
          btn(Icons.arrow_left, 'LEAN LEFT', onHold: (v) => _touchDir = v ? -1 : 0),
          btn(Icons.arrow_upward, 'WHEELIE (hold)',
              color: AppColors.primary, onHold: (v) => _wheelieHeld = v),
          btn(Icons.arrow_right, 'LEAN RIGHT', onHold: (v) => _touchDir = v ? 1 : 0),
        ],
      ),
    );
  }
}

class _BikePainter extends CustomPainter {
  final NetaCharacter rider;
  final double x, lean, speed, dist, t, shake, invuln;
  final List<_Obstacle> obs;
  final List<_Popup> popups;
  final bool wheelie;
  const _BikePainter({
    required this.rider,
    required this.x,
    required this.lean,
    required this.speed,
    required this.dist,
    required this.obs,
    required this.popups,
    required this.t,
    required this.shake,
    required this.wheelie,
    required this.invuln,
  });

  double _yFrac(double rel) {
    final f = (1 - rel / 240).clamp(0.0, 1.0);
    return math.pow(f, 1.7).toDouble();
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
                  colors: [Color(0xFF3A2E6B), Color(0xFFE88CA0), Color(0xFFFFD9A0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(Offset.zero & size));
    final horizon = h * 0.18;
    // sun + glow + skyline + flags
    final sunPos = Offset(w * 0.80, h * 0.11);
    canvas.drawCircle(
      sunPos,
      72,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.accent.withValues(alpha: 0.45), Colors.transparent],
        ).createShader(Rect.fromCircle(center: sunPos, radius: 72)),
    );
    canvas.drawCircle(sunPos, 30, Paint()..color = const Color(0xFFFFD166));
    // soft rolling hills
    final hillPath = Path()..moveTo(0, horizon);
    for (var i = 0; i <= 12; i++) {
      final hx = w * i / 12;
      final hy = horizon - 18 - math.sin(i * 1.1 + dist * 0.004) * 18;
      hillPath.lineTo(hx, hy);
    }
    hillPath
      ..lineTo(w, horizon)
      ..close();
    canvas.drawPath(hillPath, Paint()..color = const Color(0xFF4F2F61).withValues(alpha: 0.72));
    final rnd = math.Random(11);
    for (var i = 0; i < 16; i++) {
      final bw = w / 14;
      final bh = 24 + rnd.nextDouble() * 52;
      final bx = (i * bw - (dist * 0.35) % w + w) % (w + bw) - bw;
      canvas.drawRect(Rect.fromLTWH(bx, horizon - bh, bw - 5, bh),
          Paint()..color = const Color(0xFF2B1B4D).withValues(alpha: 0.78));
    }
    canvas.drawRect(Rect.fromLTWH(0, horizon, w, h - horizon),
        Paint()..color = const Color(0xFF4E9A51));
    final roadTopW = w * 0.30, roadBotW = w * 0.96;
    double half(double yFrac) => (roadTopW + (roadBotW - roadTopW) * yFrac) / 2;
    final road = Path()
      ..moveTo(w / 2 - roadTopW / 2, horizon)
      ..lineTo(w / 2 + roadTopW / 2, horizon)
      ..lineTo(w / 2 + roadBotW / 2, h)
      ..lineTo(w / 2 - roadBotW / 2, h)
      ..close();
    canvas.drawPath(road, Paint()..color = const Color(0xFF44444E));
    const cols = [AppColors.primary, AppColors.accent, AppColors.secondary];
    for (var i = 0; i < 22; i++) {
      final seg = ((i * 14 - dist % 14) / 300).clamp(0.0, 1.0);
      final yFrac = math.pow(seg, 1.6).toDouble();
      final y = horizon + yFrac * (h - horizon);
      final hf = half(yFrac);
      final dashH = 3 + yFrac * 15;
      for (final side in [-1, 1]) {
        // rally flags on poles at roadside
        final fx = w / 2 + side * (hf + 12 + yFrac * 26);
        canvas.drawLine(Offset(fx, y), Offset(fx, y - 16 - yFrac * 42),
            Paint()
              ..color = Colors.white
              ..strokeWidth = 2);
        final flag = Path()
          ..moveTo(fx, y - 16 - yFrac * 42)
          ..lineTo(fx + side * (10 + yFrac * 22), y - 11 - yFrac * 38)
          ..lineTo(fx, y - 6 - yFrac * 34)
          ..close();
        canvas.drawPath(
            flag, Paint()..color = cols[(i + (dist ~/ 14)) % cols.length]);
        canvas.drawRect(Rect.fromLTWH(w / 2 + side * hf - 4, y, 8, dashH),
            Paint()..color = Colors.white.withValues(alpha: 0.8));
      }
      for (final div in [-1 / 3, 1 / 3]) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 + div * hf - 2, y, 4, dashH * 0.8),
            Paint()..color = AppColors.accent.withValues(alpha: 0.85));
      }
    }
    Offset posFor(double ox, double rel) {
      final yFrac = _yFrac(rel);
      final y = horizon + yFrac * (h - horizon);
      return Offset(w / 2 + ox * half(yFrac), y);
    }

    // obstacles far -> near
    final sorted = obs.where((o) => o.dist - dist > -8 && o.dist - dist < 240).toList()
      ..sort((a, b) => b.dist.compareTo(a.dist));
    for (final o in sorted) {
      final rel = o.dist - dist;
      final pos = posFor(o.x, rel);
      final s = 0.25 + _yFrac(rel) * 1.1;
      if (o.kind == 0) {
        // pothole
        canvas.drawOval(
            Rect.fromCenter(center: pos, width: 86 * s, height: 26 * s),
            Paint()..color = const Color(0xFF1E1E24));
        canvas.drawOval(
            Rect.fromCenter(center: pos, width: 60 * s, height: 16 * s),
            Paint()..color = const Color(0xFF101014));
        canvas.drawArc(
            Rect.fromCenter(center: pos, width: 86 * s, height: 26 * s),
            0.2, 2.6, false,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.35)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5 * s);
      } else {
        // barricade
        final bw = 92 * s, bh = 52 * s;
        for (final dx in [-0.38, 0.38]) {
          canvas.drawRect(
              Rect.fromCenter(
                  center: pos + Offset(dx * bw, -bh * 0.28),
                  width: 8 * s,
                  height: bh * 0.6),
              Paint()..color = const Color(0xFF6B7280));
        }
        canvas.save();
        canvas.clipRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: pos + Offset(0, -bh * 0.62), width: bw, height: bh * 0.5),
            Radius.circular(5 * s)));
        canvas.drawRect(
            Rect.fromCenter(center: pos + Offset(0, -bh * 0.62), width: bw, height: bh * 0.5),
            Paint()..color = Colors.white);
        for (var i = -2; i < 5; i++) {
          final stripe = Path()
            ..moveTo(pos.dx - bw / 2 + i * 24 * s, pos.dy - bh * 0.37)
            ..lineTo(pos.dx - bw / 2 + i * 24 * s + 14 * s, pos.dy - bh * 0.87)
            ..lineTo(pos.dx - bw / 2 + i * 24 * s + 26 * s, pos.dy - bh * 0.87)
            ..lineTo(pos.dx - bw / 2 + i * 24 * s + 12 * s, pos.dy - bh * 0.37)
            ..close();
          canvas.drawPath(stripe, Paint()..color = AppColors.danger);
        }
        canvas.restore();
      }
    }
    // speed lines rushing past edges
    final speedFrac = ((speed - 14) / 28).clamp(0.0, 1.0);
    if (speedFrac > 0.15) {
      final sl = Paint()
        ..color = Colors.white.withValues(alpha: 0.22 * speedFrac)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 10; i++) {
        final phase = ((t * (3.2 + i * 0.2) + i * 0.37) % 1.0);
        final side = i.isEven ? -1.0 : 1.0;
        final sx = w / 2 + side * (roadTopW * 0.52 + phase * w * 0.45);
        final sy = horizon + phase * (h - horizon);
        canvas.drawLine(Offset(sx, sy), Offset(sx + side * 24 * phase, sy + 28 * phase), sl);
      }
    }
    // rider + bike (rear view, leaning)
    final blink = invuln > 0 && (t * 10).floor().isEven;
    if (!blink) {
      final base = posFor(x, 0);
      final by = h * 0.94;
      final bounce = math.sin(t * 28) * (wheelie ? 2.5 : 1.5);
      canvas.save();
      canvas.translate(base.dx, by);
      canvas.rotate(lean * 0.62);
      if (wheelie) canvas.rotate(-0.08);
      final lift = (wheelie ? -18.0 : 0.0) + bounce;
      // shadow
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 102, height: 18),
          Paint()..color = Colors.black.withValues(alpha: 0.34));
      // exhaust puffs & wheelie flame
      for (var i = 0; i < 4; i++) {
        final p = ((t * 3.0 + i / 4) % 1);
        canvas.drawCircle(Offset(20 + p * 18, -10 + p * 16), 4 + p * 9,
            Paint()..color = Colors.white.withValues(alpha: 0.38 * (1 - p)));
      }
      if (wheelie) {
        final flame = Path()
          ..moveTo(16, -24 + lift)
          ..lineTo(28 + math.sin(t * 45) * 4, -8 + lift)
          ..lineTo(10, -18 + lift)
          ..close();
        canvas.drawPath(flame, Paint()..color = const Color(0xFFFF7B00));
      }
      // rear wheel with subtle tread shimmer
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: const Offset(0, -28), width: 34, height: 60),
              const Radius.circular(14)),
          Paint()..color = const Color(0xFF171321));
      final tread = (dist * 3) % 10;
      for (var ty = -48.0 + tread; ty < -6.0; ty += 10) {
        canvas.drawLine(Offset(-10, ty), Offset(10, ty),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.16)
              ..strokeWidth = 2);
      }
      // mudguard & exhaust pipe
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(22, -26 + lift * 0.6), width: 11, height: 34),
              const Radius.circular(5)),
          Paint()..color = const Color(0xFF9AA3B2));
      // bike body / seat / glowing tail light
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(0, -56 + lift), width: 64, height: 38),
              const Radius.circular(14)),
          Paint()..color = rider.primary);
      canvas.drawCircle(Offset(0, -48 + lift), 11,
          Paint()..color = AppColors.danger.withValues(alpha: 0.45));
      canvas.drawCircle(Offset(0, -48 + lift), 6, Paint()..color = AppColors.danger);
      // handlebar + mirrors
      canvas.drawLine(Offset(-48, -108 + lift), Offset(48, -108 + lift),
          Paint()
            ..color = AppColors.ink
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round);
      for (final dx in [-52.0, 52.0]) {
        canvas.drawOval(
            Rect.fromCenter(center: Offset(dx, -120 + lift), width: 22, height: 14),
            Paint()..color = const Color(0xFFBFE8F5));
      }
      // rider tucked dynamically behind bike seat
      paintNeta(canvas, rider,
          Rect.fromLTWH(-46, -186 + lift, 92, 134),
          pose: wheelie ? NetaPose.win : NetaPose.drive,
          facingRight: lean >= 0,
          t: t);
      canvas.restore();
      if (wheelie) {
        final tp = TextPainter(
          text: const TextSpan(
              text: 'WHEELIE! +pts',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.accent,
                  shadows: [Shadow(color: AppColors.ink, offset: Offset(2, 2))])),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(base.dx - tp.width / 2, by - 224));
      }
    }
    // near-miss / crash floating popups
    for (final pop in popups) {
      final a = (1 - pop.age / 0.85).clamp(0.0, 1.0);
      final bp = posFor(pop.x, 0);
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: pop.color.withValues(alpha: a),
            shadows: [Shadow(color: AppColors.ink.withValues(alpha: a), offset: const Offset(2, 2))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(bp.dx - tp.width / 2, h * 0.64 - pop.age * 52));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BikePainter old) => true;
}
