import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/characters.dart';
import '../../data/services/audio_service.dart';
import '../../games/shared/character_sprite.dart';
import '../../data/services/auth_service.dart';
import '../../shared/widgets/disclaimer_text.dart';

class TitleView extends StatefulWidget {
  const TitleView({super.key});

  @override
  State<TitleView> createState() => _TitleViewState();
}

class _TitleViewState extends State<TitleView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  AudioService? get _audio {
    try {
      return Get.isRegistered<AudioService>()
          ? Get.find<AudioService>()
          : null;
    } catch (_) {
      return null;
    }
  }

  void _playAsGuest() {
    // User gesture: this is where web audio unlocks and music may start.
    _audio?.startMusic();
    _audio?.playSfx('select');
    Get.offAllNamed(AppRoutes.hub);
  }

  void _goToAuth() {
    _audio?.startMusic();
    _audio?.playSfx('click');
    Get.toNamed(AppRoutes.auth);
  }

  void _showHowToPlay() {
    _audio?.playSfx('click');
    Get.dialog<void>(
      AlertDialog(
        title: const Text('How to play'),
        content: const SingleChildScrollView(
          child: Text(
            'Pick any of the 13 mini-games from the hub — fighting, racing, '
            'running, arcade and brain games, all starring fictional netas.\n\n'
            '• Touch: tap, drag and swipe on screen.\n'
            '• Keyboard: arrow keys / WASD to move, Space for actions, '
            'P or Esc to pause (each game card shows its controls).\n'
            '• Your best score for every game is saved on this device.\n'
            '• Playing as Guest (Demo) needs no account and works offline.\n'
            '• Create a free account only if you want your scores on the '
            'online leaderboard.\n\n'
            'Batao, kursi kiski hogi?',
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Get.back<void>(), child: const Text('Samajh gaya!')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Get.isRegistered<AuthService>()
        ? Get.find<AuthService>()
        : null;
    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _HeroPainter(t: _controller.value),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          CharacterSprite(
                            character: characterById('jogi'),
                            height: 118,
                            action: true,
                          ),
                          CharacterSprite(
                            character: characterById('pradhan'),
                            height: 148,
                            action: true,
                          ),
                          CharacterSprite(
                            character: characterById('didi'),
                            height: 118,
                            action: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'NETA KHEL',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.displayLarge?.copyWith(
                              fontSize: 56,
                              letterSpacing: 1.5,
                              shadows: const <Shadow>[
                                Shadow(
                                  offset: Offset(3, 3),
                                  color: AppColors.accent,
                                ),
                              ],
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '13 satire mini-games · 9 netas in 3D · Kursi ke liye dangal!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (auth != null)
                        Obx(() {
                          final name = auth.user.value?.name;
                          if (auth.isLoggedIn.value &&
                              name != null &&
                              name.isNotEmpty) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: _playAsGuest,
                                  icon: const Icon(Icons.play_arrow),
                                  label: Text('Continue as $name'),
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        }),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _playAsGuest,
                          icon: const Icon(Icons.sports_esports),
                          label: const Text('Play as Guest (Demo)'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _goToAuth,
                          icon: const Icon(Icons.person),
                          label: const Text('Login / Sign Up'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.85),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _showHowToPlay,
                        icon: const Icon(Icons.help_outline),
                        label: const Text('How to play'),
                      ),
                      const SizedBox(height: 20),
                      const DisclaimerCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Painted skyline + falling confetti backdrop (no image assets needed).
class _HeroPainter extends CustomPainter {
  final double t; // 0..1 loop

  const _HeroPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFFFFE3B3), AppColors.bg],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    // Sun
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.14),
      44,
      Paint()..color = AppColors.accent.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.14),
      30,
      Paint()..color = AppColors.accent,
    );

    // Skyline silhouette along the bottom.
    final building = Paint()..color = AppColors.ink.withValues(alpha: 0.14);
    final rng = math.Random(42);
    var x = 0.0;
    while (x < size.width) {
      final w = 34 + rng.nextDouble() * 56;
      final h = 50 + rng.nextDouble() * 130;
      canvas.drawRect(
        Rect.fromLTWH(x, size.height - h, w, h),
        building,
      );
      // Dome on some buildings.
      if (rng.nextBool()) {
        canvas.drawArc(
          Rect.fromLTWH(x + w * 0.2, size.height - h - w * 0.3, w * 0.6, w * 0.6),
          math.pi,
          math.pi,
          true,
          building,
        );
      }
      x += w + 6;
    }

    // Confetti drifting down.
    const colors = <Color>[
      AppColors.primary,
      AppColors.secondary,
      AppColors.accent,
      AppColors.danger,
    ];
    final confettiRng = math.Random(7);
    for (var i = 0; i < 70; i++) {
      final baseX = confettiRng.nextDouble() * size.width;
      final speed = 0.25 + confettiRng.nextDouble() * 0.75;
      final phase = confettiRng.nextDouble();
      final y = ((phase + t * speed) % 1.0) * size.height;
      final sway = math.sin((t * 2 * math.pi) + phase * 6) * 12;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: 0.75);
      canvas.save();
      canvas.translate(baseX + sway, y);
      canvas.rotate(phase * 6 + t * 4);
      canvas.drawRect(const Rect.fromLTWH(-4, -2, 8, 4), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_HeroPainter oldDelegate) => oldDelegate.t != t;
}
