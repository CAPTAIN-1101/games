import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/characters.dart';
import '../../data/games_catalog.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/score_service.dart';
import '../../games/shared/character_sprite.dart';
import '../../shared/widgets/disclaimer_text.dart';

class HubView extends StatefulWidget {
  const HubView({super.key});

  @override
  State<HubView> createState() => _HubViewState();
}

class _HubViewState extends State<HubView> {
  static const List<String> _categories = <String>[
    'All',
    'Fighting',
    'Racing',
    'Runner',
    'Arcade',
    'Brain',
  ];

  String _category = 'All';
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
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

  List<GameInfo> get _visibleGames {
    final query = _query.trim().toLowerCase();
    return kGames.where((game) {
      final inCategory = _category == 'All' || game.category == _category;
      final matchesQuery = query.isEmpty ||
          game.title.toLowerCase().contains(query) ||
          game.tagline.toLowerCase().contains(query);
      return inCategory && matchesQuery;
    }).toList();
  }

  void _openGame(GameInfo game) {
    _audio?.startMusic();
    _audio?.playSfx('select');
    Get.toNamed(game.route);
  }

  void _nav(String route) {
    _audio?.playSfx('click');
    Get.toNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final auth =
        Get.isRegistered<AuthService>() ? Get.find<AuthService>() : null;
    final scores =
        Get.isRegistered<ScoreService>() ? Get.find<ScoreService>() : null;
    final games = _visibleGames;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text(
          'NETA KHEL',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1),
        ),
        actions: <Widget>[
          if (_audio != null)
            Obx(
              () => IconButton(
                tooltip: _audio!.muted.value ? 'Unmute' : 'Mute',
                icon: Icon(
                  _audio!.muted.value ? Icons.volume_off : Icons.volume_up,
                ),
                onPressed: () => _audio!.toggleMute(),
              ),
            ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => _nav(AppRoutes.profile),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _nav(AppRoutes.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: auth == null
                    ? const Text(
                        'Namaste, Guest!',
                        style:
                            TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      )
                    : Obx(() {
                        final name = auth.user.value?.name;
                        final greeting =
                            (auth.isLoggedIn.value && name != null && name.isNotEmpty)
                                ? 'Namaste, $name!'
                                : 'Namaste, Guest!';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              greeting,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              auth.isLoggedIn.value
                                  ? 'Your scores sync to the leaderboard.'
                                  : 'Demo mode — scores save on this device. Login to join the leaderboard.',
                              style: TextStyle(
                                color: AppColors.ink.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        );
                      }),
              ),
            ),

            // ---- Meet the Netas in 3D showcase ----
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.view_in_ar, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Meet the Netas in 3D',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _nav(AppRoutes.characters),
                      child: const Text('See all 9'),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                  itemCount: kCharacters.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final ch = kCharacters[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        _audio?.playCharacterVoice(ch.id);
                        Get.toNamed('/characters/${ch.id}');
                      },
                      child: Container(
                        width: 112,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              ch.primary.withValues(alpha: 0.24),
                              ch.primary.withValues(alpha: 0.05),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: ch.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            Expanded(
                              child: CharacterSprite(character: ch, height: 106),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ch.name,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search games…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                child: Row(
                  children: <Widget>[
                    for (final category in _categories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(category),
                          selected: _category == category,
                          onSelected: (_) {
                            _audio?.playSfx('click');
                            setState(() => _category = category);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.sports_esports, size: 19, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      _category == 'All' ? 'All Games (${games.length})' : '$_category (${games.length})',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
            if (games.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text('No games match that search. Try another name!'),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.crossAxisExtent;
                    final columns = width >= 1120
                        ? 4
                        : width >= 780
                            ? 3
                            : width >= 460
                                ? 2
                                : 1;
                    final aspect = columns == 1 ? 1.55 : (width / columns > 300 ? 0.94 : 0.84);
                    return SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: aspect,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final game = games[index];
                          return _GameCard(
                            game: game,
                            best: scores == null ? 0 : scores.bestFor(game.id),
                            scores: scores,
                            onTap: () => _openGame(game),
                          );
                        },
                        childCount: games.length,
                      ),
                    );
                  },
                ),
              ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: DisclaimerText(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              break; // Already on hub.
            case 1:
              _nav(AppRoutes.characters);
            case 2:
              _nav(AppRoutes.leaderboard);
            case 3:
              _nav(AppRoutes.profile);
            case 4:
              _nav(AppRoutes.settings);
          }
        },
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: 'Games',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Characters',
          ),
          NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: 'Leaderboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  final GameInfo game;
  final int best;
  final ScoreService? scores;
  final VoidCallback onTap;

  const _GameCard({
    required this.game,
    required this.best,
    required this.scores,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hero = characterById(game.heroId);
    final rival = game.rivalId == null ? null : characterById(game.rivalId!);
    final isAction = game.id != 'janata_quiz';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: game.color.withValues(alpha: 0.22),
          width: 1.5,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // ---- Illustrated Hero Art Banner ----
              Expanded(
                flex: 12,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    CustomPaint(
                      painter: _GameCoverPainter(
                        gameId: game.id,
                        primary: game.color,
                        secondary: game.secondaryColor,
                      ),
                    ),
                    // Large faded thematic icon watermark
                    Positioned(
                      right: -10,
                      bottom: -14,
                      child: Icon(
                        game.icon,
                        size: 92,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    // Character artwork bursting in front
                    Positioned.fill(
                      top: 8,
                      child: rival == null
                          ? Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 16),
                                child: FractionallySizedBox(
                                  heightFactor: 0.96,
                                  child: CharacterSprite(
                                    character: hero,
                                    height: 180,
                                    action: isAction,
                                  ),
                                ),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomRight,
                                    child: FractionallySizedBox(
                                      heightFactor: 0.92,
                                      child: CharacterSprite(
                                        character: hero,
                                        height: 170,
                                        action: true,
                                      ),
                                    ),
                                  ),
                                ),
                                if (game.id == 'kursi_dangal')
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 24),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(8),
                                        boxShadow: const <BoxShadow>[
                                          BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2)),
                                        ],
                                      ),
                                      child: const Text(
                                        'VS',
                                        style: TextStyle(
                                          color: AppColors.ink,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(width: 4),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomLeft,
                                    child: FractionallySizedBox(
                                      heightFactor: 0.92,
                                      child: CharacterSprite(
                                        character: rival,
                                        height: 170,
                                        action: true,
                                        flip: true,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    // Top-left category pill
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          game.category.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    // Top-right best score badge
                    Positioned(
                      top: 8,
                      right: 8,
                      child: scores != null
                          ? Obx(() {
                              final value = scores!.bestFor(game.id);
                              if (value <= 0) return const SizedBox.shrink();
                              return _BestBadge(value: value);
                            })
                          : (best > 0 ? _BestBadge(value: best) : const SizedBox.shrink()),
                    ),
                  ],
                ),
              ),
              // ---- Structured Info Footer ----
              Expanded(
                flex: 9,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: game.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(game.icon, color: game.color, size: 17),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              game.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: Text(
                          game.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.2,
                            height: 1.25,
                            color: AppColors.ink.withValues(alpha: 0.68),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 32,
                        decoration: BoxDecoration(
                          color: game.color,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(Icons.play_arrow_rounded, color: Colors.white, size: 19),
                            SizedBox(width: 3),
                            Text(
                              'PLAY',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BestBadge extends StatelessWidget {
  final int value;
  const _BestBadge({required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.emoji_events, size: 13, color: AppColors.ink),
          const SizedBox(width: 3),
          Text(
            '$value',
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w900,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Paints rich, game-themed decorative cover backdrops behind the character
/// sprites on every game card so each card looks like a proper game poster.
class _GameCoverPainter extends CustomPainter {
  final String gameId;
  final Color primary;
  final Color secondary;

  const _GameCoverPainter({
    required this.gameId,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[primary, secondary],
        ).createShader(rect),
    );
    // Soft radial spotlight glow behind hero
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.58),
      size.width * 0.52,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: 0.28),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.5, size.height * 0.58),
            radius: size.width * 0.52,
          ),
        ),
    );
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    switch (gameId) {
      case 'kursi_race':
      case 'bike_rally':
      case 'sansad_sprint':
        // Dynamic diagonal speed streaks
        for (var i = 0; i < 6; i++) {
          final y = size.height * (0.14 + i * 0.15);
          canvas.drawLine(Offset(0, y + 18), Offset(size.width, y - 18), linePaint);
        }
      case 'kursi_dangal':
      case 'sixer_challenge':
        // Twin arena spotlight beams
        for (final fx in <double>[0.2, 0.8]) {
          final beam = Path()
            ..moveTo(size.width * fx, 0)
            ..lineTo(size.width * (fx - 0.26), size.height)
            ..lineTo(size.width * (fx + 0.26), size.height)
            ..close();
          canvas.drawPath(beam, Paint()..color = Colors.white.withValues(alpha: 0.12));
        }
      case 'wall_tod':
      case 'poster_pop':
        // Subtle stylized brick pattern
        final brick = Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        const bh = 22.0, bw = 42.0;
        for (var r = 0; r * bh < size.height; r++) {
          final off = r.isEven ? 0.0 : bw / 2;
          for (var x = -bw + off; x < size.width; x += bw) {
            canvas.drawRect(Rect.fromLTWH(x, r * bh, bw - 3, bh - 3), brick);
          }
        }
      case 'tug_of_war':
        // Tension rope stripe across lower middle
        canvas.drawLine(
          Offset(0, size.height * 0.72),
          Offset(size.width, size.height * 0.72),
          Paint()
            ..color = const Color(0xFFFFE5B4).withValues(alpha: 0.45)
            ..strokeWidth = 6,
        );
      case 'helicopter_hawa':
        // Soft cloud puffs
        final cloud = Paint()..color = Colors.white.withValues(alpha: 0.18);
        canvas.drawCircle(Offset(size.width * 0.22, size.height * 0.28), 22, cloud);
        canvas.drawCircle(Offset(size.width * 0.34, size.height * 0.24), 18, cloud);
        canvas.drawCircle(Offset(size.width * 0.78, size.height * 0.32), 20, cloud);
      default:
        // Subtle festive confetti dots
        final dot = Paint()..color = Colors.white.withValues(alpha: 0.16);
        for (var i = 0; i < 14; i++) {
          final x = ((i * 53) % 100) / 100 * size.width;
          final y = ((i * 37) % 100) / 100 * size.height;
          canvas.drawCircle(Offset(x, y), 3 + (i % 3) * 2.0, dot);
        }
    }
    // Bottom subtle vignette for clean transition into white footer
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.74, size.width, size.height * 0.26),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Colors.black.withValues(alpha: 0.22),
          ],
        ).createShader(
          Rect.fromLTWH(0, size.height * 0.74, size.width, size.height * 0.26),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _GameCoverPainter old) =>
      old.gameId != gameId || old.primary != primary || old.secondary != secondary;
}
