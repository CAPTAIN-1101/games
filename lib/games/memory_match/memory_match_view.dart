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

enum _Diff { easy, medium, hard }

class _Card {
  final String keyId;
  final String label;
  final Color color;
  final NetaCharacter? character;
  final IconData? icon;
  const _Card(this.keyId, this.label, this.color, {this.character, this.icon});
}

int memoryScore({required int pairs, required int moves, required int seconds}) {
  final raw = pairs * 220 - moves * 6 - seconds * 2;
  return max(pairs * 60, raw);
}

class MemoryMatchView extends StatefulWidget {
  const MemoryMatchView({super.key});
  @override
  State<MemoryMatchView> createState() => _MemoryMatchViewState();
}

class _MemoryMatchViewState extends State<MemoryMatchView> {
  final _rng = Random();
  final _focus = FocusNode();
  _Diff _diff = _Diff.medium;
  List<_Card> _cards = [];
  List<bool> _matched = [];
  final List<int> _open = [];
  bool _lock = true, _peek = true, _paused = false, _finished = false, _submitted = false;
  int _moves = 0, _seconds = 0, _pairsFound = 0, _score = 0;
  Timer? _timer, _peekTimer, _flipTimer;

  int get _cols => _diff == _Diff.hard ? 6 : 4;
  int get _pairCount => switch (_diff) { _Diff.easy => 6, _Diff.medium => 8, _Diff.hard => 12 };

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _peekTimer?.cancel();
    _flipTimer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _sfx(String n) {
    try {
      Get.find<AudioService>().playSfx(n);
    } catch (_) {}
  }

  void _newGame() {
    _timer?.cancel();
    _peekTimer?.cancel();
    _flipTimer?.cancel();
    final chars = [...kCharacters]..shuffle(_rng);
    final items = <_Card>[
      for (final c in chars.take(min(9, _pairCount)))
        _Card(c.id, c.name, c.primary, character: c),
    ];
    if (_pairCount > 9) {
      const extras = <(String, String, IconData, Color)>[
        ('vote', 'Vote', Icons.how_to_vote, AppColors.secondary),
        ('mic', 'Rally Mic', Icons.mic, AppColors.primary),
        ('poster', 'Poster', Icons.campaign, Color(0xFF6C4AB0)),
        ('chai', 'Chai', Icons.coffee, Color(0xFF9C6644)),
      ];
      for (final e in extras) {
        items.add(_Card(e.$1, e.$2, e.$4, icon: e.$3));
      }
    }
    _cards = [...items, ...items]..shuffle(_rng);
    _matched = List.filled(_cards.length, false);
    _open.clear();
    _moves = 0;
    _seconds = 0;
    _pairsFound = 0;
    _score = 0;
    _finished = false;
    _submitted = false;
    _paused = false;
    _peek = true;
    _lock = true;
    _schedulePeekEnd(const Duration(milliseconds: 1400));
    if (mounted) setState(() {});
  }

