import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' as get_x;
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_Constant/api_Constant.dart';
import '../controllers/auth_controller.dart';
import 'token_refresh_manager.dart';

/// Interceptor that handles automatic access token injection,
/// detection of 401 Unauthorized errors, auto refresh token calls,
/// transparent request retry, and force-logout on refresh failure.
class TokenInterceptor extends Interceptor {
  final Dio dio;

  TokenInterceptor(this.dio);

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final host = options.uri.host.toLowerCase();
    final isExternal = host.contains('amazonaws.com') ||
        host.contains('cloudfront.net') ||
        host.contains('google.com') ||
        host.contains('googleapis.com');

    if (!isExternal &&
        token != null &&
        token.isNotEmpty &&
        !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  Future<void> onResponse(
      Response response, ResponseInterceptorHandler handler) async {
    final statusCode = response.statusCode;
    final host = response.requestOptions.uri.host.toLowerCase();
    final isExternal = host.contains('amazonaws.com') ||
        host.contains('cloudfront.net') ||
        host.contains('google.com') ||
        host.contains('googleapis.com');
    final isAuthError = !isExternal && (statusCode == 401 || statusCode == 403);
    final isRefreshEndpoint =
        response.requestOptions.path.contains('/api/auth/refresh') ||
        response.requestOptions.path.contains('/api/auth/login');
    final isAlreadyRetried = response.requestOptions.extra['is_retry'] == true;

    if (isAuthError && !isRefreshEndpoint && !isAlreadyRetried) {
      final retriedResponse = await _handleTokenRefreshAndRetry(
        response.requestOptions,
        statusCode,
      );
      if (retriedResponse != null) {
        return handler.resolve(retriedResponse);
      }
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    final statusCode = err.response?.statusCode;
    final host = err.requestOptions.uri.host.toLowerCase();
    final isExternal = host.contains('amazonaws.com') ||
        host.contains('cloudfront.net') ||
        host.contains('google.com') ||
        host.contains('googleapis.com');
    final isAuthError = !isExternal && (statusCode == 401 || statusCode == 403);
    final isRefreshEndpoint =
        err.requestOptions.path.contains('/api/auth/refresh') ||
        err.requestOptions.path.contains('/api/auth/login');
    final isAlreadyRetried = err.requestOptions.extra['is_retry'] == true;

    if (isAuthError && !isRefreshEndpoint && !isAlreadyRetried) {
      final retriedResponse = await _handleTokenRefreshAndRetry(
        err.requestOptions,
        statusCode,
      );
      if (retriedResponse != null) {
        return handler.resolve(retriedResponse);
      }
    }

    handler.next(err);
  }

  Future<Response?> _handleTokenRefreshAndRetry(
      RequestOptions requestOptions, int? statusCode) async {
    if (requestOptions.extra['is_retry'] == true) {
      debugPrint('⚠️ [TokenInterceptor] Request already retried once (${requestOptions.path}). Skipping second refresh.');
      return null;
    }

    debugPrint('⚠️ [TokenInterceptor] $statusCode Auth error detected on ${requestOptions.path}. Delegating token refresh...');

    final newAccessToken = await TokenRefreshManager().refreshToken();
    if (newAccessToken != null && newAccessToken.isNotEmpty) {
      final opts = requestOptions;
      opts.extra['is_retry'] = true;
      opts.headers['Authorization'] = 'Bearer $newAccessToken';
      debugPrint('🔄 [TokenInterceptor] Retrying failed request (${opts.path}) with new access token...');
      try {
        final retriedResponse = await dio.fetch(opts);
        return retriedResponse;
      } catch (retryErr) {
        debugPrint('❌ [TokenInterceptor] Error retrying request: $retryErr');
        return null;
      }
    }
    return null;
  }

  void _performLogout() {
    if (get_x.Get.isRegistered<AuthController>()) {
      get_x.Get.find<AuthController>().logout();
    }
  }
}
