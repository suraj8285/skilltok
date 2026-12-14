import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/token_interceptor.dart';
import '../services/token_refresh_manager.dart';

/// Automatic cURL logger & auto-refresh interceptor for package:http calls
class LoggingHttpClient extends http.BaseClient {
  final http.Client _inner;

  LoggingHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final host = request.url.host.toLowerCase();
      final isExternal =
          host.contains('amazonaws.com') ||
          host.contains('cloudfront.net') ||
          host.contains('google.com') ||
          host.contains('googleapis.com');

      if (!isExternal &&
          token != null &&
          token.isNotEmpty &&
          !request.headers.containsKey('Authorization')) {
        request.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {}

    try {
      dynamic body;
      if (request is http.Request) {
        body = request.body;
      }

      CurlLogger.printHttpCurl(
        method: request.method,
        url: request.url,
        headers: request.headers,
        body: body,
      );
    } catch (_) {}

    try {
      final response = await _inner.send(request);

      final host = request.url.host.toLowerCase();
      final isExternal =
          host.contains('amazonaws.com') ||
          host.contains('cloudfront.net') ||
          host.contains('google.com') ||
          host.contains('googleapis.com');

      // Detect 401 Unauthorized / 403 Forbidden for backend http calls (ignore external S3/CDNs)
      final isAuthError =
          !isExternal &&
          (response.statusCode == 401 || response.statusCode == 403);
      final isRefreshEndpoint =
          request.url.path.contains('/api/auth/refresh') ||
          request.url.path.contains('/api/auth/login');

      if (isAuthError && !isRefreshEndpoint) {
        debugPrint(
          '⚠️ [LoggingHttpClient] ${response.statusCode} Auth error detected on ${request.url.path}. Delegating token refresh...',
        );
        final newAccessToken = await TokenRefreshManager().refreshToken();

        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          debugPrint(
            '🔄 [LoggingHttpClient] Retrying failed request (${request.url.path}) with new access token...',
          );
          final newRequest = _copyRequest(request, newAccessToken);
          return await _inner.send(newRequest);
        }
      }

      final responseBytes = await response.stream.toBytes();
      final responseString = utf8.decode(responseBytes, allowMalformed: true);

      CurlLogger.printHttpResponse(
        url: request.url,
        statusCode: response.statusCode,
        headers: response.headers,
        body: responseString,
      );

      return http.StreamedResponse(
        Stream.value(responseBytes),
        response.statusCode,
        contentLength: response.contentLength,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    } catch (e) {
      debugPrint('HTTP request error: $e');
      rethrow;
    }
  }

  http.BaseRequest _copyRequest(http.BaseRequest request, String newToken) {
    if (request is http.Request) {
      final req = http.Request(request.method, request.url);
      req.headers.addAll(request.headers);
      req.headers['Authorization'] = 'Bearer $newToken';
      req.encoding = request.encoding;
      if (request.bodyBytes.isNotEmpty) {
        req.bodyBytes = request.bodyBytes;
      }
      return req;
    } else if (request is http.MultipartRequest) {
      final req = http.MultipartRequest(request.method, request.url);
      req.headers.addAll(request.headers);
      req.headers['Authorization'] = 'Bearer $newToken';
      req.fields.addAll(request.fields);
      req.files.addAll(request.files);
      return req;
    } else {
      request.headers['Authorization'] = 'Bearer $newToken';
      return request;
    }
  }
}

/// Interceptor for Dio that prints full cURL request and full response data
class CurlInterceptor extends Interceptor {
  final bool printResponse;

  CurlInterceptor({this.printResponse = true});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      final curl = CurlLogger.generateCurl(
        method: options.method,
        url: options.uri,
        headers: options.headers.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        ),
        data: options.data,
      );
      print('\n==================== 🚀 cURL REQUEST 🚀 ====================');
      print(curl);
      print('===========================================================\n');
    } catch (e) {
      print('Failed to generate cURL: $e');
    }
    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (printResponse) {
      print('\n==================== ✅ API RESPONSE ✅ ====================');
      print('URL: ${response.requestOptions.uri}');
      print(
        'Status Code: ${response.statusCode} ${response.statusMessage ?? ''}',
      );
      print('Response Headers: ${response.headers.map}');
      print('Response Body:');
      CurlLogger.printPrettyJson(response.data);
      print('===========================================================\n');
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    print('\n==================== ❌ API ERROR ❌ ====================');
    print('URL: ${err.requestOptions.uri}');
    print('Status Code: ${err.response?.statusCode}');
    print('Error Type: ${err.type}');
    print('Error Message: ${err.message}');
    if (err.response?.data != null) {
      print('Error Response Body:');
      CurlLogger.printPrettyJson(err.response?.data);
    }
    print('=========================================================\n');
    super.onError(err, handler);
  }
}

