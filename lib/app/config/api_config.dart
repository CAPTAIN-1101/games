import 'package:get/get.dart';
import '../../data/services/storage_service.dart';

class ApiConfig {
  static const String defaultBaseUrl = 'http://localhost:4000';
  static String get baseUrl {
    try {
      final v = Get.find<StorageService>().getString('api_base_url');
      if (v != null && v.trim().isNotEmpty) return v.trim().replaceAll(RegExp(r'/$'), '');
    } catch (_) {}
    return defaultBaseUrl;
  }
  static Future<void> setBaseUrl(String url) async {
    try { await Get.find<StorageService>().setString('api_base_url', url.trim()); } catch (_) {}
  }
}
