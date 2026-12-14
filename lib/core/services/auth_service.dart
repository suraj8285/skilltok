import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';

class AuthService {
  Map<String, String> get _jsonHeaders => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Map<String, String> _authHeaders(String token) => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };
  dynamic _safedecode(http.Response response) {
    final body = response.body.trim();
    debugPrint('🌐 [${response.statusCode}] ${response.request?.url}');
    debugPrint(
      '📦 Body preview: ${body.substring(0, body.length.clamp(0, 200))}',
    );

    if (!body.startsWith('{') && !body.startsWith('[')) {
      debugPrint('Non-JSON response — likely HTML error page');
      return null;
    }
    try {
      return jsonDecode(body);
    } catch (e) {
      debugPrint('jsonDecode failed: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>> signup({
    required String username,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.signup),
      headers: _jsonHeaders,
      body: jsonEncode({
        "username": username,
        "email": email,
        "password": password,
        "role": role,
      }),
    );
    final data = _safedecode(response);
    return {
      "statusCode": response.statusCode,
      "data": data ?? {"message": "Server error (${response.statusCode})"},
    };
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.login),
      headers: _jsonHeaders,
      body: jsonEncode({"email": email, "password": password}),
    );
    final data = _safedecode(response);
    return {
      "statusCode": response.statusCode,
      "data": data ?? {"message": "Server error (${response.statusCode})"},
    };
  }

  Future<Map<String, dynamic>> getMyProfile(String token) async {
    print("Token: $token");
    final response = await http.get(
      Uri.parse(ApiConstants.myProfile),
      headers: _authHeaders(token),
    );
    final data = _safedecode(response);

    // Token expired or invalid
    if (response.statusCode == 401 || response.statusCode == 403) {
      return {
        "success": false,
        "expired": true, // ← use this to redirect to login
        "data": {"message": "Session expired. Please login again."},
      };
    }

    return {
      "success": response.statusCode == 200 && data != null,
      "data": data ?? {"message": "Server error (${response.statusCode})"},
    };
  }

  Future<Map<String, dynamic>> getMyVideos(
    String token, {
    int page = 1,
    int limit = 100,
  }) async {
    final response = await http.get(
      Uri.parse('${ApiConstants.myvideos}?page=$page&limit=$limit'),
      headers: _authHeaders(token),
    );
    final data = _safedecode(response);

    if (response.statusCode == 401 || response.statusCode == 403) {
      return {
        "success": false,
        "expired": true,
        "data": {"message": "Session expired. Please login again."},
      };
    }

    return {
      "success": response.statusCode == 200 && data != null,
      "data": data ?? {"message": "Server error (${response.statusCode})"},
    };
  }

  Future<Map<String, dynamic>> getUserProfile(
    String userId,
    String token,
  ) async {
    final response = await http.get(
      Uri.parse(ApiConstants.userById(userId)),
      headers: token.isNotEmpty ? _authHeaders(token) : _jsonHeaders,
    );
    var data = _safedecode(response);

    if (response.statusCode != 200 || data == null) {
      final altResponse = await http.get(
        Uri.parse(ApiConstants.creatorProfile(userId)),
        headers: token.isNotEmpty ? _authHeaders(token) : _jsonHeaders,
      );
      data = _safedecode(altResponse);
    }

    return {
      "success": data != null,
      "data": data ?? {"message": "User profile not found"},
    };
  }

  Future<Map<String, dynamic>> getUserVideos(
    String userId,
    String token, {
    int page = 1,
    int limit = 100,
  }) async {
    final response = await http.get(
      Uri.parse(
        '${ApiConstants.creatorVideos(userId)}?page=$page&limit=$limit',
      ),
      headers: token.isNotEmpty ? _authHeaders(token) : _jsonHeaders,
    );
    var data = _safedecode(response);

    if (response.statusCode != 200 || data == null) {
      final altResponse = await http.get(
        Uri.parse(
          '${ApiConstants.baseUrl}/api/videos/user/$userId?page=$page&limit=$limit',
        ),
        headers: token.isNotEmpty ? _authHeaders(token) : _jsonHeaders,
      );
      data = _safedecode(altResponse);
    }

    return {
      "success": data != null,
      "data": data ?? {"message": "Server error"},
    };
  }
}
