import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/games/shared/game_shell.dart';

class GameOverPanel extends StatelessWidget {
  final String title;
  final int score;
  final int best;
  final VoidCallback onRestart;
  final String? subtitle;
  const GameOverPanel({
    super.key,
    required this.title,
    required this.score,
    required this.best,
    required this.onRestart,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final newBest = score >= best && score > 0;
    return Positioned.fill(
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.55),
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (newBest)
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 2200),
                  builder: (_, v, __) => CustomPaint(painter: _StarConfettiPainter(v)),
                ),
              ),
            Card(
              margin: const EdgeInsets.all(24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(newBest ? Icons.emoji_events : Icons.flag,
                        size: 54, color: newBest ? AppColors.accent : AppColors.primary),
                    const SizedBox(height: 8),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.black54, fontSize: 15)),
                    ],
                    if (newBest) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text('★ NEW BEST! ★',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, color: AppColors.ink)),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ScoreBox(label: 'SCORE', value: score, color: AppColors.primary),
                        const SizedBox(width: 14),
                        _ScoreBox(
                            label: 'BEST',
                            value: math.max(best, score),
                            color: AppColors.secondary),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: 220,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          playSfx('click');
                          onRestart();
                        },
                        icon: const Icon(Icons.replay),
                        label: const Text('Play Again'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 220,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          playSfx('click');
                          Get.offAllNamed('/hub');
                        },
                        icon: const Icon(Icons.home),
                        label: const Text('Home'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _ScoreBox({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
          Text('$value',
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _StarConfettiPainter extends CustomPainter {
  final double v; // 0..1 fall progress
  const _StarConfettiPainter(this.v);
  static const _colors = [
    AppColors.accent,
    AppColors.primary,
    AppColors.secondary,
    AppColors.danger,
    Color(0xFF2E7FC2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42);
    for (var i = 0; i < 70; i++) {
      final x0 = rnd.nextDouble();
      final speed = 0.55 + rnd.nextDouble() * 0.8;
      final phase = rnd.nextDouble();
      final sizeStar = 5 + rnd.nextDouble() * 8;
      final color = _colors[i % _colors.length];
      final y = ((phase + v * speed) % 1.15) * size.height - 20;
      final x = x0 * size.width + math.sin((v * 6 + phase * 9)) * 18;
      final rot = phase * math.pi * 2 + v * 7;
      final path = Path();
      for (var k = 0; k < 10; k++) {
        final r = k.isEven ? sizeStar : sizeStar * 0.45;
        final a = rot + k * math.pi / 5;
        final p = Offset(x + math.cos(a) * r, y + math.sin(a) * r);
        if (k == 0) { path.moveTo(p.dx, p.dy); } else { path.lineTo(p.dx, p.dy); }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.92));
    }
  }

  @override
  bool shouldRepaint(_StarConfettiPainter old) => old.v != v;
}
