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

const double kTugW = 400, kTugH = 420;

/// Pull strength of one tap at a given stamina (0..100).
double tugTapPower(double stamina) => 1.1 + 2.6 * (stamina.clamp(0, 100) / 100);

enum _Phase { ready, pulling, roundEnd, over }

class TugOfWarView extends StatefulWidget {
  const TugOfWarView({super.key});
  @override
  State<TugOfWarView> createState() => _TugOfWarViewState();
}

class _TugOfWarViewState extends State<TugOfWarView> with SingleTickerProviderStateMixin {
  final _rng = Random();
  final _focus = FocusNode();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late List<NetaCharacter> _playerTeam;
  late List<NetaCharacter> _cpuTeam;
  _Phase _phase = _Phase.ready;
  double _pos = 0; // -100 player wins round, +100 CPU wins
  double _stamina = 100;
  double _t = 0, _phaseT = 0, _matchTime = 0;
  double _surgeIn = 6, _surgeT = 0; // surgeT>0 while surging; warning in last 1s before
  double _playerLean = 0, _cpuLean = 0;
  int _playerRounds = 0, _cpuRounds = 0, _taps = 0;
  String _banner = '';
  bool _paused = false, _submitted = false;

  bool get _surging => _surgeT > 0;
  bool get _surgeWarning => !_surging && _surgeIn < 1.0 && _phase == _Phase.pulling;
  int get _score {
    final base = _playerRounds * 300 + (_playerRounds >= 2 ? 250 : 0);
    final speedBonus = _playerRounds >= 2 ? max(0, 300 - _matchTime.round() * 3) : 0;
    final effort = min(120, _taps);
    return base + speedBonus + effort;
  }

  @override
  void initState() {
    super.initState();
    _pickTeams();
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

  void _pickTeams() {
    final shuffled = [...kCharacters]..shuffle(_rng);
    _playerTeam = shuffled.take(3).toList();
    _cpuTeam = shuffled.skip(3).take(3).toList();
  }

  void _restart() {
    setState(() {
      _pickTeams();
      _playerRounds = 0;
      _cpuRounds = 0;
      _taps = 0;
      _matchTime = 0;
      _phase = _Phase.ready;
      _paused = false;
      _submitted = false;
      _banner = '';
      _resetRound();
    });
  }

  void _resetRound() {
    _pos = 0;
    _stamina = 100;
    _surgeIn = 5 + _rng.nextDouble() * 3.5;
    _surgeT = 0;
    _phaseT = 0;
  }

  void _startRound() {
    if (_phase != _Phase.ready) return;
    _phase = _Phase.pulling;
    _sfx('whistle');
    setState(() {});
  }

  void _pull() {
    if (_paused) return;
    if (_phase == _Phase.ready) {
      _startRound();
      return;
    }
    if (_phase != _Phase.pulling) return;
    _taps++;
    _pos -= tugTapPower(_stamina);
    _stamina = max(0, _stamina - 6.5);
    _playerLean = 1;
    if (_taps % 6 == 0) _sfx('whoosh');
    _checkRoundEnd();
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 0.0 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!mounted || dt <= 0 || dt > 0.05 || _paused) return;
    _t += dt;
    _playerLean = max(0, _playerLean - dt * 5);
    _cpuLean = max(0, _cpuLean - dt * 5);
    switch (_phase) {
      case _Phase.pulling:
        _matchTime += dt;
        // Stamina recovers; faster when you ease off.
        _stamina = min(100, _stamina + dt * 17);
        // CPU pull: steady base + telegraphed surges.
        var cpuRate = 6.2 + _cpuRounds * 0.8;
        if (_surging) {
          cpuRate = 17;
          _cpuLean = 1;
          _surgeT -= dt;
          if (_surgeT <= 0) _surgeIn = 5 + _rng.nextDouble() * 3.5;
        } else {
          _surgeIn -= dt;
          if (_surgeIn <= 0) {
            _surgeT = 1.9;
            _sfx('whistle');
          }
        }
        // Slight rubber-banding keeps rounds tense.
        if (_pos < -55) cpuRate += 2.4;
        if (_pos > 55) cpuRate -= 1.6;
        _pos += cpuRate * dt;
        _checkRoundEnd();
      case _Phase.roundEnd:
        _phaseT += dt;
        if (_phaseT > 2.0) {
          if (_playerRounds >= 2 || _cpuRounds >= 2) {
            _finish();
          } else {
            _resetRound();
            _phase = _Phase.ready;
            _banner = '';
          }
        }
      case _Phase.ready:
      case _Phase.over:
        break;
    }
    setState(() {});
  }

