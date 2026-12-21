import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class VoteCatcherView extends StatefulWidget {
  const VoteCatcherView({super.key});
  @override
  State<VoteCatcherView> createState() => _State();
}

class _Fall {
  double x, y; // 0..1 fractions
  final double vy, sway;
  final int kind; // 0 vote +10, 1 garland +25, 2 chai +5, 3 tomato, 4 shoe
  _Fall(this.x, this.y, this.vy, this.sway, this.kind);
}

class _Popup {
  final double x, y;
  final String text;
  final Color color;
  double age = 0;
  _Popup(this.x, this.y, this.text, this.color);
}

class _Particle {
  double x, y, vx, vy, age = 0;
  final Color color;
  _Particle(this.x, this.y, this.vx, this.vy, this.color);
}

class _State extends State<VoteCatcherView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  int _sel = 5;
  bool _started = false, _paused = false, _over = false, _submitted = false;
  final Set<LogicalKeyboardKey> _held = {};
  double _t = 0, _timeLeft = 60, _elapsed = 0, _px = 0.5, _prevPx = 0.5, _spawnT = 0;
  double _flash = 0, _touchDir = 0, _catchBounce = 0;
  bool _facingRight = true, _movingNow = false;
  int _score = 0, _best = 0, _lives = 3, _caught = 0;
  final List<_Fall> _items = [];
  final List<_Popup> _popups = [];
  final List<_Particle> _parts = [];

  @override
  void initState() {
    super.initState();
    _best = bestFor('vote_catcher');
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
    _items.clear();
    _popups.clear();
    _parts.clear();
    _score = 0; _lives = 3; _caught = 0;
    _timeLeft = 60; _elapsed = 0; _px = 0.5; _prevPx = 0.5; _spawnT = 0.3; _flash = 0; _catchBounce = 0;
    _started = true; _over = false; _submitted = false; _paused = false;
    playSfx('whistle');
    setState(() {});
    _focus.requestFocus();
  }

  void _end() {
    _over = true;
    playSfx(_lives > 0 ? 'cheer' : 'gameover');
    if (!_submitted) {
      _submitted = true;
      submitGameScore('vote_catcher', _score);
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
      _elapsed += dt;
      _timeLeft -= dt;
      if (_timeLeft <= 0) {
        _timeLeft = 0;
        _end();
      }
      // movement
      var dir = _touchDir;
      if (_held.contains(LogicalKeyboardKey.arrowLeft) ||
          _held.contains(LogicalKeyboardKey.keyA)) {
        dir -= 1;
      }
      if (_held.contains(LogicalKeyboardKey.arrowRight) ||
          _held.contains(LogicalKeyboardKey.keyD)) {
        dir += 1;
      }
      _px = (_px + dir.clamp(-1, 1) * 0.85 * dt).clamp(0.08, 0.92);
      final vx = _px - _prevPx;
      _movingNow = vx.abs() > 0.0012;
      if (vx > 0.0012) _facingRight = true;
      if (vx < -0.0012) _facingRight = false;
      _prevPx = _px;
      _catchBounce = math.max(0, _catchBounce - dt * 4.5);
      for (final pt in _parts) {
        pt.age += dt;
        pt.x += pt.vx * dt;
        pt.y += pt.vy * dt;
        pt.vy += 0.8 * dt;
      }
      _parts.removeWhere((pt) => pt.age > 0.55);
      // spawn ramp: faster + more bad items over time
      _spawnT -= dt;
      if (_spawnT <= 0) {
        _spawnT = math.max(0.34, 0.85 - _elapsed * 0.009);
        final badChance = math.min(0.34, 0.16 + _elapsed * 0.003);
        final r = _rnd.nextDouble();
        final kind = r < badChance
            ? (_rnd.nextBool() ? 3 : 4)
            : r < badChance + 0.14
                ? 1
                : r < badChance + 0.36
                    ? 2
                    : 0;
        _items.add(_Fall(
          0.06 + _rnd.nextDouble() * 0.88,
          -0.05,
          0.24 + _rnd.nextDouble() * 0.14 + _elapsed * 0.004,
          _rnd.nextDouble() * 6.28,
          kind,
        ));
      }
      _flash = math.max(0, _flash - dt * 2);
      const basketY = 0.80;
      for (final it in List.of(_items)) {
        it.y += it.vy * dt;
        final ix = it.x + math.sin(_t * 2.2 + it.sway) * 0.012;
        if (it.y >= basketY && it.y <= basketY + 0.09 && (ix - _px).abs() < 0.085) {
          _items.remove(it);
          _catch(it, ix);
          if (_over) break;
        } else if (it.y > 1.05) {
          _items.remove(it);
          if (it.kind <= 2) {
            _popups.add(_Popup(ix, 0.94, 'miss', Colors.black45));
          }
        }
      }
      for (final p in _popups) {
        p.age += dt;
      }
      _popups.removeWhere((p) => p.age > 0.9);
    }
    if (mounted) setState(() {});
  }

  void _burst(double x, double y, Color col, int n) {
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final spd = 0.14 + _rnd.nextDouble() * 0.32;
      _parts.add(_Particle(x, y, math.cos(a) * spd, math.sin(a) * spd - 0.18, col));
    }
  }

  void _catch(_Fall it, double ix) {
    _catchBounce = 1.0;
    switch (it.kind) {
      case 0:
        _score += 10;
        _caught++;
        _popups.add(_Popup(ix, 0.74, '+10 VOTE', AppColors.secondary));
        _burst(ix, 0.80, AppColors.secondary, 8);
        playSfx('coin');
      case 1:
        _score += 25;
        _caught++;
        _popups.add(_Popup(ix, 0.74, '+25 HAAR!', AppColors.primary));
        _burst(ix, 0.80, AppColors.accent, 14);
        playSfx('cheer');
      case 2:
        _score += 5;
        _caught++;
        _popups.add(_Popup(ix, 0.74, '+5 CHAI', const Color(0xFF8A5A2B)));
        _burst(ix, 0.80, const Color(0xFFD9A066), 6);
        playSfx('pop');
      default: // tomato / shoe
        _score = math.max(0, _score - 15);
        _lives--;
        _flash = 1;
        _popups.add(_Popup(ix, 0.74, it.kind == 3 ? '🍅 -15' : '👟 -15', AppColors.danger));
        _burst(ix, 0.80, AppColors.danger, 12);
        playSfx('splash');
        if (_lives <= 0) _end();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (e is KeyDownEvent) {
      _held.add(k);
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        _setPaused(!_paused);
      }
      if (!_started && (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space)) {
        _start();
      }
    } else if (e is KeyUpEvent) {
      _held.remove(k);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Vote Catcher',
      onPause: _started && !_over ? () => _setPaused(true) : null,
      onRestart: _started ? _start : null,
      hud: [
        HudChip(icon: Icons.star, label: '$_score'),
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
                      child: LayoutBuilder(
                        builder: (context, cons) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragUpdate: (d) {
                            if (!_started || _over || _paused) return;
                            _px = (d.localPosition.dx / cons.maxWidth).clamp(0.08, 0.92);
                          },
                          onTapDown: (d) {
                            if (!_started || _over || _paused) return;
                            _px = (d.localPosition.dx / cons.maxWidth).clamp(0.08, 0.92);
                          },
                          child: CustomPaint(
                            painter: _CatchPainter(
                              ch: kCharacters[_sel],
                              px: _px,
                              items: _items,
                              popups: _popups,
                              parts: _parts,
                              t: _t,
                              flash: _flash,
                              catchBounce: _catchBounce,
                              moving: _movingNow && _started && !_over,
                              facingRight: _facingRight,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: HudChip(
                        icon: Icons.timer,
                        label: '${_timeLeft.ceil()}s',
                        color: _timeLeft < 10 ? AppColors.danger : AppColors.ink),
                  ),
                  Positioned(
                    top: 10,
                    right: 12,
                    child: HudChip(
                        icon: Icons.favorite,
                        label: '❤' * _lives + '🖤' * (3 - _lives),
                        color: AppColors.danger),
                  ),
                  if (!_started) _selectOverlay(),
                  if (_paused)
                    PauseOverlay(onResume: () => _setPaused(false), onRestart: () {
                      _setPaused(false);
                      _start();
                    }),
                  if (_over)
                    GameOverPanel(
                      title: _lives > 0 ? 'Vote Gin Liye! 🗳️' : 'Tamatar Barse!',
                      score: _score,
                      best: _best,
                      subtitle: '$_caught items pakde · ${_lives > 0 ? 'time khatam' : '3 lives khatam'}',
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
                    const Text('Catcher Chuno!',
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
                        '←/→ ya drag karke tokri ghumao · 60 second\n🗳 Vote +10 · 🌼 Haar +25 · ☕ Chai +5\n🍅 Tamatar / 👟 Juta = -15 aur 1 life gayi!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.how_to_vote),
                        label: const Text('START CATCHING')),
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
    Widget btn(IconData icon, String label, double dir) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTapDown: (_) => _touchDir = dir,
            onTapUp: (_) => _touchDir = 0,
            onTapCancel: () => _touchDir = 0,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                  color: AppColors.ink, borderRadius: BorderRadius.circular(14)),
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
      child: Row(children: [btn(Icons.arrow_left, 'LEFT', -1), btn(Icons.arrow_right, 'RIGHT', 1)]),
    );
  }
}

class _CatchPainter extends CustomPainter {
  final NetaCharacter ch;
  final double px, t, flash, catchBounce;
  final List<_Fall> items;
  final List<_Popup> popups;
  final List<_Particle> parts;
  final bool moving, facingRight;
  const _CatchPainter({
    required this.ch,
    required this.px,
    required this.items,
    required this.popups,
    required this.parts,
    required this.t,
    required this.flash,
    required this.catchBounce,
    required this.moving,
    required this.facingRight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFFFFC978), Color(0xFFFFEAB9), Color(0xFFFFF8E8)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter)
              .createShader(Offset.zero & size));
    // warm rally spotlights
    for (var i = 0; i < 2; i++) {
      final bx = w * (i == 0 ? 0.22 : 0.78);
      final sway = math.sin(t * 1.2 + i * 2.0) * w * 0.08;
      final beam = Path()
        ..moveTo(bx, h * 0.10)
        ..lineTo(bx + sway - w * 0.16, h * 0.92)
        ..lineTo(bx + sway + w * 0.16, h * 0.92)
        ..close();
      canvas.drawPath(beam, Paint()..color = Colors.white.withValues(alpha: 0.22));
    }
    // drifting festive confetti in background
    const cols = [AppColors.primary, AppColors.accent, AppColors.secondary, Color(0xFF2E7FC2)];
    for (var i = 0; i < 18; i++) {
      final cx = (w * ((i * 0.17 + 0.05) % 1.0) + math.sin(t * 1.8 + i) * 14);
      final cy = h * (((t * 0.06 + i * 0.13) % 0.80) + 0.12);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy), width: 7, height: 4),
        Paint()..color = cols[i % cols.length].withValues(alpha: 0.35),
      );
    }
    // rally stage backdrop: banner + swaying bunting + crowd silhouettes at top
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.10),
        Paint()..color = AppColors.primary);
    _text(canvas, '★ JANATA RALLY ★ VOTE DO ★', Offset(w / 2, h * 0.05),
        math.min(22, w * 0.042), Colors.white);
    for (var i = 0; i < 18; i++) {
      final bx = w * i / 17;
      final sag = math.sin(t * 2.4 + i * 0.5) * 2.5;
      final tri = Path()
        ..moveTo(bx - 12, h * 0.10)
        ..lineTo(bx + 12, h * 0.10)
        ..lineTo(bx, h * 0.10 + 18 + sag)
        ..close();
      canvas.drawPath(tri, Paint()..color = cols[i % cols.length]);
    }
    for (var i = 0; i < 28; i++) {
      final x = w * (i + 0.5) / 28;
      final bob = math.sin(t * 4.5 + i * 1.3).abs() * 5;
      canvas.drawCircle(Offset(x, h * 0.165 - bob), 9,
          Paint()..color = cols[i % cols.length].withValues(alpha: 0.72));
      canvas.drawRect(Rect.fromLTWH(x - 9, h * 0.165 - bob + 7, 18, 16),
          Paint()..color = cols[(i + 1) % cols.length].withValues(alpha: 0.72));
    }
    // ground stage apron
    canvas.drawRect(
        Rect.fromLTWH(0, h * 0.92, w, h * 0.08),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF9C6630), Color(0xFF5C3414)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(0, h * 0.92, w, h * 0.08)));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.92, w, 5),
        Paint()..color = AppColors.secondary);
    // falling items
    for (final it in items) {
      final ix = (it.x + math.sin(t * 2.2 + it.sway) * 0.012) * w;
      final iy = it.y * h;
      _item(canvas, Offset(ix, iy), it.kind, t);
    }
    // catcher character + basket
    final cx = px * w;
    final groundY = h * 0.92;
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, groundY + 4), width: 88, height: 14),
        Paint()..color = Colors.black.withValues(alpha: 0.25));
    paintNeta(canvas, ch, Rect.fromLTWH(cx - 46, groundY - 156, 92, 156),
        pose: flash > 0.4 ? NetaPose.hit : (catchBounce > 0.25 ? NetaPose.win : (moving ? NetaPose.run : NetaPose.idle)),
        facingRight: facingRight,
        t: t);
    // basket at catch height with catch bounce
    final basketY = h * 0.80 + math.sin(catchBounce * math.pi) * 8;
    final basketW = 112.0 + catchBounce * 10;
    final basket = Path()
      ..moveTo(cx - basketW * 0.46, basketY)
      ..lineTo(cx + basketW * 0.46, basketY)
      ..lineTo(cx + basketW * 0.34, basketY + 42)
      ..lineTo(cx - basketW * 0.34, basketY + 42)
      ..close();
    canvas.drawPath(basket, Paint()..color = const Color(0xFFB07D3C));
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(Offset(cx - 46 + i * 4, basketY + 9 + i * 9),
          Offset(cx + 46 - i * 4, basketY + 9 + i * 9),
          Paint()
            ..color = const Color(0xFF7A4A20)
            ..strokeWidth = 3);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, basketY), width: basketW, height: 13),
            const Radius.circular(6)),
        Paint()..color = catchBounce > 0.2 ? AppColors.accent : const Color(0xFF8A5A2B));
    // catch particles
    for (final pt in parts) {
      final a = (1 - pt.age / 0.55).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(pt.x * w, pt.y * h),
        5.5 * a,
        Paint()..color = pt.color.withValues(alpha: a),
      );
    }
    // popups
    for (final p in popups) {
      final a = (1 - p.age / 0.9).clamp(0.0, 1.0);
      _text(canvas, p.text, Offset(p.x * w, (p.y - p.age * 0.07) * h), 20,
          p.color.withValues(alpha: a));
    }
    if (flash > 0) {
      canvas.drawRect(Offset.zero & size,
          Paint()..color = AppColors.danger.withValues(alpha: flash * 0.22));
    }
  }

  void _item(Canvas canvas, Offset c, int kind, double t) {
    switch (kind) {
      case 0: // vote slip
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.sin(t * 3 + c.dx) * 0.25);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: 40, height: 52),
                const Radius.circular(5)),
            Paint()..color = Colors.white);
        canvas.drawRect(Rect.fromCenter(center: const Offset(0, -17), width: 40, height: 15),
            Paint()..color = AppColors.secondary);
        _text(canvas, 'VOTE', const Offset(0, -17), 11, Colors.white);
        _text(canvas, '✓', const Offset(0, 8), 26, AppColors.secondary);
        canvas.restore();
      case 1: // garland
        for (var i = 0; i < 10; i++) {
          final a = i / 10 * math.pi * 2 + t * 1.5;
          final p = c + Offset(math.cos(a) * 20, math.sin(a) * 20);
          canvas.drawCircle(p, 8,
              Paint()..color = i.isEven ? AppColors.accent : AppColors.primary);
          canvas.drawCircle(p, 3.2, Paint()..color = Colors.white);
        }
        _text(canvas, '+25', c + const Offset(0, 34), 13, AppColors.primary);
      case 2: // chai cup
        final cup = Path()
          ..moveTo(c.dx - 17, c.dy - 14)
          ..lineTo(c.dx + 17, c.dy - 14)
          ..lineTo(c.dx + 12, c.dy + 18)
          ..lineTo(c.dx - 12, c.dy + 18)
          ..close();
        canvas.drawPath(cup, Paint()..color = const Color(0xFFD9A066));
        canvas.drawOval(Rect.fromCenter(center: c + const Offset(0, -14), width: 34, height: 9),
            Paint()..color = const Color(0xFF8A5A2B));
        for (final dx in [-7.0, 5.0]) {
          canvas.drawArc(
              Rect.fromCenter(
                  center: c + Offset(dx, -26 - math.sin(t * 5 + dx) * 2),
                  width: 9,
                  height: 15),
              0, math.pi, false,
              Paint()
                ..color = Colors.black38
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.4);
        }
        _text(canvas, 'CHAI', c + const Offset(0, 32), 12, const Color(0xFF8A5A2B));
      case 3: // tomato
        canvas.drawCircle(c, 19, Paint()..color = AppColors.danger);
        canvas.drawCircle(c + const Offset(-6, -6), 5.5,
            Paint()..color = Colors.white.withValues(alpha: 0.55));
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + (i - 2) * 0.55;
          canvas.drawLine(c + const Offset(0, -16),
              c + Offset(math.cos(a) * 13, -16 + math.sin(a) * 9),
              Paint()
                ..color = const Color(0xFF2E7D32)
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round);
        }
      case 4: // shoe
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.sin(t * 4 + c.dx) * 0.5);
        final shoe = Path()
          ..moveTo(-22, 8)
          ..lineTo(-22, -8)
          ..quadraticBezierTo(-6, -14, 4, -4)
          ..quadraticBezierTo(18, 2, 24, 8)
          ..close();
        canvas.drawPath(shoe, Paint()..color = const Color(0xFF5B4A8A));
        canvas.drawRect(Rect.fromLTWH(-23, 8, 48, 7), Paint()..color = Colors.white);
        canvas.restore();
    }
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

  @override
  bool shouldRepaint(_CatchPainter old) => true;
}
