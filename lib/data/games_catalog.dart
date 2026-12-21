import 'package:flutter/material.dart';

class GameInfo {
  final String id;
  final String title;
  final String tagline;
  final String category;
  final String route;
  final IconData icon;
  final Color color;
  final Color secondaryColor;
  final String heroId;
  final String? rivalId;
  final String controls;
  const GameInfo({
    required this.id,
    required this.title,
    required this.tagline,
    required this.category,
    required this.route,
    required this.icon,
    required this.color,
    required this.secondaryColor,
    required this.heroId,
    this.rivalId,
    required this.controls,
  });
}

const List<GameInfo> kGames = [
  GameInfo(id: 'kursi_dangal', title: 'Kursi Dangal', tagline: '1P vs CPU fighting for the big chair', category: 'Fighting', route: '/game/kursi-dangal', icon: Icons.sports_martial_arts, color: Color(0xFFE4572E), secondaryColor: Color(0xFF4B1D52), heroId: 'jogi', rivalId: 'didi', controls: 'A/D move · W jump · S crouch · J punch · K kick · L special'),
  GameInfo(id: 'kursi_race', title: 'Kursi Race', tagline: 'Car racing — first to the rally ground', category: 'Racing', route: '/game/kursi-race', icon: Icons.directions_car, color: Color(0xFF2E7FC2), secondaryColor: Color(0xFF1A2B5C), heroId: 'harul', controls: '←/→ or tap sides to steer · Space nitro'),
  GameInfo(id: 'bike_rally', title: 'Bike Rally Rush', tagline: 'Bike lanes, wheelies and near misses', category: 'Racing', route: '/game/bike-rally', icon: Icons.two_wheeler, color: Color(0xFF7B4AC9), secondaryColor: Color(0xFF2A184D), heroId: 'cyclewala', controls: '←/→ lean · ↑ wheelie · avoid obstacles'),
  GameInfo(id: 'sansad_sprint', title: 'Sansad Sprint', tagline: 'Endless runner — collect the votes', category: 'Runner', route: '/game/sansad-sprint', icon: Icons.directions_run, color: Color(0xFF1B9A85), secondaryColor: Color(0xFF0E3E42), heroId: 'didi', controls: '←/→ switch lane · ↑ jump · ↓ slide · swipe on touch'),
  GameInfo(id: 'vote_catcher', title: 'Vote Catcher', tagline: 'Catch votes and garlands, dodge tomatoes', category: 'Arcade', route: '/game/vote-catcher', icon: Icons.how_to_vote, color: Color(0xFFF29F05), secondaryColor: Color(0xFFC2410C), heroId: 'jhaadu', controls: '←/→ or drag to move the basket'),
  GameInfo(id: 'poster_pop', title: 'Poster Pop', tagline: 'Pop the posters before time runs out', category: 'Arcade', route: '/game/poster-pop', icon: Icons.bubble_chart, color: Color(0xFFD7263D), secondaryColor: Color(0xFF6B1438), heroId: 'thalaiva', controls: 'Tap / click posters · build combos'),
  GameInfo(id: 'memory_match', title: 'Neta Memory Match', tagline: 'Match the pairs, fewest moves wins', category: 'Brain', route: '/game/memory-match', icon: Icons.grid_view, color: Color(0xFF2FA84F), secondaryColor: Color(0xFF134E4A), heroId: 'anna', rivalId: 'mota', controls: 'Tap cards to flip and match'),
  GameInfo(id: 'rally_snake', title: 'Rally Snake', tagline: 'Eat votes, grow the rally, mind the walls', category: 'Arcade', route: '/game/rally-snake', icon: Icons.route, color: Color(0xFF3A86FF), secondaryColor: Color(0xFF1D2D6E), heroId: 'mota', controls: 'Arrows / WASD / swipe to steer'),
  GameInfo(id: 'wall_tod', title: 'Wall Tod', tagline: 'Brick breaker — tod do deewaar!', category: 'Arcade', route: '/game/wall-tod', icon: Icons.view_module, color: Color(0xFF8338EC), secondaryColor: Color(0xFF2B194D), heroId: 'pradhan', controls: '←/→ or drag paddle · Space launch'),
  GameInfo(id: 'helicopter_hawa', title: 'Helicopter Hawa', tagline: 'Tap to fly between the pillars', category: 'Arcade', route: '/game/helicopter-hawa', icon: Icons.flight, color: Color(0xFF00A6A6), secondaryColor: Color(0xFF1D4E89), heroId: 'jogi', controls: 'Tap / Space to flap'),
  GameInfo(id: 'sixer_challenge', title: 'Sixer Challenge', tagline: 'Time the shot, clear the stadium', category: 'Arcade', route: '/game/sixer-challenge', icon: Icons.sports_cricket, color: Color(0xFFEF476F), secondaryColor: Color(0xFF26336B), heroId: 'thalaiva', controls: 'Tap / Space to swing at the right moment'),
  GameInfo(id: 'tug_of_war', title: 'Rassi Kheench', tagline: 'Tug of war — tap faster than the CPU', category: 'Arcade', route: '/game/tug-of-war', icon: Icons.fitness_center, color: Color(0xFFCC7A29), secondaryColor: Color(0xFF542914), heroId: 'anna', rivalId: 'mota', controls: 'Tap button / Space rapidly'),
  GameInfo(id: 'janata_quiz', title: 'Janata Quiz', tagline: '10 fun questions on India and civics', category: 'Brain', route: '/game/janata-quiz', icon: Icons.quiz, color: Color(0xFF118AB2), secondaryColor: Color(0xFF0B3954), heroId: 'pradhan', controls: 'Tap an answer · faster = more points'),
];

GameInfo gameById(String id) => kGames.firstWhere((g) => g.id == id, orElse: () => kGames.first);
const List<String> kGameIds = [
  'kursi_dangal','kursi_race','bike_rally','sansad_sprint','vote_catcher','poster_pop',
  'memory_match','rally_snake','wall_tod','helicopter_hawa','sixer_challenge','tug_of_war','janata_quiz',
];
