import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app/bindings/initial_binding.dart';
import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';
import 'app/theme/app_theme.dart';
import 'data/services/auth_service.dart';
import 'data/services/score_service.dart';
import 'data/services/storage_service.dart';
import 'data/services/audio_service.dart';
import 'games/shared/character_sprite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Get.putAsync<StorageService>(() => StorageService().init(), permanent: true);
  await Get.putAsync<AudioService>(() => AudioService().init(), permanent: true);
  Get.put<AuthService>(AuthService(), permanent: true);
  Get.put<ScoreService>(ScoreService(), permanent: true);
  await Get.find<AuthService>().restoreSession();
  Get.find<ScoreService>().loadLocalBests();
  // Decode 3D character sprites in background; games fall back to the
  // vector painter until each sprite is ready.
  CharacterSpriteCache.preload();
  runApp(const NetaKhelApp());
}

class NetaKhelApp extends StatelessWidget {
  const NetaKhelApp({super.key});
  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'NETA KHEL — Satire Game Hub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.title,
      getPages: AppPages.pages,
      initialBinding: InitialBinding(),
    );
  }
}
