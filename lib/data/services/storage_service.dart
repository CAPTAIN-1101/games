import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thin wrapper over [SharedPreferences]. All reads are synchronous after
/// [init]; writes never throw (failures are swallowed so gameplay and the
/// guest demo keep working even if local storage is unavailable).
class StorageService extends GetxService {
  SharedPreferences? _prefs;

  Future<StorageService> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
    return this;
  }

  // ---- Best scores -------------------------------------------------------

  int bestScore(String gameId) {
    try {
      return _prefs?.getInt('best_$gameId') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> setBestScore(String gameId, int score) async {
    try {
      await _prefs?.setInt('best_$gameId', score);
    } catch (_) {}
  }

  Map<String, int> allBests() {
    final result = <String, int>{};
    try {
      final prefs = _prefs;
      if (prefs == null) return result;
      for (final key in prefs.getKeys()) {
        if (key.startsWith('best_')) {
          final value = prefs.getInt(key);
          if (value != null) result[key.substring(5)] = value;
        }
      }
    } catch (_) {}
    return result;
  }

  /// Removes every stored best score (used by Settings > Reset).
  Future<void> clearBests() async {
    try {
      final prefs = _prefs;
      if (prefs == null) return;
      for (final key in prefs.getKeys().toList()) {
        if (key.startsWith('best_')) await prefs.remove(key);
      }
    } catch (_) {}
  }

  // ---- Generic values ----------------------------------------------------

  String? getString(String k) {
    try {
      return _prefs?.getString(k);
    } catch (_) {
      return null;
    }
  }

  /// Passing `null` removes the key.
  Future<void> setString(String k, String? v) async {
    try {
      if (v == null) {
        await _prefs?.remove(k);
      } else {
        await _prefs?.setString(k, v);
      }
    } catch (_) {}
  }

  bool getBool(String k, {bool fallback = false}) {
    try {
      return _prefs?.getBool(k) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> setBool(String k, bool v) async {
    try {
      await _prefs?.setBool(k, v);
    } catch (_) {}
  }

  double getDouble(String k, {double fallback = 0}) {
    try {
      return _prefs?.getDouble(k) ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> setDouble(String k, double v) async {
    try {
      await _prefs?.setDouble(k, v);
    } catch (_) {}
  }
}
