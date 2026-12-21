import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class KursiRaceView extends StatefulWidget {
  const KursiRaceView({super.key});
  @override
  State<KursiRaceView> createState() => _State();
}

class _Item {
  final int lane;
  final double dist;
  final int kind; // 0 traffic, 1 nitro, 2 cone
  bool done = false;
  _Item(this.lane, this.dist, this.kind);
}

class _Racer {
  final NetaCharacter ch;
  double dist = 0;
  final double pace;
  int lane;
  _Racer(this.ch, this.pace, this.lane);
}

class _State extends State<KursiRaceView> with SingleTickerProviderStateMixin {
  static const _finish = 1000.0;
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  int _sel = 1;
  bool _started = false, _paused = false, _over = false, _submitted = false;
  bool _boostHeld = false;
  double _t = 0, _time = 0, _dist = 0, _speed = 0, _nitro = 50, _shake = 0;
  double _laneX = 1, _invuln = 0, _nextSpawn = 60;
  int _lane = 1, _score = 0, _best = 0, _crashes = 0;
  List<_Racer> _ai = [];
  final List<_Item> _items = [];

  int get _position => 1 + _ai.where((r) => r.dist > _dist).length;

  @override
  void initState() {
    super.initState();
    _best = bestFor('kursi_race');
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
    final others = [...kCharacters]..removeAt(_sel);
    others.shuffle(_rnd);
    _ai = [
      _Racer(others[0], 27.5, 0),
      _Racer(others[1], 29.0, 2),
      _Racer(others[2], 30.5, 1),
    ];
    _items.clear();
    _dist = 0; _speed = 0; _nitro = 50; _time = 0; _lane = 1; _laneX = 1;
    _nextSpawn = 70; _crashes = 0; _invuln = 0;
    _started = true; _over = false; _submitted = false; _paused = false;
    playSfx('engine');
    playSfx('whistle');
    setState(() {});
    _focus.requestFocus();
  }

