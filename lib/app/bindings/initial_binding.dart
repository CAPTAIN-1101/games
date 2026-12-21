import 'package:get/get.dart';
import '../../data/services/storage_service.dart';
import '../../data/services/audio_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/score_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.putAsync<StorageService>(() => StorageService().init(), permanent: true);
    Get.putAsync<AudioService>(() => AudioService().init(), permanent: true);
    Get.put<AuthService>(AuthService(), permanent: true);
    Get.put<ScoreService>(ScoreService(), permanent: true);
  }
}