/// Helper class to generate and print cURL commands and API responses
class CurlLogger {
  /// Create a configured Dio instance with SSL bypass & cURL logger interceptor
  static Dio createDio({
    BaseOptions? options,
    Duration connectTimeout = const Duration(seconds: 15),
    Duration receiveTimeout = const Duration(seconds: 15),
    Map<String, dynamic>? headers,
  }) {
    final dio = Dio(
      options ??
          BaseOptions(
            connectTimeout: connectTimeout,
            receiveTimeout: receiveTimeout,
            headers: headers ?? {'Content-Type': 'application/json'},
            validateStatus: (status) => status != null && status < 500,
          ),
    );

    attach(dio);
    return dio;
  }

  /// Attach cURL logger interceptor to an existing Dio instance
  static void attach(Dio dio) {
    // SSL Bypass
    try {
      final adapter = IOHttpClientAdapter();
      adapter.onHttpClientCreate = (HttpClient client) {
        client.badCertificateCallback = (cert, host, port) => true;
        return client;
      };
      dio.httpClientAdapter = adapter;
    } catch (_) {}

    // Avoid duplicate interceptors
    dio.interceptors.removeWhere((element) => element is TokenInterceptor);
    dio.interceptors.add(TokenInterceptor(dio));
    dio.interceptors.removeWhere((element) => element is CurlInterceptor);
    dio.interceptors.add(CurlInterceptor());
  }

  /// Generate cURL string from parameters
  static String generateCurl({
    required String method,
    required Uri url,
    Map<String, String>? headers,
    dynamic data,
  }) {
    final components = <String>['curl -i'];

    components.add('-X ${method.toUpperCase()}');

    if (headers != null) {
      headers.forEach((key, value) {
        if (key.toLowerCase() != 'content-length') {
          components.add('-H "$key: $value"');
        }
      });
    }

    if (data != null) {
      if (data is FormData) {
        for (var field in data.fields) {
          components.add('-F "${field.key}=${field.value}"');
        }
        for (var file in data.files) {
          components.add('-F "${file.key}=@${file.value.filename}"');
        }
      } else if (data is Map || data is List) {
        try {
          final jsonString = jsonEncode(data);
          final escapedJson = jsonString.replaceAll("'", r"'\''");
          components.add("-d '$escapedJson'");
        } catch (_) {
          components.add("-d '${data.toString()}'");
        }
      } else {
        final dataStr = data.toString().replaceAll("'", r"'\''");
        components.add("-d '$dataStr'");
      }
    }

    components.add('"$url"');
    return components.join(' \\\n  ');
  }

  /// Print cURL for non-Dio / manual HTTP calls
  static void printHttpCurl({
    required String method,
    required Uri url,
    Map<String, String>? headers,
    dynamic body,
  }) {
    final curl = generateCurl(
      method: method,
      url: url,
      headers: headers,
      data: body,
    );
    print('\n==================== 🚀 cURL REQUEST 🚀 ====================');
    print(curl);
    print('===========================================================\n');
  }

  /// Print Response for non-Dio / manual HTTP calls
  static void printHttpResponse({
    required Uri url,
    required int statusCode,
    Map<String, String>? headers,
    dynamic body,
  }) {
    print('\n==================== ✅ API RESPONSE ✅ ====================');
    print('URL: $url');
    print('Status Code: $statusCode');
    if (headers != null) print('Headers: $headers');
    print('Response Body:');
    printPrettyJson(body);
    print('===========================================================\n');
  }

  /// Helper to pretty print JSON or output string
  static void printPrettyJson(dynamic data) {
    if (data == null) {
      print('null');
      return;
    }
    try {
      if (data is Map || data is List) {
        const encoder = JsonEncoder.withIndent('  ');
        print(encoder.convert(data));
      } else if (data is String) {
        try {
          final decoded = jsonDecode(data);
          const encoder = JsonEncoder.withIndent('  ');
          print(encoder.convert(decoded));
        } catch (_) {
          print(data);
        }
      } else {
        print(data.toString());
      }
    } catch (_) {
      print(data.toString());
    }
  }
}
