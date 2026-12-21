# NETA KHEL — Build Contracts (all builders MUST follow)

Package name: `neta_khel`. Imports: `package:neta_khel/...`.
No `withOpacity` (use `withValues(alpha:)`). No TODO, no dead buttons.
Fictional satire only: no real names/likenesses/parties/symbols/quotes.

## Game IDs (13) — catalogue, routes, backend MUST match exactly
kursi_dangal, kursi_race, bike_rally, sansad_sprint, vote_catcher,
poster_pop, memory_match, rally_snake, wall_tod, helicopter_hawa,
sixer_challenge, tug_of_war, janata_quiz

## Characters (lib/data/characters.dart — coordinator-owned, already written)
`NetaCharacter{id,name,title,primary,accent,skin,accessory,catchphrase,power,speed,health}`
`Accessory` enum: pagri, cap, sunglasses, scarf, jhaadu, specs, bun, starGlasses
`const List<NetaCharacter> kCharacters` (8), `characterById(String)`.

## Catalogue (lib/data/games_catalog.dart — coordinator-owned)
`GameInfo{id,title,tagline,category,route,icon,color,controls}`
`const List<GameInfo> kGames`, `gameById(String)`. Categories: Fighting, Racing, Runner, Arcade, Brain.

## Routes (lib/app/routes/app_routes.dart + app_pages.dart — coordinator-owned)
Routes: / (title), /hub, /auth, /characters, /leaderboard, /profile, /settings,
/game/kursi-dangal, /game/kursi-race, /game/bike-rally, /game/sansad-sprint,
/game/vote-catcher, /game/poster-pop, /game/memory-match, /game/rally-snake,
/game/wall-tod, /game/helicopter-hawa, /game/sixer-challenge,
/game/tug-of-war, /game/janata-quiz
View class names (each game file MUST export exactly this):
KursiDangalView, KursiRaceView, BikeRallyView, SansadSprintView,
VoteCatcherView, PosterPopView, MemoryMatchView, RallySnakeView,
WallTodView, HelicopterHawaView, SixerChallengeView, TugOfWarView,
JanataQuizView — in lib/games/<dir>/<dir>_view.dart where dir =
dangal, car_race, bike_race, runner, vote_catcher, poster_pop,
memory_match, snake, brick_breaker, flappy, sixer, tug_of_war, quiz.
Hub views: TitleView (modules/title/title_view.dart), HubView (modules/hub/hub_view.dart),
AuthView (modules/auth/auth_view.dart), CharactersView (modules/characters/characters_view.dart),
LeaderboardView (modules/leaderboard/leaderboard_view.dart),
ProfileView (modules/profile/profile_view.dart), SettingsView (modules/settings/settings_view.dart).

## Services (lib/data/services/ — hub builder owns implementations)
- `AudioService extends GetxService` (audio_service.dart):
  `RxBool muted; RxDouble musicVolume, sfxVolume;`
  `Future<void> playSfx(String name)` — names: click, select, jump, coin, hit,
  punch, kick, block, whoosh, crash, cheer, whistle, pop, correct, wrong,
  gameover, win, engine, bounce, splash. Asset: assets/audio/<name>.wav
  `Future<void> startMusic(); Future<void> stopMusic();`
  `void setMusicVolume(double); void setSfxVolume(double); void toggleMute();`
  `Future<AudioService> init()` loads persisted settings. Never throws.
- `StorageService extends GetxService` (storage_service.dart):
  `Future<StorageService> init(); int bestScore(String gameId);`
  `Future<void> setBestScore(String gameId,int score);`
  `Map<String,int> allBests(); String? getString(String k); Future<void> setString(String k,String? v);`
  `bool getBool(String k,{bool fallback=false}); Future<void> setBool(String k,bool v);`
  `double getDouble(String k,{double fallback=0}); Future<void> setDouble(String k,double v);`
- `AuthService extends GetxService` (auth_service.dart):
  `Rxn<UserProfile> user; RxBool get isLoggedIn; String? accessToken;`
  `Future<String?> register({name,age,mobile,email,password})` returns error or null
  `Future<String?> login({identifier,password})`, `Future<void> logout();`
  `Future<void> restoreSession();` guest = user null.
  UserProfile in lib/data/models/user_profile.dart {id,name,age,mobile,email}.
- `ScoreService extends GetxService` (score_service.dart):
  `RxMap<String,int> localBests;`
  `Future<void> submitScore(String gameId,int score)` — updates local best,
  queues + syncs to backend if logged in, never throws.
  `Future<List<LeaderboardEntry>> fetchLeaderboard(String gameId)` — backend or local fallback.
  LeaderboardEntry in lib/data/models/leaderboard_entry.dart {rank,name,score,gameId}.
- `ApiConfig` (lib/app/config/api_config.dart): `static String baseUrl` persisted via StorageService key 'api_base_url', default 'http://localhost:4000'.

## Shared game widgets (lib/games/shared/ — games-A builder owns)
- `character_painter.dart`: `enum NetaPose{idle,run,jump,duck,punch,kick,block,hit,win,drive,fly,bat}`
  `void paintNeta(Canvas c, NetaCharacter ch, Rect rect, {NetaPose pose=NetaPose.idle, bool facingRight=true, double t=0})`
  `class NetaAvatar extends StatelessWidget {character, size, pose}` draws bust in circle.
- `game_shell.dart`: `GameShell({required String title, required Widget child, List<Widget> hud=const[], VoidCallback? onPause, VoidCallback? onRestart})`
  Header: back (Get.back), title, hud widgets, mute toggle (AudioService), pause btn if onPause.
- `game_over_panel.dart`: `GameOverPanel({required String title, required int score, required int best, required VoidCallback onRestart, String? subtitle})`
  Shows score/best, Play Again + Home (Get.offAllNamed('/hub')) buttons. Confetti-ish stars if score>=best && score>0.
- `countdown.dart` optional.

## Theme (lib/app/theme/app_theme.dart — coordinator-owned)
AppColors: ink #171321, bg #FFF7E8 (cream), primary #E4572E (saffron-orange, generic),
secondary #1B7A6B (teal), accent #F2B705 (marigold), card white, danger #D7263D.
AppTheme.light. Fonts via google_fonts: Baloo 2 display + DM Sans body (fallback safe).

## Every game MUST
- Be playable keyboard + touch, HUD score/lives/timer as relevant, difficulty ramp,
  pause (button and/or Esc/P/Space as apt), game-over panel, restart, home.
- On game over: `Get.find<ScoreService>().submitScore('<gameId>', score)` once.
- Use AudioService sfx for key events. Dispose tickers/timers/controllers.
- Character: pick from kCharacters (select strip or random/opponent) where relevant.
- Keep each game in its own folder; controller+view may be one file if <700 lines.
