import 'dart:convert';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../app/config/api_config.dart';
import '../../data/games_catalog.dart';
import '../models/leaderboard_entry.dart';
import 'auth_service.dart';
import 'storage_service.dart';

/// Local best scores (always available, guest included) plus optional
/// backend sync when logged in. Scores earned while logged out or offline
/// are queued in storage and pushed by [syncPending] after login/restore.
/// Nothing here ever throws.
class ScoreService extends GetxService {
  final RxMap<String, int> localBests = <String, int>{}.obs;

  /// True when the most recent leaderboard fetch fell back to local data.
  final RxBool lastFetchOffline = false.obs;

  static const Duration _timeout = Duration(seconds: 8);
  static const String _kPending = 'pending_scores';

  StorageService? get _storage {
    try {
      return Get.isRegistered<StorageService>()
          ? Get.find<StorageService>()
          : null;
    } catch (_) {
      return null;
    }
  }

  AuthService? get _auth {
    try {
      return Get.isRegistered<AuthService>() ? Get.find<AuthService>() : null;
    } catch (_) {
      return null;
    }
  }

  bool get _loggedIn => _auth?.isLoggedIn.value ?? false;

  void loadLocalBests() {
    try {
      final stored = _storage?.allBests() ?? <String, int>{};
      localBests.assignAll(stored);
    } catch (_) {}
  }

  int bestFor(String gameId) => localBests[gameId] ?? 0;

  /// Clears local bests (Settings > Reset). Pending queue is left alone.
  Future<void> resetLocalBests() async {
    try {
      await _storage?.clearBests();
      localBests.clear();
    } catch (_) {}
  }

  // ---- Submitting ---------------------------------------------------------

  Future<void> submitScore(String gameId, int score) async {
    try {
      if (score > bestFor(gameId)) {
        localBests[gameId] = score;
        await _storage?.setBestScore(gameId, score);
      }
      if (_loggedIn) {
        final sent = await _postScore(gameId, score);
        if (!sent) await _queuePending(gameId, score);
      } else {
        await _queuePending(gameId, score);
      }
    } catch (_) {}
  }

  Future<bool> _postScore(String gameId, int score) async {
    try {
      final token = _auth?.accessToken;
      if (token == null || token.isEmpty) return false;
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/scores'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(<String, dynamic>{
              'gameId': gameId,
              'score': score,
            }),
          )
          .timeout(_timeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  List<Map<String, dynamic>> _readPending() {
    try {
      final raw = _storage?.getString(_kPending);
      if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => e.map((k, v) => MapEntry('$k', v)))
            .toList();
      }
    } catch (_) {}
    return <Map<String, dynamic>>[];
  }

  Future<void> _writePending(List<Map<String, dynamic>> items) async {
    try {
      await _storage?.setString(
        _kPending,
        items.isEmpty ? null : jsonEncode(items),
      );
    } catch (_) {}
  }

  Future<void> _queuePending(String gameId, int score) async {
    try {
      final items = _readPending();
      // Keep only the best queued score per game to avoid spamming sync.
      items.removeWhere(
        (e) => e['gameId'] == gameId && ((e['score'] as num?)?.toInt() ?? 0) <= score,
      );
      final alreadyBetter = items.any(
        (e) => e['gameId'] == gameId && ((e['score'] as num?)?.toInt() ?? 0) > score,
      );
      if (!alreadyBetter) {
        items.add(<String, dynamic>{'gameId': gameId, 'score': score});
      }
      await _writePending(items);
    } catch (_) {}
  }

  /// Pushes queued scores to the backend. Called after login/restore.
  Future<void> syncPending() async {
    try {
      if (!_loggedIn) return;
      final items = _readPending();
      if (items.isEmpty) return;
      final remaining = <Map<String, dynamic>>[];
      for (final item in items) {
        final gameId = '${item['gameId'] ?? ''}';
        final score = (item['score'] as num?)?.toInt() ?? 0;
        if (gameId.isEmpty) continue;
        final sent = await _postScore(gameId, score);
        if (!sent) remaining.add(item);
      }
      await _writePending(remaining);
    } catch (_) {}
  }

  // ---- Leaderboards -------------------------------------------------------

  /// Sorts by score descending and re-assigns ranks 1..n.
  static List<LeaderboardEntry> sortLeaderboard(
    List<LeaderboardEntry> entries,
  ) {
    final sorted = List<LeaderboardEntry>.of(entries)
      ..sort((a, b) => b.score.compareTo(a.score));
    return <LeaderboardEntry>[
      for (var i = 0; i < sorted.length; i++)
        LeaderboardEntry(
          rank: i + 1,
          name: sorted[i].name,
          score: sorted[i].score,
          gameId: sorted[i].gameId,
        ),
    ];
  }

  List<LeaderboardEntry> _parseEntries(
    http.Response response, {
    required String gameId,
  }) {
    final decoded = jsonDecode(response.body);
    List<dynamic> list = const <dynamic>[];
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map) {
      final candidate =
          decoded['entries'] ?? decoded['leaderboard'] ?? decoded['data'];
      if (candidate is List) list = candidate;
    }
    final entries = <LeaderboardEntry>[];
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      if (item is Map) {
        entries.add(
          LeaderboardEntry.fromJson(
            item.map((k, v) => MapEntry('$k', v)),
            rank: i + 1,
            gameId: gameId,
          ),
        );
      }
    }
    return sortLeaderboard(entries);
  }

  List<LeaderboardEntry> _localFallback(String gameId) {
    final name = _auth?.user.value?.name;
    final displayName =
        (name != null && name.trim().isNotEmpty) ? 'You ($name)' : 'You (Guest)';
    final int score;
    if (gameId.isEmpty || gameId == 'overall') {
      score = localBests.values.fold<int>(0, (sum, v) => sum + v);
    } else {
      score = bestFor(gameId);
    }
    if (score <= 0) return const <LeaderboardEntry>[];
    return <LeaderboardEntry>[
      LeaderboardEntry(rank: 1, name: displayName, score: score, gameId: gameId),
    ];
  }

  Future<List<LeaderboardEntry>> fetchLeaderboard(String gameId) async {
    try {
      final response = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/api/leaderboard/$gameId?limit=20'))
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        lastFetchOffline.value = false;
        return _parseEntries(response, gameId: gameId);
      }
    } catch (_) {}
    lastFetchOffline.value = true;
    return _localFallback(gameId);
  }

  Future<List<LeaderboardEntry>> fetchOverallLeaderboard() async {
    try {
      final response = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/api/leaderboard?limit=20'))
          .timeout(_timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        lastFetchOffline.value = false;
        return _parseEntries(response, gameId: 'overall');
      }
    } catch (_) {}
    lastFetchOffline.value = true;
    return _localFallback('overall');
  }

  /// Sum of all local bests (used for profile/overall summaries).
  int get totalBest =>
      localBests.values.fold<int>(0, (sum, v) => sum + v);

  /// Games the player has a recorded best in, best first.
  List<GameInfo> get playedGames {
    final games = kGames.where((g) => bestFor(g.id) > 0).toList()
      ..sort((a, b) => bestFor(b.id).compareTo(bestFor(a.id)));
    return games;
  }
}
