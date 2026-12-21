import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/characters.dart';
import 'package:neta_khel/data/services/audio_service.dart';
import 'package:neta_khel/data/services/score_service.dart';
import 'package:neta_khel/games/shared/character_painter.dart';
import 'package:neta_khel/games/shared/game_over_panel.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

const int kSnakeCols = 18;
const int kSnakeRows = 18;

/// Pure helper: next head cell for a direction.
Point<int> snakeNextHead(Point<int> head, Point<int> dir) => Point(head.x + dir.x, head.y + dir.y);

bool snakeHitsWall(Point<int> p) => p.x < 0 || p.y < 0 || p.x >= kSnakeCols || p.y >= kSnakeRows;

class RallySnakeView extends StatefulWidget {
  const RallySnakeView({super.key});
  @override
  State<RallySnakeView> createState() => _RallySnakeViewState();
}

class _RallySnakeViewState extends State<RallySnakeView> {
  final _rng = Random();
  final _focus = FocusNode();
  NetaCharacter _hero = kCharacters.first;
  List<Point<int>> _snake = [];
  Point<int> _dir = const Point(1, 0);
  Point<int> _pending = const Point(1, 0);
  Point<int> _food = const Point(13, 9);
  Point<int>? _golden;
  int _goldenTicks = 0;
  int _score = 0, _votes = 0;
  bool _running = false, _paused = false, _over = false, _submitted = false;
  Timer? _timer;

  int get _level => _votes ~/ 5 + 1;
  int get _intervalMs => max(68, 175 - (_level - 1) * 16);

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _sfx(String n) {
    try {
      Get.find<AudioService>().playSfx(n);
    } catch (_) {}
  }

  void _reset() {
    _timer?.cancel();
    _snake = [const Point(8, 9), const Point(7, 9), const Point(6, 9), const Point(5, 9)];
    _dir = const Point(1, 0);
    _pending = const Point(1, 0);
    _score = 0;
    _votes = 0;
    _golden = null;
    _running = false;
    _paused = false;
    _over = false;
    _submitted = false;
    _placeFood();
    if (mounted) setState(() {});
  }

  Point<int> _freeCell() {
    while (true) {
      final p = Point(_rng.nextInt(kSnakeCols), _rng.nextInt(kSnakeRows));
      if (!_snake.contains(p) && p != _food && p != _golden) return p;
    }
  }

  void _placeFood() => _food = _freeCell();

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: _intervalMs), (_) => _step());
  }

  void _start() {
    if (_over) return;
    if (!_running) {
      _running = true;
      _sfx('whistle');
      _startTimer();
    }
    _paused = false;
    setState(() {});
  }

  void _togglePause() {
    if (_over) return;
    if (!_running) {
      _start();
      return;
    }
    setState(() => _paused = !_paused);
  }

  void _steer(Point<int> d) {
    if (_over) return;
    if (!_running) _start();
    if (_paused) return;
    // No reversing into yourself.
    if (d.x == -_dir.x && d.y == -_dir.y) return;
    _pending = d;
  }

  void _step() {
    if (!mounted || _paused || _over || !_running) return;
    _dir = _pending;
    final head = snakeNextHead(_snake.first, _dir);
    final eatsFood = head == _food;
    final eatsGolden = _golden != null && head == _golden;
    final bodyToCheck = (eatsFood || eatsGolden) ? _snake : _snake.sublist(0, _snake.length - 1);
    if (snakeHitsWall(head) || bodyToCheck.contains(head)) {
      _gameOver();
      return;
    }
    setState(() {
      _snake.insert(0, head);
      if (eatsFood) {
        _votes++;
        _score += 10;
        _sfx('coin');
        _placeFood();
        if (_votes % 5 == 0) {
          _sfx('cheer');
          _startTimer(); // new speed level
        }
        if (_golden == null && _rng.nextDouble() < 0.3) {
          _golden = _freeCell();
          _goldenTicks = 55;
        }
      } else if (eatsGolden) {
        _score += 50;
        _votes++;
        _golden = null;
        _sfx('win');
        if (_votes % 5 == 0) _startTimer();
      } else {
        _snake.removeLast();
      }
      if (_golden != null && !eatsGolden) {
        if (--_goldenTicks <= 0) _golden = null;
      }
    });
  }

  void _gameOver() {
    _over = true;
    _running = false;
    _timer?.cancel();
    _sfx('crash');
    _sfx('gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('rally_snake', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['rally_snake'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      _steer(const Point(0, -1));
    } else if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) {
      _steer(const Point(0, 1));
    } else if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      _steer(const Point(-1, 0));
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
      _steer(const Point(1, 0));
    } else if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape) {
      if (e is KeyDownEvent) {
        if (_running) {
          _togglePause();
        } else {
          _start();
        }
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Rally Snake',
      hud: [
        _chip(Icons.star, '$_score'),
        _chip(Icons.how_to_vote, '$_votes votes'),
        _chip(Icons.speed, 'Lv $_level'),
      ],
      onPause: _togglePause,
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
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                                  color: _hero.id == c.id ? AppColors.primary : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: NetaAvatar(character: c, size: 38, pose: NetaPose.idle),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: GestureDetector(
                          onTap: _start,
                          onPanEnd: (d) {
                            final v = d.velocity.pixelsPerSecond;
                            if (v.distance < 60) return;
                            if (v.dx.abs() > v.dy.abs()) {
                              _steer(Point(v.dx > 0 ? 1 : -1, 0));
                            } else {
                              _steer(Point(0, v.dy > 0 ? 1 : -1));
                            }
                          },
                          child: CustomPaint(
                            painter: _SnakePainter(
                              snake: _snake,
                              food: _food,
                              golden: _golden,
                              hero: _hero,
                              dir: _dir,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _dpad(),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Arrows / WASD / swipe · golden vote = +50 (hurry!)',
                      style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            if (!_running && !_over)
              Center(
                child: _banner('Rally ready, ${_hero.name}!',
                    'Eat votes, grow the rally.\nMind the walls and your own tail.', 'Start Rally', _start),
              ),
            if (_paused && !_over)
              Center(child: _banner('Paused', 'Chai break!', 'Resume', _togglePause)),
            if (_over)
              Center(
                child: GameOverPanel(
                  title: 'Rally Khatam!',
                  score: _score,
                  best: _best,
                  subtitle: '$_votes votes · Level $_level',
                  onRestart: _reset,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _banner(String title, String body, String btn, VoidCallback onTap) => Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.25), blurRadius: 18)],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center),
          const SizedBox(height: 14),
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

  Widget _dpadBtn(IconData icon, Point<int> d) => Material(
        color: AppColors.ink,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _steer(d),
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: Colors.white, size: 26)),
        ),
      );

  Widget _dpad() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _dpadBtn(Icons.keyboard_arrow_up, const Point(0, -1)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            _dpadBtn(Icons.keyboard_arrow_left, const Point(-1, 0)),
            const SizedBox(width: 56),
            _dpadBtn(Icons.keyboard_arrow_right, const Point(1, 0)),
          ]),
          _dpadBtn(Icons.keyboard_arrow_down, const Point(0, 1)),
        ]),
      );
}

