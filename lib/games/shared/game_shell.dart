import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:neta_khel/app/theme/app_theme.dart';
import 'package:neta_khel/data/services/audio_service.dart';
import 'package:neta_khel/data/services/score_service.dart';

/// Fire-and-forget sfx; never throws even if the service is not registered.
void playSfx(String name) {
  try {
    if (Get.isRegistered<AudioService>()) {
      Get.find<AudioService>().playSfx(name);
    }
  } catch (_) {}
}

/// Fire-and-forget per-character voice catchphrase; never throws.
/// [kind] can be `'select'` (default), `'attack'`, `'special'`, or `'win'`.
void playCharacterSound(String characterId, {String kind = 'select'}) {
  try {
    if (Get.isRegistered<AudioService>()) {
      Get.find<AudioService>().playCharacterVoice(characterId, kind: kind);
    }
  } catch (_) {}
}

/// Submit a score once (caller guards re-entry); never throws.
Future<void> submitGameScore(String gameId, int score) async {
  try {
    if (Get.isRegistered<ScoreService>()) {
      await Get.find<ScoreService>().submitScore(gameId, score);
    }
  } catch (_) {}
}

/// Current local best for [gameId] (0 if unknown / service absent).
int bestFor(String gameId) {
  try {
    if (Get.isRegistered<ScoreService>()) {
      return Get.find<ScoreService>().localBests[gameId] ?? 0;
    }
  } catch (_) {}
  return 0;
}

class GameShell extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> hud;
  final VoidCallback? onPause;
  final VoidCallback? onRestart;
  const GameShell({
    super.key,
    required this.title,
    required this.child,
    this.hud = const [],
    this.onPause,
    this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: const BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    tooltip: 'Back',
                    onPressed: () {
                      playSfx('click');
                      Get.back();
                    },
                  ),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                  ),
                  ...hud,
                  if (onRestart != null)
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      tooltip: 'Restart',
                      onPressed: onRestart,
                    ),
                  _MuteButton(),
                  if (onPause != null)
                    IconButton(
                      icon: const Icon(Icons.pause_circle_filled, color: AppColors.accent),
                      tooltip: 'Pause',
                      onPressed: onPause,
                    ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _MuteButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<AudioService>()) {
      return const IconButton(
        icon: Icon(Icons.volume_up, color: Colors.white),
        tooltip: 'Sound',
        onPressed: null,
      );
    }
    final audio = Get.find<AudioService>();
    return Obx(() => IconButton(
          icon: Icon(audio.muted.value ? Icons.volume_off : Icons.volume_up,
              color: Colors.white),
          tooltip: audio.muted.value ? 'Unmute' : 'Mute',
          onPressed: audio.toggleMute,
        ));
  }
}

/// Small pill used for score / timer / lives in the header or HUD rows.
class HudChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const HudChip({super.key, required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.accent;
    final isDarkText = color == AppColors.ink || color == AppColors.danger || color == AppColors.primary || color == AppColors.secondary;
    final bg = isDarkText
        ? Colors.white.withValues(alpha: 0.92)
        : c.withValues(alpha: 0.20);
    final fg = isDarkText ? c : (color ?? Colors.white);
    final iconColor = isDarkText ? c : (color ?? AppColors.accent);
    final borderCol = isDarkText ? c.withValues(alpha: 0.35) : c.withValues(alpha: 0.72);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderCol, width: 1.5),
        boxShadow: isDarkText
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5)),
        ],
      ),
    );
  }
}

/// Dimmed pause overlay with Resume / Restart / Home.
class PauseOverlay extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onRestart;
  const PauseOverlay({super.key, required this.onResume, required this.onRestart});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: AppColors.ink.withValues(alpha: 0.62),
        alignment: Alignment.center,
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.pause_circle_filled, size: 52, color: AppColors.primary),
                const SizedBox(height: 8),
                const Text('Paused',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 16),
                SizedBox(
                  width: 200,
                  child: ElevatedButton.icon(
                      onPressed: onResume,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Resume')),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 200,
                  child: OutlinedButton.icon(
                      onPressed: onRestart,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Restart')),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 200,
                  child: TextButton.icon(
                      onPressed: () => Get.offAllNamed('/hub'),
                      icon: const Icon(Icons.home),
                      label: const Text('Home')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