  void _finishRace() {
    _over = true;
    final pos = _position;
    _score = (5 - pos) * 1000 + math.max<int>(0, (2600 - _time * 28).round()) - _crashes * 100;
    _score = math.max(50, _score);
    playSfx(pos == 1 ? 'win' : 'cheer');
    if (!_submitted) {
      _submitted = true;
      submitGameScore('kursi_race', _score);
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

  void _tick(Duration elapsed) {
    final dt = _last == null
        ? 0.016
        : math.min(0.05, (elapsed - _last!).inMicroseconds / 1e6);
    _last = elapsed;
    if (!mounted || _paused) return;
    _t += dt;
    if (_started && !_over) {
      _time += dt;
      final boosting = _boostHeld && _nitro > 0;
      if (boosting) _nitro = math.max(0, _nitro - 32 * dt);
      final ramp = math.min(6, _dist / 180); // speed ramp
      final target = boosting ? 54.0 : 34.0 + ramp;
      _speed += (target - _speed) * math.min(1, dt * (boosting ? 1.6 : 0.55));
      _dist += _speed * dt;
      _laneX += (_lane - _laneX) * math.min(1, dt * 9);
      _invuln = math.max(0, _invuln - dt);
      _shake = math.max(0, _shake - dt * 2.5);
      // AI with mild rubber-banding
      for (final r in _ai) {
        final gap = _dist - r.dist;
        final pace = r.pace + (gap > 60 ? 2.2 : gap < -60 ? -1.6 : 0) +
            math.sin(_time * 0.7 + r.lane * 2) * 1.1;
        r.dist += pace * dt;
        if (_rnd.nextDouble() < dt * 0.12) {
          r.lane = (r.lane + (_rnd.nextBool() ? 1 : -1)).clamp(0, 2);
        }
      }
      // spawn traffic / nitro / cones ahead (never block all 3 lanes at once)
      while (_nextSpawn < _dist + 260) {
        final lane = _rnd.nextInt(3);
        final roll = _rnd.nextDouble();
        _items.add(_Item(lane, _nextSpawn, roll < 0.18 ? 1 : roll < 0.34 ? 2 : 0));
        if (_rnd.nextDouble() < 0.4) {
          _items.add(_Item((lane + 1 + _rnd.nextInt(2)) % 3, _nextSpawn + 4, 0));
        }
        _nextSpawn += 42 + _rnd.nextDouble() * 30 - math.min(14, _dist / 90);
      }
      // collisions / pickups
      for (final it in _items) {
        if (it.done) continue;
        final rel = it.dist - _dist;
        if (rel < -6) {
          it.done = true;
          continue;
        }
        if (rel.abs() < 3.4 && (_laneX - it.lane).abs() < 0.55) {
          it.done = true;
          if (it.kind == 1) {
            _nitro = math.min(100, _nitro + 45);
            playSfx('coin');
          } else if (_invuln <= 0) {
            _crashes++;
            _speed = it.kind == 2 ? _speed * 0.55 : 9;
            _shake = 1;
            _invuln = 1.2;
            playSfx('crash');
          }
        }
      }
      _items.removeWhere((i) => i.done && i.dist < _dist - 10);
      if (_dist >= _finish || _time > 240) _finishRace();
    }
    if (mounted) setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent) {
      if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) _move(-1);
      if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) _move(1);
      if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.arrowUp) _boostHeld = true;
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        _setPaused(!_paused);
      }
      if (!_started && (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space)) _start();
    } else if (e is KeyUpEvent) {
      if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.arrowUp) _boostHeld = false;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Kursi Race',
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
            _progressBar(),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) {
                          final w = context.size?.width ?? 400;
                          _move(d.localPosition.dx < w / 2 ? -1 : 1);
                        },
                        onHorizontalDragEnd: (d) {
                          if ((d.primaryVelocity ?? 0).abs() > 100) {
                            _move(d.primaryVelocity! > 0 ? 1 : -1);
                          }
                        },
                        child: CustomPaint(
                          painter: _RacePainter(
                            player: kCharacters[_sel],
                            laneX: _laneX,
                            dist: _dist,
                            speed: _speed,
                            ai: _ai,
                            items: _items,
                            t: _t,
                            shake: _shake,
                            boosting: _boostHeld && _nitro > 0 && _started && !_over,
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
                        icon: Icons.leaderboard,
                        label: 'P$_position / 4',
                        color: AppColors.ink),
                  ),
                  Positioned(
                    top: 10,
                    right: 12,
                    child: HudChip(
                        icon: Icons.speed,
                        label: '${(_speed * 3.2).round()} km/h',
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
                      title: _position == 1 ? 'Pehle Number! 🏁' : 'Race Khatam — P$_position',
                      score: _score,
                      best: _best,
                      subtitle:
                          '1000m in ${_time.toStringAsFixed(1)}s · $_crashes crashes',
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

  Widget _progressBar() {
    Widget marker(double dist, Color col, String label) {
      final frac = (dist / _finish).clamp(0.0, 1.0);
      return Positioned.fill(
        child: Align(
          alignment: Alignment(frac * 2 - 1, 0),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: col, shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2)),
            alignment: Alignment.center,
            child: Text(label,
                style: const TextStyle(
                    color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
          ),
        ),
      );
    }

    return Container(
      height: 38,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Stack(
        children: [
          Center(
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                  color: Colors.black12, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          for (var i = 0; i < _ai.length; i++)
            marker(_ai[i].dist, _ai[i].ch.primary, '${i + 2}'),
          marker(_dist, AppColors.primary, 'YOU'),
          const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.flag, size: 20, color: AppColors.ink)),
        ],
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
                    const Text('Driver Chuno, Kursi Tak Daudo!',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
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
                        '←/→ ya tap sides = lane badlo · Space dabaye rakho = NITRO\nTraffic se bacho, nitro can uthao, 1000m pehle khatam karo!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.flag),
                        label: const Text('START RACE')),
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
        {VoidCallback? onTap, void Function(bool)? onHold, Color color = AppColors.ink}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTapDown: (_) {
              onHold?.call(true);
              onTap?.call();
            },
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
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.local_fire_department, color: AppColors.primary, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: LinearProgressIndicator(
                  value: _nitro / 100,
                  minHeight: 10,
                  backgroundColor: Colors.black12,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(width: 8),
              Text('NITRO ${_nitro.round()}%',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              btn(Icons.arrow_left, 'LEFT', onTap: () => _move(-1)),
              btn(Icons.local_fire_department, 'NITRO (hold)',
                  color: AppColors.primary, onHold: (v) => _boostHeld = v),
              btn(Icons.arrow_right, 'RIGHT', onTap: () => _move(1)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RacePainter extends CustomPainter {
  final NetaCharacter player;
  final double laneX, dist, speed, t, shake, invuln;
  final List<_Racer> ai;
  final List<_Item> items;
  final bool boosting;
  const _RacePainter({
    required this.player,
    required this.laneX,
    required this.dist,
    required this.speed,
    required this.ai,
    required this.items,
    required this.t,
    required this.shake,
    required this.boosting,
    required this.invuln,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    if (shake > 0) canvas.translate(math.sin(t * 65) * shake * 8, 0);
    // atmospheric golden-hour sky + sun glow + drifting clouds
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFF28559A), Color(0xFF6FA8DC), Color(0xFFFFD89B)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(Offset.zero & size));
    final horizon = h * 0.18;
    final sunPos = Offset(w * 0.78, h * 0.10);
    canvas.drawCircle(
      sunPos,
      78,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFF3B0).withValues(alpha: 0.65), Colors.transparent],
        ).createShader(Rect.fromCircle(center: sunPos, radius: 78)),
    );
    canvas.drawCircle(sunPos, 26, Paint()..color = const Color(0xFFFFF6CC));
    // drifting clouds
    for (var i = 0; i < 5; i++) {
      final cx = ((i * w * 0.27 - t * (8 + i * 2)) % (w + 140)) - 70;
      final cy = h * (0.06 + (i % 2) * 0.045);
      final cl = Paint()..color = Colors.white.withValues(alpha: 0.52);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 92, height: 22), cl);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx + 22, cy - 8), width: 52, height: 20), cl);
    }
    // distant layered mountains + parallax skyline
    final mt = Path()..moveTo(0, horizon);
    for (var i = 0; i <= 10; i++) {
      mt.lineTo(w * i / 10, horizon - 20 - math.sin(i * 1.4 + dist * 0.002) * 20);
    }
    mt..lineTo(w, horizon)..close();
    canvas.drawPath(mt, Paint()..color = const Color(0xFF5D5F8F).withValues(alpha: 0.58));
    final rnd = math.Random(3);
    for (var i = 0; i < 14; i++) {
      final bw = w / 12;
      final bh = 20 + rnd.nextDouble() * 44;
      final bx = (i * bw - (dist * 0.25) % w + w) % (w + bw) - bw;
      canvas.drawRect(Rect.fromLTWH(bx, horizon - bh, bw - 4, bh),
          Paint()..color = const Color(0xFF3E3B6B).withValues(alpha: 0.72));
    }
    // shaded lush grass verge
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, w, h - horizon),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF3D8A57), Color(0xFF57A773), Color(0xFF2D6A43)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    // asphalt road trapezoid with depth gradient
    final roadTopW = w * 0.32, roadBotW = w * 0.94;
    double roadHalf(double yFrac) =>
        (roadTopW + (roadBotW - roadTopW) * yFrac) / 2;
    final road = Path()
      ..moveTo(w / 2 - roadTopW / 2, horizon)
      ..lineTo(w / 2 + roadTopW / 2, horizon)
      ..lineTo(w / 2 + roadBotW / 2, h)
      ..lineTo(w / 2 - roadBotW / 2, h)
      ..close();
    canvas.drawPath(
      road,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF565664), Color(0xFF32323C), Color(0xFF25252D)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    // kerbs + lane dashes + roadside light poles scrolling
    for (var i = 0; i < 22; i++) {
      final seg = ((i * 14 - dist % 14) / 300).clamp(0.0, 1.0);
      final yFrac = math.pow(seg, 1.6).toDouble();
      final y = horizon + yFrac * (h - horizon);
      final half = roadHalf(yFrac);
      final dashH = 3 + yFrac * 18;
      for (final side in [-1, 1]) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 + side * half - 5, y, 10, dashH),
            Paint()
              ..color = (i + (dist ~/ 14)) % 2 == 0
                  ? AppColors.danger
                  : Colors.white);
        // scrolling roadside rally flags every other segment
        if (i.isEven) {
          final fx = w / 2 + side * (half + 14 + yFrac * 26);
          final fh = 12 + yFrac * 36;
          canvas.drawLine(Offset(fx, y), Offset(fx, y - fh),
              Paint()..color = const Color(0xFFEEEEEE)..strokeWidth = 2);
          final flagCol = (i + (dist ~/ 14)) % 4 == 0 ? AppColors.primary : AppColors.accent;
          final flag = Path()
            ..moveTo(fx, y - fh)
            ..lineTo(fx + side * (8 + yFrac * 18), y - fh + 6 + yFrac * 6)
            ..lineTo(fx, y - fh + 12 + yFrac * 12)
            ..close();
          canvas.drawPath(flag, Paint()..color = flagCol);
        }
      }
      for (final laneDiv in [-1 / 3, 1 / 3]) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 + laneDiv * half - 2.5, y,
                5, dashH * 0.85),
            Paint()..color = Colors.white.withValues(alpha: 0.88));
      }
    }
    // high-speed / nitro motion streaks along edges
    final speedFrac = ((speed - 20) / 34 + (boosting ? 0.5 : 0.0)).clamp(0.0, 1.0);
    if (speedFrac > 0.25) {
      final sp = Paint()
        ..color = (boosting ? const Color(0xFFFFD166) : Colors.white)
            .withValues(alpha: 0.22 * speedFrac)
        ..strokeWidth = boosting ? 3.2 : 2.0
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final phase = ((t * (3.5 + (boosting ? 2.0 : 0) + i * 0.15) + i * 0.31) % 1.0);
        final side = i.isEven ? -1.0 : 1.0;
        final sx = w / 2 + side * (roadTopW * 0.55 + phase * w * 0.44);
        final sy = horizon + phase * (h - horizon);
        canvas.drawLine(Offset(sx, sy), Offset(sx + side * 26 * phase, sy + 32 * phase), sp);
      }
    }
    // finish line gantry arch when near
    final finishRel = 1000 - dist;
    if (finishRel < 240 && finishRel > -10) {
      final yFrac = _yFrac(finishRel);
      final y = horizon + yFrac * (h - horizon);
      final half = roadHalf(yFrac);
      for (var i = 0; i < 12; i++) {
        canvas.drawRect(
            Rect.fromLTWH(w / 2 - half + i * half * 2 / 12, y, half * 2 / 12, 6 + yFrac * 14),
            Paint()..color = i.isEven ? Colors.black : Colors.white);
      }
      final archH = 24 + yFrac * 110;
      canvas.drawRect(Rect.fromLTWH(w / 2 - half - 6, y - archH, 8, archH),
          Paint()..color = AppColors.ink);
      canvas.drawRect(Rect.fromLTWH(w / 2 + half - 2, y - archH, 8, archH),
          Paint()..color = AppColors.ink);
      canvas.drawRect(Rect.fromLTWH(w / 2 - half - 6, y - archH, half * 2 + 12, 12 + yFrac * 18),
          Paint()..color = AppColors.primary);
    }
    Offset lanePos(double lane, double rel) {
      final yFrac = _yFrac(rel);
      final y = horizon + yFrac * (h - horizon);
      final half = roadHalf(yFrac);
      final x = w / 2 + (lane - 1) * (half * 2 / 3);
      return Offset(x, y);
    }

    double scaleFor(double rel) => 0.25 + _yFrac(rel) * 1.05;
    // items far -> near
    final sortedItems = items.where((i) => i.dist - dist > -8 && i.dist - dist < 240).toList()
      ..sort((a, b) => b.dist.compareTo(a.dist));
    for (final it in sortedItems) {
      final rel = it.dist - dist;
      final pos = lanePos(it.lane.toDouble(), rel);
      final s = scaleFor(rel);
      if (it.kind == 1) {
        // nitro can
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: pos, width: 30 * s, height: 42 * s),
                Radius.circular(7 * s)),
            Paint()..color = AppColors.primary);
        canvas.drawRect(
            Rect.fromCenter(
                center: pos + Offset(0, -24 * s), width: 14 * s, height: 8 * s),
            Paint()..color = AppColors.ink);
        _text(canvas, '⚡', pos, 22 * s, Colors.white);
      } else if (it.kind == 2) {
        final cone = Path()
          ..moveTo(pos.dx, pos.dy - 34 * s)
          ..lineTo(pos.dx + 16 * s, pos.dy + 8 * s)
          ..lineTo(pos.dx - 16 * s, pos.dy + 8 * s)
          ..close();
        canvas.drawPath(cone, Paint()..color = const Color(0xFFFF7B00));
        canvas.drawRect(
            Rect.fromCenter(center: pos + Offset(0, -8 * s), width: 20 * s, height: 7 * s),
            Paint()..color = Colors.white);
      } else {
        _car(canvas, pos, s, const Color(0xFF6B7280), null, t);
      }
    }
    // AI cars far -> near
    final sortedAi = [...ai]..sort((a, b) => b.dist.compareTo(a.dist));
    for (final r in sortedAi) {
      final rel = r.dist - dist;
      if (rel < -14 || rel > 240) continue;
      _car(canvas, lanePos(r.lane.toDouble(), rel), scaleFor(rel), r.ch.primary, r.ch, t);
    }
    // player car near bottom
    final pPos = lanePos(laneX, 0);
    final blink = invuln > 0 && (t * 10).floor().isEven;
    if (!blink) {
      _car(canvas, Offset(pPos.dx, h * 0.90), 1.35, player.primary, player, t,
          boosting: boosting);
    }
    canvas.restore();
  }

  double _yFrac(double rel) {
    final f = (1 - rel / 250).clamp(0.0, 1.0);
    return math.pow(f, 1.7).toDouble();
  }

  void _text(Canvas canvas, String s, Offset c, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(fontSize: size, color: col, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _car(Canvas canvas, Offset c, double s, Color body, NetaCharacter? driver,
      double t,
      {bool boosting = false}) {
    final wCar = 74 * s, hCar = 104 * s;
    // soft grounded shadow
    canvas.drawOval(
        Rect.fromCenter(center: c + Offset(0, hCar * 0.46), width: wCar * 1.12, height: 18 * s),
        Paint()..color = Colors.black.withValues(alpha: 0.36));
    // glowing headlight beam sweeping ahead
    if (driver != null) {
      for (final dx in [-0.30, 0.30]) {
        final beam = Path()
          ..moveTo(c.dx + dx * wCar - 6 * s, c.dy - hCar * 0.45)
          ..lineTo(c.dx + dx * wCar - 20 * s, c.dy - hCar * 1.25)
          ..lineTo(c.dx + dx * wCar + 20 * s, c.dy - hCar * 1.25)
          ..lineTo(c.dx + dx * wCar + 6 * s, c.dy - hCar * 0.45)
          ..close();
        canvas.drawPath(
          beam,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                const Color(0xFFFFF8C4).withValues(alpha: boosting ? 0.38 : 0.18),
                Colors.transparent,
              ],
            ).createShader(Rect.fromLTWH(c.dx - wCar, c.dy - hCar * 1.25, wCar * 2, hCar)),
        );
      }
    }
    if (boosting) {
      for (final dx in [-0.24, 0.24]) {
        final flame = Path()
          ..moveTo(c.dx + dx * wCar - 9 * s, c.dy + hCar * 0.48)
          ..lineTo(c.dx + dx * wCar, c.dy + hCar * (0.92 + math.sin(t * 48) * 0.12))
          ..lineTo(c.dx + dx * wCar + 9 * s, c.dy + hCar * 0.48)
          ..close();
        canvas.drawPath(flame, Paint()..color = const Color(0xFF00B4D8).withValues(alpha: 0.85));
        final inner = Path()
          ..moveTo(c.dx + dx * wCar - 5 * s, c.dy + hCar * 0.48)
          ..lineTo(c.dx + dx * wCar, c.dy + hCar * (0.76 + math.cos(t * 48) * 0.08))
          ..lineTo(c.dx + dx * wCar + 5 * s, c.dy + hCar * 0.48)
          ..close();
        canvas.drawPath(inner, Paint()..color = const Color(0xFFFFF3B0));
      }
    }
    // wheels
    for (final dx in [-0.46, 0.46]) {
      for (final dy in [-0.30, 0.30]) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: c + Offset(dx * wCar, dy * hCar),
                    width: 15 * s,
                    height: 26 * s),
                Radius.circular(5 * s)),
            Paint()..color = const Color(0xFF171321));
      }
    }
    // metallic shaded body
    final bodyRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: wCar, height: hCar),
        Radius.circular(20 * s));
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color.lerp(body, Colors.black, 0.22)!,
            Color.lerp(body, Colors.white, 0.16)!,
            body,
            Color.lerp(body, Colors.black, 0.28)!,
          ],
        ).createShader(bodyRect.outerRect),
    );
    // racing stripe + hood gloss
    canvas.drawRect(
        Rect.fromCenter(center: c, width: 12 * s, height: hCar * 0.94),
        Paint()..color = Colors.white.withValues(alpha: 0.58));
    // windshield + cabin reflection
    final glassRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: c + Offset(0, -hCar * 0.13), width: wCar * 0.76, height: hCar * 0.34),
        Radius.circular(14 * s));
    canvas.drawRRect(
      glassRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B4162), Color(0xFF8CCAE6), Color(0xFF1F2D42)],
        ).createShader(glassRect.outerRect),
    );
    // driver bust
    if (driver != null) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: c + Offset(0, -hCar * 0.10), width: wCar * 0.72, height: hCar * 0.40),
          Radius.circular(14 * s)));
      paintNeta(
          canvas,
          driver,
          Rect.fromCenter(
              center: c + Offset(0, hCar * 0.02), width: wCar * 0.95, height: hCar * 0.95),
          pose: NetaPose.drive,
          t: t);
      canvas.restore();
    }
    // spoiler + glowing tail/head lights
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: c + Offset(0, hCar * 0.47), width: wCar * 1.06, height: 11 * s),
            Radius.circular(5 * s)),
        Paint()..color = AppColors.ink);
    for (final dx in [-0.32, 0.32]) {
      canvas.drawCircle(c + Offset(dx * wCar, hCar * 0.40), 10 * s,
          Paint()..color = AppColors.danger.withValues(alpha: 0.42));
      canvas.drawCircle(c + Offset(dx * wCar, hCar * 0.40), 5.5 * s,
          Paint()..color = AppColors.danger);
      canvas.drawCircle(c + Offset(dx * wCar, -hCar * 0.44), 6 * s,
          Paint()..color = const Color(0xFFFFF8C4));
    }
  }

  @override
  bool shouldRepaint(_RacePainter old) => true;
}