  void _checkRoundEnd() {
    if (_phase != _Phase.pulling) return;
    if (_pos <= -100) {
      _playerRounds++;
      _banner = 'Round tumhara! 💪 Zor-daar kheench!';
      _sfx('cheer');
      _phase = _Phase.roundEnd;
      _phaseT = 0;
    } else if (_pos >= 100) {
      _cpuRounds++;
      _banner = 'CPU ne kheench liya! Agla round pakka!';
      _sfx('wrong');
      _phase = _Phase.roundEnd;
      _phaseT = 0;
    }
    _pos = _pos.clamp(-100, 100);
  }

  void _finish() {
    _phase = _Phase.over;
    _sfx(_playerRounds >= 2 ? 'win' : 'gameover');
    if (!_submitted) {
      _submitted = true;
      try {
        Get.find<ScoreService>().submitScore('tug_of_war', _score);
      } catch (_) {}
    }
    setState(() {});
  }

  int get _best {
    var b = 0;
    try {
      b = Get.find<ScoreService>().localBests['tug_of_war'] ?? 0;
    } catch (_) {}
    return max(b, _score);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored; // no holding Space!
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space) {
      _pull();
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
      title: 'Rassi Kheench',
      hud: [
        _chip(Icons.emoji_events, 'You $_playerRounds — $_cpuRounds CPU'),
        _chip(Icons.timer, '${_matchTime.round()}s'),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                  child: Row(
                    children: [
                      const Icon(Icons.bolt, color: AppColors.primary, size: 20),
                      const SizedBox(width: 6),
                      const Text('Stamina', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: _stamina / 100,
                            minHeight: 14,
                            backgroundColor: AppColors.ink.withValues(alpha: 0.12),
                            color: _stamina > 35 ? AppColors.secondary : AppColors.danger,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${_stamina.round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Text('Best of 3 rounds · drag the flag to your side · pace your taps!',
                    style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _pull,
                    onHorizontalDragUpdate: (d) {
                      if (d.delta.dx < -3 && _phase == _Phase.pulling && !_paused) {
                        _pos -= (-d.delta.dx) * 0.28;
                        _playerLean = 1;
                        _stamina = max(0, _stamina - (-d.delta.dx) * 0.16);
                        _checkRoundEnd();
                        setState(() {});
                      }
                    },
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _TugPainter(
                        playerTeam: _playerTeam,
                        cpuTeam: _cpuTeam,
                        pos: _pos,
                        t: _t,
                        playerLean: _playerLean,
                        cpuLean: _cpuLean,
                        surging: _surging,
                      ),
                    ),
                  ),
                ),
                if (_surgeWarning)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(12)),
                    child: const Text('⚠️ CPU zor lagane wala hai — taiyaar!',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  )
                else if (_surging && _phase == _Phase.pulling)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
                    child: const Text('🔥 CPU ZOR LAGA RAHA HAI — KHEENCHO!',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  )
                else
                  const SizedBox(height: 36),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: ElevatedButton.icon(
                      onPressed: _pull,
                      icon: const Icon(Icons.fitness_center, size: 28),
                      label: Text(
                        _phase == _Phase.ready ? 'START — KHEENCHO!' : 'KHEENCHO! (tap / Space)',
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_phase == _Phase.roundEnd)
              Positioned(
                top: 90,
                left: 16,
                right: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(_banner,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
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
                  title: _playerRounds >= 2 ? 'Rassi Champion! 🏆' : 'CPU Jeet Gaya!',
                  score: _score,
                  best: _best,
                  subtitle: 'Rounds $_playerRounds–$_cpuRounds · $_taps pulls · ${_matchTime.round()}s',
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

class _TugPainter extends CustomPainter {
  final List<NetaCharacter> playerTeam, cpuTeam;
  final double pos, t, playerLean, cpuLean;
  final bool surging;
  const _TugPainter({
    required this.playerTeam,
    required this.cpuTeam,
    required this.pos,
    required this.t,
    required this.playerLean,
    required this.cpuLean,
    required this.surging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / kTugW, size.height / kTugH);
    canvas.translate((size.width - kTugW * scale) / 2, (size.height - kTugH * scale) / 2);
    canvas.scale(scale);
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, kTugW, kTugH), const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(board);
    // Sky gradient + sunlit rally clouds
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kTugW, 250),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF69BFE8), Color(0xFFD6F2FB), Color(0xFFFFF4DC)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(0, 0, kTugW, 250)),
    );
    canvas.drawRect(const Rect.fromLTWH(0, 34, kTugW, 82), Paint()..color = const Color(0xFF3E2D61));
    final crowd = [AppColors.accent, Colors.white, AppColors.primary, AppColors.secondary];
    for (var row = 0; row < 4; row++) {
      for (var i = 0; i < 26; i++) {
        final bob = sin(t * (surging ? 12 : 6.5) + i * 1.7 + row * 2).abs() * (surging ? 5 : 2.8);
        canvas.drawCircle(Offset(10 + i * 15.2, 50 + row * 18 - bob), 4.8,
            Paint()..color = crowd[(i + row) % crowd.length]);
      }
    }
    // Bunting swaying
    for (var i = 0; i < 10; i++) {
      final x = i * 44.0;
      final sag = sin(t * 2.5 + i * 0.6) * 2.0;
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + 22, 26 + sag)
        ..lineTo(x + 44, 0)
        ..close();
      canvas.drawPath(path, Paint()..color = [AppColors.primary, AppColors.accent, AppColors.secondary][i % 3]);
    }
    // Ground
    canvas.drawRect(
      const Rect.fromLTWH(0, 250, kTugW, kTugH - 250),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF2D29A), Color(0xFFD6A868)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(const Rect.fromLTWH(0, 250, kTugW, kTugH - 250)),
    );
    canvas.drawRect(const Rect.fromLTWH(0, 250, kTugW, 14), Paint()..color = const Color(0xFF4F9B68));
    // Win zones + centre line
    canvas.drawRect(const Rect.fromLTWH(0, 264, 52, kTugH - 264),
        Paint()..color = AppColors.secondary.withValues(alpha: 0.35));
    canvas.drawRect(const Rect.fromLTWH(kTugW - 52, 264, 52, kTugH - 264),
        Paint()..color = AppColors.danger.withValues(alpha: 0.3));
    final dash = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    for (var y = 268.0; y < kTugH - 8; y += 22) {
      canvas.drawLine(Offset(kTugW / 2, y), Offset(kTugW / 2, y + 12), dash);
    }
    // Clear, unobstructed zone labels at bottom
    _label(canvas, 'YOU', const Offset(28, 392), AppColors.secondary);
    _label(canvas, 'CPU', const Offset(kTugW - 28, 392), AppColors.danger);

    // Rope shifts & vibrates with tension!
    final shift = pos * 0.65;
    final flagX = (kTugW / 2 + pos * 1.44).clamp(52.0, kTugW - 52.0);
    const ropeY = 314.0;
    final vib = (surging ? 3.2 : 1.0 + playerLean * 2.0) * sin(t * 42);
    final rope = Path()
      ..moveTo(14, ropeY)
      ..quadraticBezierTo(kTugW / 2 + shift * 0.25, ropeY + 6 + vib, kTugW - 14, ropeY);
    canvas.drawPath(
      rope,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.2)
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      rope,
      Paint()
        ..color = surging ? const Color(0xFFB45309) : const Color(0xFF8A5A2B)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    // Centre flag
    canvas.drawLine(Offset(flagX, ropeY - 4), Offset(flagX, ropeY + 34),
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 3);
    final flag = Path()
      ..moveTo(flagX, ropeY + 2)
      ..lineTo(flagX + 26, ropeY + 11)
      ..lineTo(flagX, ropeY + 20)
      ..close();
    canvas.drawPath(flag, Paint()..color = AppColors.danger);
    canvas.drawCircle(Offset(flagX, ropeY + 4), 6, Paint()..color = AppColors.accent);

    // All 3v3 teammates stay cleanly inside frame and heave dynamically!
    for (var i = 0; i < 3; i++) {
      final pBaseX = (118.0 - i * 42.0 + shift * 0.45).clamp(16.0, kTugW / 2 - 42.0);
      final pY = 248.0 + (2 - i) * 10.0;
      paintNeta(
        canvas,
        playerTeam[i],
        Rect.fromLTWH(pBaseX - 24, pY, 54, 88),
        pose: NetaPose.pull,
        facingRight: true,
        t: t * (1.2 + playerLean * 1.4) + i * 0.9,
      );
      final cBaseX = (282.0 + i * 42.0 + shift * 0.45).clamp(kTugW / 2 + 42.0, kTugW - 16.0);
      final cY = 248.0 + (2 - i) * 10.0;
      paintNeta(
        canvas,
        cpuTeam[i],
        Rect.fromLTWH(cBaseX - 30, cY, 54, 88),
        pose: NetaPose.pull,
        facingRight: false,
        t: t * (surging ? 2.8 : 1.2 + cpuLean * 1.4) + i * 0.9 + 2,
      );
    }
    if (surging) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, kTugW, kTugH),
        Paint()
          ..color = AppColors.primary.withValues(alpha: 0.08 + 0.06 * sin(t * 18).abs()),
      );
    }
    canvas.restore();
    canvas.drawRRect(board, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink);
  }

  void _label(Canvas canvas, String text, Offset center, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w900)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center.translate(-tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(covariant _TugPainter old) => true;
}
