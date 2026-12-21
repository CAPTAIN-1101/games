class LeaderboardEntry {
  final int rank; final String name; final int score; final String gameId;
  const LeaderboardEntry({required this.rank, required this.name, required this.score, required this.gameId});
  factory LeaderboardEntry.fromJson(Map<String, dynamic> j, {int rank = 0, String gameId = ''}) => LeaderboardEntry(
    rank: (j['rank'] as num?)?.toInt() ?? rank,
    name: '${j['name'] ?? 'Player'}',
    score: (j['score'] as num?)?.toInt() ?? 0,
    gameId: '${j['gameId'] ?? gameId}');
}
