import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme/app_theme.dart';
import '../../data/games_catalog.dart';
import '../../data/models/leaderboard_entry.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/score_service.dart';

class LeaderboardView extends StatefulWidget {
  const LeaderboardView({super.key});

  @override
  State<LeaderboardView> createState() => _LeaderboardViewState();
}

class _LeaderboardViewState extends State<LeaderboardView> {
  /// 'overall' or a game id.
  String _selected = 'overall';
  bool _loading = true;
  List<LeaderboardEntry> _entries = const <LeaderboardEntry>[];

  ScoreService get _scores => Get.find<ScoreService>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _sfx(String name) {
    try {
      if (Get.isRegistered<AudioService>()) {
        Get.find<AudioService>().playSfx(name);
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final entries = _selected == 'overall'
        ? await _scores.fetchOverallLeaderboard()
        : await _scores.fetchLeaderboard(_selected);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  void _select(String id) {
    if (_selected == id) return;
    _sfx('click');
    setState(() => _selected = id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: const Text('Leaderboard'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading
                ? null
                : () {
                    _sfx('click');
                    _load();
                  },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: const Icon(Icons.emoji_events, size: 16),
                      label: const Text('Overall'),
                      selected: _selected == 'overall',
                      onSelected: (_) => _select('overall'),
                    ),
                  ),
                  for (final game in kGames)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(game.title),
                        selected: _selected == game.id,
                        onSelected: (_) => _select(game.id),
                      ),
                    ),
                ],
              ),
            ),
            Obx(() {
              if (!_scores.lastFetchOffline.value || _loading) {
                return const SizedBox.shrink();
              }
              return Container(
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.cloud_off_outlined,
                        size: 18, color: AppColors.secondary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Offline / guest mode — showing your local best. '
                        'Login with the server running to see everyone.',
                      ),
                    ),
                  ],
                ),
              );
            }),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _entries.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No scores yet. Play a game and set the first record!',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                            itemCount: _entries.length,
                            itemBuilder: (context, index) {
                              final entry = _entries[index];
                              return Card(
                                child: ListTile(
                                  leading: _RankBadge(rank: entry.rank),
                                  title: Text(
                                    entry.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: _selected == 'overall'
                                      ? const Text('Total of all bests')
                                      : Text(gameById(_selected).title),
                                  trailing: Text(
                                    '${entry.score}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;

  const _RankBadge({required this.rank});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData? medal;
    switch (rank) {
      case 1:
        color = const Color(0xFFF2B705); // gold
        medal = Icons.emoji_events;
      case 2:
        color = const Color(0xFF9AA5B1); // silver
        medal = Icons.emoji_events;
      case 3:
        color = const Color(0xFFCD7F32); // bronze
        medal = Icons.emoji_events;
      default:
        color = AppColors.ink.withValues(alpha: 0.12);
        medal = null;
    }
    return CircleAvatar(
      backgroundColor: color,
      foregroundColor: rank <= 3 ? Colors.white : AppColors.ink,
      child: medal != null
          ? Icon(medal, size: 20)
          : Text('$rank', style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}
