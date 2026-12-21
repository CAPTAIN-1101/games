import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../app/config/api_config.dart';
import '../models/user_profile.dart';
import 'score_service.dart';
import 'storage_service.dart';

/// Optional account against the Node backend. The guest demo never depends
/// on this service: when [user] is null the app is in guest mode.
///
/// Every method returns a friendly error string (or null on success) and
/// never throws.
class AuthService extends GetxService {
  final Rxn<UserProfile> user = Rxn<UserProfile>();
  final RxBool isLoggedIn = false.obs;

  String? accessToken;
  String? _refreshToken;

  static const Duration _timeout = Duration(seconds: 8);
  static const String networkError =
      'Cannot reach server. Play as Guest or check API URL in Settings.';

  static const String _kAccess = 'auth_access_token';
  static const String _kRefresh = 'auth_refresh_token';
  static const String _kUser = 'auth_user_json';

  StorageService? get _storage {
    try {
      return Get.isRegistered<StorageService>()
          ? Get.find<StorageService>()
          : null;
    } catch (_) {
      return null;
    }
  }

  Map<String, String> get _jsonHeaders => <String, String>{
        'Content-Type': 'application/json',
        if (accessToken != null) 'Authorization': 'Bearer $accessToken',
      };

  // ---- Session persistence ----------------------------------------------

  Future<void> _saveSession(Map<String, dynamic> body) async {
    final rawUser = body['user'];
    if (rawUser is Map) {
      user.value = UserProfile.fromJson(
        rawUser.map((k, v) => MapEntry('$k', v)),
      );
    }
    final newAccess = body['accessToken'];
    if (newAccess is String && newAccess.isNotEmpty) accessToken = newAccess;
    final newRefresh = body['refreshToken'];
    if (newRefresh is String && newRefresh.isNotEmpty) {
      _refreshToken = newRefresh;
    }
    isLoggedIn.value = user.value != null && accessToken != null;
    final storage = _storage;
    if (storage != null) {
      await storage.setString(_kAccess, accessToken);
      await storage.setString(_kRefresh, _refreshToken);
      await storage.setString(
        _kUser,
        user.value == null ? null : jsonEncode(user.value!.toJson()),
      );
    }
  }

  Future<void> _clearSession() async {
    user.value = null;
    accessToken = null;
    _refreshToken = null;
    isLoggedIn.value = false;
    final storage = _storage;
    if (storage != null) {
      await storage.setString(_kAccess, null);
      await storage.setString(_kRefresh, null);
      await storage.setString(_kUser, null);
    }
  }

  void _syncPendingScores() {
    try {
      if (Get.isRegistered<ScoreService>()) {
        unawaited(Get.find<ScoreService>().syncPending());
      }
    } catch (_) {}
  }

  // ---- HTTP helpers -------------------------------------------------------

