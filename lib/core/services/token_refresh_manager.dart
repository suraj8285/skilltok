import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' as get_x;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_Constant/api_Constant.dart';
import '../controllers/auth_controller.dart';

/// Centralized thread-safe / future-safe manager for refreshing access tokens.
/// Guarantees that only ONE token refresh network call is in-flight at any time across the app.
class TokenRefreshManager {
  static final TokenRefreshManager _instance = TokenRefreshManager._internal();
  factory TokenRefreshManager() => _instance;
  TokenRefreshManager._internal();

  bool _isRefreshing = false;
  Future<String?>? _refreshFuture;

  /// Requests a token refresh. If a refresh is already in progress,
  /// awaits and returns the result of the ongoing refresh operation.
  Future<String?> refreshToken() async {
    if (_isRefreshing && _refreshFuture != null) {
      debugPrint(
        '⏳ [TokenRefreshManager] Refresh already in progress. Queuing request...',
      );
      return await _refreshFuture;
    }

    _isRefreshing = true;
    _refreshFuture = _executeRefresh();

    try {
      final newToken = await _refreshFuture;
      return newToken;
    } finally {
      _isRefreshing = false;
      _refreshFuture = null;
    }
  }

  Future<String?> _executeRefresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refreshToken');

      if (refreshToken == null || refreshToken.isEmpty) {
        debugPrint(
          '❌ [TokenRefreshManager] No refresh token available in SharedPreferences. Logging out.',
        );
        _performLogout();
        return null;
      }

      debugPrint(
        '⚠️ [TokenRefreshManager] Initiating token refresh via POST ${ApiConstants.refreshToken}...',
      );

      final client = http.Client();
      try {
        final response = await client.post(
          Uri.parse(ApiConstants.refreshToken),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh_token': refreshToken}),
        );

        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final data = jsonDecode(response.body);
          final newAccessToken =
              data['access_token']?.toString() ??
              data['token']?.toString() ??
              '';
          final newRefreshToken =
              data['refresh_token']?.toString() ?? refreshToken;

          if (newAccessToken.isNotEmpty) {
            final expiresIn = data['expires_in'] ?? '120';
            debugPrint(
              '🔑 ===================================================',
            );
            debugPrint('✅ [TokenRefreshManager] TOKEN REFRESH SUCCESSFUL!');
            debugPrint('🔑 New Access Token Expiry: ${expiresIn}s');
            debugPrint(
              '🔑 New Access Token: ${newAccessToken.substring(0, newAccessToken.length > 20 ? 20 : newAccessToken.length)}...',
            );
            debugPrint(
              '🔑 ===================================================',
            );

            // Save updated tokens locally
            await prefs.setString('token', newAccessToken);
            await prefs.setString('refreshToken', newRefreshToken);

            if (get_x.Get.isRegistered<AuthController>()) {
              final auth = get_x.Get.find<AuthController>();
              auth.token.value = newAccessToken;
              auth.refreshToken.value = newRefreshToken;
            }

            return newAccessToken;
          }
        }

        debugPrint(
          '❌ [TokenRefreshManager] Refresh failed with status ${response.statusCode}. Logging out...',
        );
        _performLogout();
        return null;
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('❌ [TokenRefreshManager] Exception during token refresh: $e');
      _performLogout();
      return null;
    }
  }

  void _performLogout() {
    if (get_x.Get.isRegistered<AuthController>()) {
      get_x.Get.find<AuthController>().logout();
    }
  }
}
