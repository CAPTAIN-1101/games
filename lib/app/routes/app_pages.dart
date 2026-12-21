import 'package:get/get.dart';
import '../../modules/title/title_view.dart';
import '../../modules/hub/hub_view.dart';
import '../../modules/auth/auth_view.dart';
import '../../modules/characters/characters_view.dart';
import '../../modules/characters/character_detail_view.dart';
import '../../modules/leaderboard/leaderboard_view.dart';
import '../../modules/profile/profile_view.dart';
import '../../modules/settings/settings_view.dart';
import '../../games/dangal/dangal_view.dart';
import '../../games/car_race/car_race_view.dart';
import '../../games/bike_race/bike_race_view.dart';
import '../../games/runner/runner_view.dart';
import '../../games/vote_catcher/vote_catcher_view.dart';
import '../../games/poster_pop/poster_pop_view.dart';
import '../../games/memory_match/memory_match_view.dart';
import '../../games/snake/snake_view.dart';
import '../../games/brick_breaker/brick_breaker_view.dart';
import '../../games/flappy/flappy_view.dart';
import '../../games/sixer/sixer_view.dart';
import '../../games/tug_of_war/tug_of_war_view.dart';
import '../../games/quiz/quiz_view.dart';
import 'app_routes.dart';

abstract class AppPages {
  static final pages = <GetPage>[
    GetPage(name: AppRoutes.title, page: () => const TitleView()),
    GetPage(name: AppRoutes.hub, page: () => const HubView()),
    GetPage(name: AppRoutes.auth, page: () => const AuthView()),
    GetPage(name: AppRoutes.characters, page: () => const CharactersView()),
    GetPage(name: AppRoutes.characterDetail, page: () => const CharacterDetailView()),
    GetPage(name: AppRoutes.leaderboard, page: () => const LeaderboardView()),
    GetPage(name: AppRoutes.profile, page: () => const ProfileView()),
    GetPage(name: AppRoutes.settings, page: () => const SettingsView()),
    GetPage(name: '/game/kursi-dangal', page: () => const KursiDangalView()),
    GetPage(name: '/game/kursi-race', page: () => const KursiRaceView()),
    GetPage(name: '/game/bike-rally', page: () => const BikeRallyView()),
    GetPage(name: '/game/sansad-sprint', page: () => const SansadSprintView()),
    GetPage(name: '/game/vote-catcher', page: () => const VoteCatcherView()),
    GetPage(name: '/game/poster-pop', page: () => const PosterPopView()),
    GetPage(name: '/game/memory-match', page: () => const MemoryMatchView()),
    GetPage(name: '/game/rally-snake', page: () => const RallySnakeView()),
    GetPage(name: '/game/wall-tod', page: () => const WallTodView()),
    GetPage(name: '/game/helicopter-hawa', page: () => const HelicopterHawaView()),
    GetPage(name: '/game/sixer-challenge', page: () => const SixerChallengeView()),
    GetPage(name: '/game/tug-of-war', page: () => const TugOfWarView()),
    GetPage(name: '/game/janata-quiz', page: () => const JanataQuizView()),
  ];
}
