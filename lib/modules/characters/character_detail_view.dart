import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../app/theme/app_theme.dart';
import '../../data/characters.dart';
import '../../data/games_catalog.dart';
import '../../data/services/audio_service.dart';
import '../../games/shared/character_sprite.dart';
import '../../shared/widgets/disclaimer_text.dart';
import '../../shared/widgets/stat_bar.dart';

/// Character detail featuring an interactive HD 3D-style turntable stage
/// (drag to tilt/rotate, scroll/pinch to zoom, tap for action pose + voice),
/// plus an optional toggle to view the raw `.glb` mesh in `model_viewer_plus`.
class CharacterDetailView extends StatefulWidget {
  const CharacterDetailView({super.key});

  @override
  State<CharacterDetailView> createState() => _CharacterDetailViewState();
}

class _CharacterDetailViewState extends State<CharacterDetailView> {
  bool _autoRotate = true;
  bool _showAction = false;
  bool _useRawGlb = false;

  NetaCharacter get _character =>
      characterById(Get.parameters['id'] ?? kCharacters.first.id);

  void _sfx(String name) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playSfx(name);
      }
    } catch (_) {}
  }

  void _playVoice(String id) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playCharacterVoice(id);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ch = _character;
    final shortcuts = kGames
        .where((g) => const <String>{
              'kursi_dangal',
              'sansad_sprint',
              'kursi_race',
              'vote_catcher',
            }.contains(g.id))
        .toList();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text('${ch.name} · 3D'),
        actions: <Widget>[
          IconButton(
            tooltip: _autoRotate ? 'Pause rotation' : 'Auto-rotate',
            icon: Icon(_autoRotate ? Icons.pause_circle : Icons.threesixty),
            onPressed: () {
              _sfx('click');
              setState(() => _autoRotate = !_autoRotate);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: <Widget>[
            // ---- Interactive Character Stage (HD Studio 3D or raw GLB) ----
            Container(
              height: 380,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    ch.primary.withValues(alpha: 0.28),
                    AppColors.ink.withValues(alpha: 0.14),
                    ch.accent.withValues(alpha: 0.14),
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: ch.primary.withValues(alpha: 0.4),
                  width: 1.5,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: ch.primary.withValues(alpha: 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: _useRawGlb
                        ? ModelViewer(
                            key: ValueKey<String>('${ch.id}-$_autoRotate'),
                            src: kIsWeb ? 'assets/${ch.modelAsset}' : ch.modelAsset,
                            poster: kIsWeb ? 'assets/${ch.spriteAsset}' : ch.spriteAsset,
                            alt: '3D model of ${ch.name}',
                            loading: Loading.eager,
                            reveal: Reveal.auto,
                            autoRotate: _autoRotate,
                            autoRotateDelay: 1200,
                            cameraControls: true,
                            disablePan: true,
                            cameraOrbit: '0deg 80deg 120%',
                            fieldOfView: '32deg',
                            shadowIntensity: 1.0,
                            shadowSoftness: 0.7,
                            exposure: 1.15,
                            backgroundColor: Colors.transparent,
                          )
                        : _Interactive3DStage(
                            character: ch,
                            action: _showAction,
                            autoRotate: _autoRotate,
                            onTap: () {
                              _playVoice(ch.id);
                              setState(() => _showAction = !_showAction);
                            },
                          ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            _useRawGlb ? Icons.threesixty : Icons.touch_app,
                            size: 15,
                            color: AppColors.ink,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _useRawGlb
                                ? 'Drag to rotate · scroll to zoom'
                                : 'Drag to tilt · scroll to zoom · tap for pose + voice',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 12,
                    child: SegmentedButton<bool>(
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: WidgetStateProperty.resolveWith<Color>(
                          (states) => states.contains(WidgetState.selected)
                              ? ch.primary
                              : Colors.white.withValues(alpha: 0.9),
                        ),
                        foregroundColor: WidgetStateProperty.resolveWith<Color>(
                          (states) => states.contains(WidgetState.selected)
                              ? Colors.white
                              : AppColors.ink,
                        ),
                      ),
                      showSelectedIcon: false,
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.auto_awesome, size: 15),
                          label: Text('HD Art', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.view_in_ar, size: 15),
                          label: Text('GLB', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ],
                      selected: <bool>{_useRawGlb},
                      onSelectionChanged: (sel) {
                        _sfx('click');
                        setState(() => _useRawGlb = sel.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // ---- Sprite + identity ----
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GestureDetector(
                  onTap: () {
                    _playVoice(ch.id);
                    setState(() => _showAction = !_showAction);
                  },
                  child: Column(
                    children: <Widget>[
                      CharacterSprite(
                        character: ch,
                        height: 190,
                        action: _showAction,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _showAction ? 'Action pose' : 'Tap for action pose',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.ink.withValues(alpha: 0.55),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        ch.name,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        ch.title,
                        style: TextStyle(
                          color: ch.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _playVoice(ch.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: ch.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: ch.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(Icons.volume_up, size: 18, color: ch.primary),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  '"${ch.catchphrase}"',
                                  style: const TextStyle(
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      StatBar(
                        label: 'Power',
                        value: ch.power,
                        color: AppColors.danger,
                        icon: Icons.fitness_center,
                      ),
                      StatBar(
                        label: 'Speed',
                        value: ch.speed,
                        color: AppColors.secondary,
                        icon: Icons.speed,
                      ),
                      StatBar(
                        label: 'Health',
                        value: ch.health,
                        color: AppColors.primary,
                        icon: Icons.favorite,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Play with ${ch.name}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (final game in shortcuts)
                  FilledButton.tonalIcon(
                    onPressed: () {
                      _sfx('select');
                      Get.toNamed(game.route);
                    },
                    icon: Icon(game.icon, size: 18),
                    label: Text(game.title),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            const DisclaimerText(fontSize: 11),
          ],
        ),
      ),
    );
  }
}

/// Interactive HD turntable stage displaying the Pixar-style character art
/// with 3D perspective tilt/rotation, scroll/pinch zoom, rotating glowing
/// pedestal, floating sparkles, and smooth breathing animation.
class _Interactive3DStage extends StatefulWidget {
  final NetaCharacter character;
  final bool action;
  final bool autoRotate;
  final VoidCallback onTap;

  const _Interactive3DStage({
    required this.character,
    required this.action,
    required this.autoRotate,
    required this.onTap,
  });

  @override
  State<_Interactive3DStage> createState() => _Interactive3DStageState();
}

class _Interactive3DStageState extends State<_Interactive3DStage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _t = 0;
  double _yaw = 0;
  double _pitch = 0;
  double _zoom = 1.0;
  bool _dragging = false;
  Duration? _last;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = _last == null
          ? 0.016
          : math.min(0.05, (elapsed - _last!).inMicroseconds / 1e6);
      _last = elapsed;
      if (!mounted) return;
      _t += dt;
      if (!_dragging && widget.autoRotate) {
        _yaw = math.sin(_t * 0.9) * 0.34;
        _pitch = math.cos(_t * 0.65) * 0.06;
      }
      setState(() {});
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.character;
    final breath = math.sin(_t * 2.8) * 5.0;
    final scale = _zoom * (1.0 + math.sin(_t * 2.8) * 0.014);

    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          setState(() {
            _zoom = (_zoom - event.scrollDelta.dy * 0.0012).clamp(0.75, 1.45);
          });
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onScaleStart: (_) => _dragging = true,
        onScaleUpdate: (d) {
          setState(() {
            _yaw = (_yaw + d.focalPointDelta.dx * 0.012).clamp(-0.85, 0.85);
            _pitch = (_pitch - d.focalPointDelta.dy * 0.006).clamp(-0.28, 0.28);
            if (d.scale != 1.0) {
              _zoom = (_zoom * (0.98 + d.scale * 0.02)).clamp(0.75, 1.45);
            }
          });
        },
        onScaleEnd: (_) => _dragging = false,
        child: CustomPaint(
          painter: _StageBackdropPainter(
            primary: ch.primary,
            accent: ch.accent == Colors.white ? AppColors.accent : ch.accent,
            t: _t,
            yaw: _yaw,
          ),
          child: Center(
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateX(_pitch)
                ..rotateY(_yaw)
                ..scaleByDouble(scale, scale, 1.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -10 + breath),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: CharacterSprite(
                    key: ValueKey<String>('${ch.id}-${widget.action}'),
                    character: ch,
                    height: 295,
                    action: widget.action,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageBackdropPainter extends CustomPainter {
  final Color primary;
  final Color accent;
  final double t;
  final double yaw;

  const _StageBackdropPainter({
    required this.primary,
    required this.accent,
    required this.t,
    required this.yaw,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.50;

    // Hero glow halo following tilt slightly for parallax depth
    final haloCenter = Offset(cx - yaw * 32, cy);
    canvas.drawCircle(
      haloCenter,
      size.height * 0.44,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            accent.withValues(alpha: 0.34),
            primary.withValues(alpha: 0.16),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: haloCenter, radius: size.height * 0.44),
        ),
    );

    // Pedestal disc under character
    final pedCenter = Offset(cx, size.height * 0.85);
    canvas.drawOval(
      Rect.fromCenter(center: pedCenter, width: 250, height: 52),
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            primary.withValues(alpha: 0.52),
            primary.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCenter(center: pedCenter, width: 250, height: 52)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: pedCenter, width: 204, height: 38),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = accent.withValues(alpha: 0.72),
    );
    canvas.drawOval(
      Rect.fromCenter(center: pedCenter, width: 150, height: 24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    // Orbiting depth sparkles
    for (var i = 0; i < 8; i++) {
      final a = t * 1.15 + i * math.pi / 4 + yaw * 1.6;
      final ox = cx + math.cos(a) * (115 + (i % 2) * 28);
      final oy = cy + math.sin(a * 0.9) * 95;
      final depth = (math.sin(a) + 1) / 2;
      canvas.drawCircle(
        Offset(ox, oy),
        2.5 + depth * 4.0,
        Paint()..color = (i.isEven ? accent : Colors.white).withValues(alpha: 0.25 + depth * 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StageBackdropPainter old) => true;
}