  void _schedulePeekEnd(Duration delay) {
    _peekTimer?.cancel();
    _peekTimer = Timer(delay, () {
      if (!mounted) return;
      if (_paused) {
        // Don't end the memorise peek while paused behind the overlay.
        _schedulePeekEnd(const Duration(milliseconds: 400));
        return;
      }
      setState(() {
        _peek = false;
        _lock = false;
      });
      _startTimer();
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused || _finished || _peek) return;
      setState(() => _seconds++);
    });
  }

  bool _isFaceUp(int i) => _peek || _matched[i] || _open.contains(i);

  void _tap(int i) {
    if (_lock || _paused || _finished || _isFaceUp(i)) return;
    _sfx('pop');
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    _moves++;
    final a = _open[0], b = _open[1];
    if (_cards[a].keyId == _cards[b].keyId) {
      _lock = true;
      _flipTimer = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        setState(() {
          _matched[a] = _matched[b] = true;
          _open.clear();
          _pairsFound++;
          _lock = false;
        });
        final matchedChar = _cards[a].character;
        if (matchedChar != null) {
          playCharacterSound(matchedChar.id);
        } else {
          _sfx('coin');
        }
        if (_pairsFound == _pairCount) _finish();
      });
    } else {
      _lock = true;
      _flipTimer = Timer(const Duration(milliseconds: 850), () {
        if (!mounted) return;
        setState(() {
          _open.clear();
          _lock = false;
        });
        _sfx('wrong');
      });
    }
    setState(() {});
  }

  void _finish() {
    _finished = true;
    _timer?.cancel();
    _score = memoryScore(pairs: _pairCount, moves: _moves, seconds: _seconds);
    _sfx('win');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('memory_match', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['memory_match'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  String get _time {
    final m = _seconds ~/ 60, s = _seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.keyP || e.logicalKey == LogicalKeyboardKey.escape) {
      setState(() => _paused = !_paused);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.keyR) {
      _newGame();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return GameShell(
      title: 'Neta Memory Match',
      hud: [_chip(Icons.touch_app, '$_moves moves'), _chip(Icons.timer, _time), _chip(Icons.favorite, '$_pairsFound/$_pairCount')],
      onPause: () => setState(() => _paused = !_paused),
      onRestart: _newGame,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final d in _Diff.values)
                        ChoiceChip(
                          label: Text(switch (d) {
                            _Diff.easy => 'Easy 4×3',
                            _Diff.medium => 'Medium 4×4',
                            _Diff.hard => 'Hard 6×4',
                          }),
                          selected: _diff == d,
                          onSelected: (_) {
                            _sfx('select');
                            _diff = d;
                            _newGame();
                          },
                        ),
                    ],
                  ),
                ),
                Text(_peek ? 'Yaad karo! Memorise the cards…' : 'Tap two cards to find a pair',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (_, cons) {
                        const pad = 12.0;
                        const gap = 9.0;
                        final rows = (_cards.length / _cols).ceil();
                        final maxW = min(cons.maxWidth - pad * 2, 680.0);
                        final maxH = max(120.0, cons.maxHeight - pad * 2);
                        final preferredRatio = _diff == _Diff.hard ? 0.85 : 0.82;
                        final cellH = (maxH - gap * (rows - 1)) / rows;
                        final cellWByH = cellH * preferredRatio;
                        final cellWByW = (maxW - gap * (_cols - 1)) / _cols;
                        final cellW = min(cellWByH, cellWByW);
                        final gridW = cellW * _cols + gap * (_cols - 1);
                        final gridH = (cellW / preferredRatio) * rows + gap * (rows - 1);
                        return SizedBox(
                          width: gridW,
                          height: min(maxH, gridH),
                          child: GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: _cols,
                              crossAxisSpacing: gap,
                              mainAxisSpacing: gap,
                              childAspectRatio: preferredRatio,
                            ),
                            itemCount: _cards.length,
                            itemBuilder: (_, i) => _cardWidget(i),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (_paused && !_finished) _pauseOverlay(),
            if (_finished)
              Center(
                child: GameOverPanel(
                  title: 'Sab Jodi Mil Gayi!',
                  score: _score,
                  best: _best,
                  subtitle: '$_moves moves · $_time · ${_diff.name}',
                  onRestart: _newGame,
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

  Widget _pauseOverlay() => Positioned.fill(
        child: Container(
          color: AppColors.ink.withValues(alpha: 0.72),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Paused', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              ElevatedButton(onPressed: () => setState(() => _paused = false), child: const Text('Resume')),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _newGame,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Restart'),
              ),
            ]),
          ),
        ),
      );

  Widget _cardWidget(int i) {
    final card = _cards[i];
    final up = _isFaceUp(i);
    return GestureDetector(
      onTap: () => _tap(i),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: up ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
        builder: (_, v, __) {
          final showFront = v > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(pi * v),
            child: showFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(pi),
                    child: _front(card, _matched[i]),
                  )
                : _back(),
          );
        },
      ),
    );
  }

  Widget _front(_Card card, bool matched) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: matched ? AppColors.secondary : card.color, width: matched ? 3.5 : 2.5),
          boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.14), blurRadius: 5, offset: const Offset(0, 3))],
        ),
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: card.character != null
                  ? FittedBox(child: NetaAvatar(character: card.character!, size: 72, pose: NetaPose.idle))
                  : Icon(card.icon, size: 46, color: card.color),
            ),
            Text(card.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.ink)),
            if (matched) const Icon(Icons.check_circle, size: 14, color: AppColors.secondary),
          ],
        ),
      );

  Widget _back() => Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.accent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _StripePainter()),
            ),
            const Center(child: Icon(Icons.how_to_vote, size: 34, color: Colors.white)),
          ],
        ),
      );
}

class _StripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 5;
    for (var x = -size.height; x < size.width; x += 18) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
