import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class PosterPopView extends StatefulWidget {
  const PosterPopView({super.key});
  @override
  State<PosterPopView> createState() => _State();
}

class _Poster {
  final int id;
  final double x, y; // centre fractions
  final NetaCharacter ch;
  final int kind; // 0 normal, 1 golden, 2 bomb/tomato
  final double life;
  double age = 0;
  _Poster(this.id, this.x, this.y, this.ch, this.kind, this.life);
}

class _Burst {
  final double x, y;
  final String text;
  final Color color;
  double age = 0;
  _Burst(this.x, this.y, this.text, this.color);
}

class _Ring {
  final double x, y;
  final Color color;
  double age = 0;
  _Ring(this.x, this.y, this.color);
}

class _State extends State<PosterPopView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _last;
  final _focus = FocusNode();
  final _rnd = math.Random();
  bool _started = false, _paused = false, _over = false, _submitted = false;
  double _t = 0, _timeLeft = 45, _elapsed = 0, _spawnT = 0, _shake = 0;
  double _comboT = 0, _cursorX = 0.5, _cursorY = 0.5;
  int _score = 0, _best = 0, _combo = 0, _popped = 0, _nextId = 0;
  final List<_Poster> _posters = [];
  final List<_Burst> _bursts = [];
  final List<_Ring> _rings = [];

  int get _multiplier => math.min(5, 1 + _combo ~/ 4);

  @override
  void initState() {
    super.initState();
    _best = bestFor('poster_pop');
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
    _posters.clear();
    _bursts.clear();
    _rings.clear();
    _score = 0; _combo = 0; _popped = 0;
    _timeLeft = 45; _elapsed = 0; _spawnT = 0; _comboT = 0; _shake = 0;
    _started = true; _over = false; _submitted = false; _paused = false;
    playSfx('whistle');
    setState(() {});
    _focus.requestFocus();
  }

  void _end() {
    _over = true;
    playSfx('cheer');
    if (!_submitted) {
      _submitted = true;
      submitGameScore('poster_pop', _score);
      _best = math.max(_best, _score);
    }
    setState(() {});
  }

  void _spawn() {
    final r = _rnd.nextDouble();
    final kind = r < 0.12 ? 1 : r < 0.27 ? 2 : 0;
    _posters.add(_Poster(
      _nextId++,
      0.13 + _rnd.nextDouble() * 0.74,
      0.16 + _rnd.nextDouble() * 0.68,
      kCharacters[_rnd.nextInt(kCharacters.length)],
      kind,
      math.max(1.15, 2.5 - _elapsed * 0.028),
    ));
  }

  void _pop(_Poster p) {
    if (!_started || _over || _paused) return;
    _posters.remove(p);
    if (p.kind == 2) {
      _score = math.max(0, _score - 30);
      _combo = 0;
      _comboT = 0;
      _shake = 1;
      _bursts.add(_Burst(p.x, p.y, '🍅 -30', AppColors.danger));
      playSfx('splash');
      setState(() {});
      return;
    }
    _combo++;
    _comboT = 1.4;
    _popped++;
    final pts = (p.kind == 1 ? 50 : 10) * _multiplier;
    _score += pts;
    _bursts.add(_Burst(p.x, p.y, p.kind == 1 ? '★ +$pts' : '+$pts',
        p.kind == 1 ? const Color(0xFFB8860B) : AppColors.secondary));
    _rings.add(_Ring(p.x, p.y, p.kind == 1 ? AppColors.accent : p.ch.primary));
    playSfx(p.kind == 1 ? 'coin' : 'pop');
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
      _shake = math.max(0, _shake - dt * 2.5);
      if (_comboT > 0) {
        _comboT -= dt;
        if (_comboT <= 0) _combo = 0;
      }
      // spawn ramp
      _spawnT -= dt;
      final maxPosters = 3 + math.min(5, (_elapsed / 7).floor());
      if (_spawnT <= 0 && _posters.length < maxPosters) {
        _spawn();
        _spawnT = math.max(0.32, 0.85 - _elapsed * 0.012);
      }
      for (final p in List.of(_posters)) {
        p.age += dt;
        if (p.age >= p.life) {
          _posters.remove(p);
          if (p.kind == 0) _combo = 0; // missed poster breaks combo
        }
      }
      for (final b in _bursts) {
        b.age += dt;
      }
      _bursts.removeWhere((b) => b.age > 0.8);
      for (final r in _rings) {
        r.age += dt;
      }
      _rings.removeWhere((r) => r.age > 0.45);
    }
    if (mounted) setState(() {});
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.handled;
    final k = e.logicalKey;
    const step = 0.09;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      _cursorX = (_cursorX - step).clamp(0.03, 0.97);
    }
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
      _cursorX = (_cursorX + step).clamp(0.03, 0.97);
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      _cursorY = (_cursorY - step).clamp(0.03, 0.97);
    }
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) {
      _cursorY = (_cursorY + step).clamp(0.03, 0.97);
    }
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      if (!_started) {
        _start();
      } else {
        // pop nearest poster to the keyboard reticle
        _Poster? best;
        var bestD = 0.22;
        for (final p in _posters) {
          final d = math.sqrt(math.pow(p.x - _cursorX, 2) + math.pow(p.y - _cursorY, 2));
          if (d < bestD) {
            bestD = d;
            best = p;
          }
        }
        if (best != null) _pop(best);
      }
    }
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
      _setPaused(!_paused);
    }
    if (mounted) setState(() {});
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Poster Pop',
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
        child: Stack(
          children: [
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, cons) {
                  final w = cons.maxWidth, h = cons.maxHeight;
                  final shakeX = _shake > 0 ? math.sin(_t * 65) * _shake * 7 : 0.0;
                  return Transform.translate(
                    offset: Offset(shakeX, 0),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(painter: _WallPainter(t: _t, rings: _rings)),
                        ),
                        for (final p in _posters) _posterWidget(p, w, h),
                        for (final b in _bursts)
                          Positioned(
                            left: b.x * w - 45,
                            top: (b.y - b.age * 0.08) * h - 14,
                            width: 90,
                            child: IgnorePointer(
                              child: Text(b.text,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                    color: b.color.withValues(
                                        alpha: (1 - b.age / 0.8).clamp(0.0, 1.0)),
                                    shadows: const [
                                      Shadow(color: Colors.white, blurRadius: 4)
                                    ],
                                  )),
                            ),
                          ),
                        // keyboard reticle
                        if (_started && !_over)
                          Positioned(
                            left: _cursorX * w - 17,
                            top: _cursorY * h - 17,
                            child: IgnorePointer(
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: AppColors.ink.withValues(alpha: 0.55),
                                      width: 2.5),
                                ),
                                child: const Icon(Icons.add,
                                    size: 16, color: AppColors.ink),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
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
                  icon: Icons.local_fire_department,
                  label: 'Combo $_combo · x$_multiplier',
                  color: _multiplier > 1 ? AppColors.primary : AppColors.ink),
            ),
            if (_comboT > 0 && _started && !_over)
              Positioned(
                top: 48,
                right: 12,
                width: 130,
                child: LinearProgressIndicator(
                  value: (_comboT / 1.4).clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: Colors.black12,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            if (!_started) _startOverlay(),
            if (_paused)
              PauseOverlay(onResume: () => _setPaused(false), onRestart: () {
                _setPaused(false);
                _start();
              }),
            if (_over)
              GameOverPanel(
                title: 'Poster Phate, Points Bane!',
                score: _score,
                best: _best,
                subtitle: '$_popped posters popped in 45s',
                onRestart: () => setState(() {
                  _started = false;
                  _over = false;
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _posterWidget(_Poster p, double w, double h) {
    const pw = 104.0, ph = 128.0;
    // pop-in scale + shrink warning near expiry
    final inScale = math.min(1.0, p.age / 0.16);
    final outScale = p.life - p.age < 0.35 ? 0.75 + (p.life - p.age) / 0.35 * 0.25 : 1.0;
    final scale = (0.4 + 0.6 * Curves.easeOutBack.transform(inScale)) * outScale;
    final golden = p.kind == 1;
    final bomb = p.kind == 2;
    return Positioned(
      left: p.x * w - pw / 2,
      top: p.y * h - ph / 2,
      width: pw,
      height: ph,
      child: Transform.scale(
        scale: scale,
        child: Transform.rotate(
          angle: math.sin(p.id * 2.7) * 0.07,
          child: GestureDetector(
            onTapDown: (_) => _pop(p),
            child: Container(
              decoration: BoxDecoration(
                color: golden ? const Color(0xFFFFE082) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: golden
                      ? const Color(0xFFB8860B)
                      : bomb
                          ? AppColors.danger
                          : p.ch.primary,
                  width: golden || bomb ? 4 : 3,
                ),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(2, 3))
                ],
              ),
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    color: bomb
                        ? AppColors.danger
                        : golden
                            ? const Color(0xFFB8860B)
                            : p.ch.primary,
                    child: Text(
                      bomb ? '⚠ KHATRA' : golden ? '★ GOLDEN ★' : 'VOTE DO!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (bomb)
                    const Expanded(
                      child: Center(
                        child: Text('🍅', style: TextStyle(fontSize: 46)),
                      ),
                    )
                  else
                    NetaAvatar(character: p.ch, size: 58),
                  const SizedBox(height: 3),
                  Text(
                    bomb ? 'Tamatar!' : p.ch.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  // lifetime bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (1 - p.age / p.life).clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: Colors.black12,
                      color: bomb ? AppColors.danger : AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _startOverlay() {
    return Positioned.fill(
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.45),
        child: Center(
          child: SingleChildScrollView(
            child: Card(
              margin: const EdgeInsets.all(16),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Poster Pop!',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NetaAvatar(character: kCharacters[0], size: 52),
                        const SizedBox(width: 10),
                        NetaAvatar(character: kCharacters[7], size: 52),
                        const SizedBox(width: 10),
                        const Text('🍅', style: TextStyle(fontSize: 40)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                        '45 second — poster tap karke phado!\nNormal +10 · ★ Golden +50 · 🍅 Tamatar -30\nJaldi-jaldi pop karo, combo multiplier x5 tak!\nKeyboard: arrows se nishana, Space se pop.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.bubble_chart),
                        label: const Text('START POPPING')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WallPainter extends CustomPainter {
  final double t;
  final List<_Ring> rings;
  const _WallPainter({required this.t, required this.rings});
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF6DFC0), Color(0xFFECC69A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );
    // brick wall
    final brick = Paint()
      ..color = const Color(0xFFC98B52).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const bh = 42.0, bw = 96.0;
    for (var row = 0; row * bh < h; row++) {
      canvas.drawLine(Offset(0, row * bh), Offset(w, row * bh), brick);
      final off = row.isEven ? 0.0 : bw / 2;
      for (var x = off; x < w; x += bw) {
        canvas.drawLine(Offset(x, row * bh), Offset(x, row * bh + bh), brick);
      }
    }
    // faded old poster scraps
    final rnd = math.Random(5);
    const cols = [AppColors.primary, AppColors.secondary, Color(0xFF2E7FC2)];
    for (var i = 0; i < 9; i++) {
      final x = rnd.nextDouble() * w, y = rnd.nextDouble() * h;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate((rnd.nextDouble() - 0.5) * 0.3);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 70, height: 92),
          Paint()..color = Colors.white.withValues(alpha: 0.32));
      canvas.drawRect(Rect.fromCenter(center: const Offset(0, -34), width: 70, height: 20),
          Paint()..color = cols[i % cols.length].withValues(alpha: 0.32));
      canvas.restore();
    }
    // pop ripple rings
    for (final r in rings) {
      final p = (r.age / 0.45).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(r.x * w, r.y * h),
        24 + p * 68,
        Paint()
          ..color = r.color.withValues(alpha: (1 - p) * 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - p) + 1,
      );
    }
    // bunting swaying on top
    for (var i = 0; i < 16; i++) {
      final x = w * i / 15;
      final sag = math.sin(i / 15 * math.pi) * 18 + math.sin(t * 2.5 + i * 0.6) * 2.5;
      final tri = Path()
        ..moveTo(x - 14, sag)
        ..lineTo(x + 14, sag)
        ..lineTo(x, sag + 26)
        ..close();
      canvas.drawPath(tri, Paint()..color = cols[i % cols.length]);
    }
    // ground strip
    canvas.drawRect(Rect.fromLTWH(0, h - 26, w, 26),
        Paint()..color = const Color(0xFF8A5A2B));
  }

  @override
  bool shouldRepaint(_WallPainter old) => true;
}