class _SnakePainter extends CustomPainter {
  final List<Point<int>> snake;
  final Point<int> food;
  final Point<int>? golden;
  final NetaCharacter hero;
  final Point<int> dir;
  const _SnakePainter({required this.snake, required this.food, required this.golden, required this.hero, required this.dir});

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / kSnakeCols, ch = size.height / kSnakeRows;
    // Board
    final board = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(board);
    for (var y = 0; y < kSnakeRows; y++) {
      for (var x = 0; x < kSnakeCols; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cw, y * ch, cw, ch),
          Paint()..color = (x + y).isEven ? const Color(0xFFEAF5E4) : const Color(0xFFDCEFD2),
        );
      }
    }
    _drawVote(canvas, food, cw, ch, golden: false);
    if (golden != null) _drawVote(canvas, golden!, cw, ch, golden: true);
    // Body (tail first)
    for (var i = snake.length - 1; i >= 1; i--) {
      final p = snake[i];
      final r = Rect.fromLTWH(p.x * cw + 1.5, p.y * ch + 1.5, cw - 3, ch - 3);
      final segCol = i.isEven ? hero.primary : (hero.accent == Colors.white ? AppColors.accent : hero.accent);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.shift(const Offset(0, 2)), Radius.circular(cw * 0.38)),
        Paint()..color = Colors.black.withValues(alpha: 0.16),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(cw * 0.38)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(segCol, Colors.white, 0.25)!, segCol],
          ).createShader(r),
      );
      // Supporter dot highlight
      canvas.drawCircle(r.center, cw * 0.15, Paint()..color = Colors.white.withValues(alpha: 0.88));
    }
    // Head: the neta leading the rally with live glow ring + running animation
    final head = snake.first;
    final hr = Rect.fromLTWH(head.x * cw - cw * 0.30, head.y * ch - ch * 0.65, cw * 1.6, ch * 1.6);
    canvas.drawCircle(
      Offset(head.x * cw + cw / 2, head.y * ch + ch / 2),
      cw * 0.62,
      Paint()..color = hero.primary.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      Offset(head.x * cw + cw / 2, head.y * ch + ch / 2),
      cw * 0.50,
      Paint()..color = Colors.white,
    );
    paintNeta(
      canvas,
      hero,
      hr,
      pose: NetaPose.run,
      facingRight: dir.x >= 0,
      t: DateTime.now().millisecondsSinceEpoch / 1000.0,
    );
    canvas.restore();
    canvas.drawRRect(board, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink);
  }

  void _drawVote(Canvas canvas, Point<int> p, double cw, double ch, {required bool golden}) {
    final c = Offset(p.x * cw + cw / 2, p.y * ch + ch / 2);
    if (golden) {
      canvas.drawCircle(c, cw * 0.55, Paint()..color = AppColors.accent.withValues(alpha: 0.45));
    }
    // Ballot paper
    final paper = Rect.fromCenter(center: c.translate(0, -ch * 0.12), width: cw * 0.55, height: ch * 0.6);
    canvas.drawRRect(RRect.fromRectAndRadius(paper, const Radius.circular(3)), Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(paper, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = golden ? const Color(0xFFB8860B) : AppColors.secondary,
    );
    // Tick
    final tick = Paint()
      ..color = golden ? const Color(0xFFB8860B) : AppColors.secondary
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c.translate(-cw * 0.16, -ch * 0.12), c.translate(-cw * 0.04, ch * 0.02), tick);
    canvas.drawLine(c.translate(-cw * 0.04, ch * 0.02), c.translate(cw * 0.18, -ch * 0.3), tick);
    // Box slot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(0, ch * 0.3), width: cw * 0.8, height: ch * 0.28),
          const Radius.circular(3)),
      Paint()..color = golden ? AppColors.accent : AppColors.ink,
    );
  }

  @override
  bool shouldRepaint(covariant _SnakePainter old) => true;
}