  Map<String, dynamic>? _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', v));
      }
    } catch (_) {}
    return null;
  }

  String _errorMessage(http.Response response, String fallback) {
    final body = _decode(response);
    final error = body?['error'];
    if (error is Map) {
      final message = error['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    final message = body?['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    return fallback;
  }

  bool _isOk(http.Response response) =>
      response.statusCode >= 200 && response.statusCode < 300;

  // ---- Public API ---------------------------------------------------------

  /// Returns null on success, otherwise a friendly error message.
  Future<String?> register({
    required String name,
    required int age,
    required String mobile,
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/register'),
            headers: _jsonHeaders,
            body: jsonEncode(<String, dynamic>{
              'name': name.trim(),
              'age': age,
              'mobile': mobile.trim(),
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(_timeout);
      if (!_isOk(response)) {
        return _errorMessage(response, 'Sign up failed. Please try again.');
      }
      final body = _decode(response);
      if (body == null) return 'Unexpected response from server.';
      await _saveSession(body);
      _syncPendingScores();
      return null;
    } catch (_) {
      return networkError;
    }
  }

  /// [identifier] may be a mobile number or an email address.
  Future<String?> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/login'),
            headers: _jsonHeaders,
            body: jsonEncode(<String, dynamic>{
              'identifier': identifier.trim(),
              'password': password,
            }),
          )
          .timeout(_timeout);
      if (!_isOk(response)) {
        return _errorMessage(
          response,
          'Login failed. Check your details and try again.',
        );
      }
      final body = _decode(response);
      if (body == null) return 'Unexpected response from server.';
      await _saveSession(body);
      _syncPendingScores();
      return null;
    } catch (_) {
      return networkError;
    }
  }

  Future<void> logout() async {
    final refresh = _refreshToken;
    // Clear locally first so the UI updates even if the network hangs.
    await _clearSession();
    if (refresh == null || refresh.isEmpty) return;
    try {
      await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/logout'),
            headers: const <String, String>{
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{'refreshToken': refresh}),
          )
          .timeout(_timeout);
    } catch (_) {}
  }

  /// Restores a stored session on app start. Tries `/me`; on 401 attempts
  /// one refresh. Any failure leaves the app in guest mode.
  Future<void> restoreSession() async {
    try {
      final storage = _storage;
      if (storage == null) return;
      accessToken = storage.getString(_kAccess);
      _refreshToken = storage.getString(_kRefresh);
      final userJson = storage.getString(_kUser);
      if (userJson != null && userJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(userJson);
          if (decoded is Map) {
            user.value = UserProfile.fromJson(
              decoded.map((k, v) => MapEntry('$k', v)),
            );
          }
        } catch (_) {}
      }
      if (accessToken == null || accessToken!.isEmpty) {
        // No usable token: stay guest but keep any cached profile cleared.
        if (_refreshToken == null || _refreshToken!.isEmpty) {
          await _clearSession();
          return;
        }
      }
      isLoggedIn.value = user.value != null && accessToken != null;

      final meError = await _fetchMe();
      if (meError == null) {
        _syncPendingScores();
        return;
      }
      // Access token may have expired: try one refresh, then /me again.
      final refreshed = await _tryRefresh();
      if (refreshed) {
        final retryError = await _fetchMe();
        if (retryError == null) {
          _syncPendingScores();
          return;
        }
      }
      // Server unreachable or session invalid. If we still have a cached
      // profile + tokens, keep them so a later launch can retry; only a
      // definitive 401 from refresh clears the session (handled inside).
      isLoggedIn.value = user.value != null && accessToken != null;
    } catch (_) {
      isLoggedIn.value = user.value != null && accessToken != null;
    }
  }

  /// Returns null on success, an error string otherwise. `'401'` signals an
  /// expired/invalid access token to [restoreSession].
  Future<String?> _fetchMe() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/me'),
            headers: _jsonHeaders,
          )
          .timeout(_timeout);
      if (response.statusCode == 401) return '401';
      if (!_isOk(response)) {
        return _errorMessage(response, 'Could not load your profile.');
      }
      final body = _decode(response);
      if (body == null) return 'Unexpected response from server.';
      final rawUser = body['user'] ?? body;
      if (rawUser is Map) {
        user.value = UserProfile.fromJson(
          rawUser.map((k, v) => MapEntry('$k', v)),
        );
        isLoggedIn.value = accessToken != null;
        await _storage?.setString(_kUser, jsonEncode(user.value!.toJson()));
      }
      return null;
    } catch (_) {
      return networkError;
    }
  }

  Future<bool> _tryRefresh() async {
    final refresh = _refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/refresh'),
            headers: const <String, String>{
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{'refreshToken': refresh}),
          )
          .timeout(_timeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        await _clearSession();
        return false;
      }
      if (!_isOk(response)) return false;
      final body = _decode(response);
      if (body == null) return false;
      await _saveSession(body);
      return accessToken != null;
    } catch (_) {
      return false;
    }
  }

  /// PATCH /api/auth/me — returns null on success, error string otherwise.
  Future<String?> updateProfile({required String name, required int age}) async {
    if (!isLoggedIn.value) return 'Please log in first.';
    try {
      final response = await http
          .patch(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/me'),
            headers: _jsonHeaders,
            body: jsonEncode(<String, dynamic>{'name': name.trim(), 'age': age}),
          )
          .timeout(_timeout);
      if (!_isOk(response)) {
        return _errorMessage(response, 'Could not update your profile.');
      }
      final body = _decode(response);
      final rawUser = body?['user'] ?? body;
      if (rawUser is Map) {
        user.value = UserProfile.fromJson(
          rawUser.map((k, v) => MapEntry('$k', v)),
        );
        await _storage?.setString(_kUser, jsonEncode(user.value!.toJson()));
      } else if (user.value != null) {
        final old = user.value!;
        user.value = UserProfile(
          id: old.id,
          name: name.trim(),
          age: age,
          mobile: old.mobile,
          email: old.email,
        );
        await _storage?.setString(_kUser, jsonEncode(user.value!.toJson()));
      }
      return null;
    } catch (_) {
      return networkError;
    }
  }

  /// Returns null on success, error string otherwise.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!isLoggedIn.value) return 'Please log in first.';
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/change-password'),
            headers: _jsonHeaders,
            body: jsonEncode(<String, dynamic>{
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(_timeout);
      if (!_isOk(response)) {
        return _errorMessage(response, 'Could not change your password.');
      }
      return null;
    } catch (_) {
      return networkError;
    }
  }
}
