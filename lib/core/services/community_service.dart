import 'dart:io';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../../api_Constant/api_Constant.dart';
import '../../model/community_model.dart';
import '../../model/community_message_model.dart';
import '../utils/curl_logger.dart';

class CommunityService {
  late final Dio _dio;

  CommunityService() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    // Same SSL-bypass pattern as AuthController
    final adapter = IOHttpClientAdapter();
    adapter.onHttpClientCreate = (HttpClient client) {
      client.badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
      return client;
    };
    _dio.httpClientAdapter = adapter;

    CurlLogger.attach(_dio);

    _dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        requestHeader: false,
        responseHeader: false,
        error: true,
        logPrint: (o) => print('COMMUNITY: $o'),
      ),
    );
  }

  Options _authOpts(String token) =>
      Options(headers: {'Authorization': 'Bearer $token'});

  // List all communities
  Future<List<CommunityModel>> listCommunities(String token) async {
    final res = await _dio.get(
      ApiConstants.listCommunities,
      options: _authOpts(token),
    );
    print('listCommunities status: ${res.statusCode}');
    print('listCommunities data: ${res.data}');

    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map && data['communities'] is List) {
        raw = data['communities'] as List;
      } else if (data is Map && data['data'] is List) {
        raw = data['data'] as List;
      } else if (data is Map && data['results'] is List) {
        raw = data['results'] as List;
      } else {
        raw = [];
      }
      return raw
          .whereType<Map>()
          .map((e) => CommunityModel.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  // Create community
  Future<CommunityModel?> createCommunity(
    String token, {
    required String name,
    required String description,
    required String category,
    String? avatar,
  }) async {
    final res = await _dio.post(
      ApiConstants.createCommunity,
      data: {
        'name': name,
        'description': description,
        'category': category,
        'avatar': avatar,
        'avatarUrl': avatar,
        'avatar_url': avatar,
        'only_admins_can_message': true,
      },
      options: _authOpts(token),
    );
    print('createCommunity status: ${res.statusCode}');
    print('createCommunity data: ${res.data}');

    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      Map<String, dynamic> map;
      if (data is Map && data['community'] is Map) {
        map = Map<String, dynamic>.from(data['community'] as Map);
      } else if (data is Map && data['data'] is Map) {
        map = Map<String, dynamic>.from(data['data'] as Map);
      } else if (data is Map) {
        map = Map<String, dynamic>.from(data);
      } else {
        return null;
      }
      return CommunityModel.fromMap(map);
    }
    return null;
  }

  // Get community by ID
  Future<CommunityModel?> getCommunityById(String token, String id) async {
    final res = await _dio.get(
      ApiConstants.communityById(id),
      options: _authOpts(token),
    );
    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      Map<String, dynamic> map;
      if (data is Map && data['community'] is Map) {
        map = Map<String, dynamic>.from(data['community'] as Map);
      } else if (data is Map && data['data'] is Map) {
        map = Map<String, dynamic>.from(data['data'] as Map);
      } else if (data is Map) {
        map = Map<String, dynamic>.from(data);
      } else {
        return null;
      }
      return CommunityModel.fromMap(map);
    }
    return null;
  }

  // Join community
  Future<bool> joinCommunity(String token, String id) async {
    final res = await _dio.post(
      ApiConstants.joinCommunity(id),
      options: _authOpts(token),
    );
    print('joinCommunity status: ${res.statusCode}');
    return res.statusCode == 200 || res.statusCode == 201;
  }

  // Leave community
  Future<bool> leaveCommunity(String token, String id) async {
    final res = await _dio.post(
      ApiConstants.leaveCommunity(id),
      options: _authOpts(token),
    );
    print('leaveCommunity status: ${res.statusCode}');
    return res.statusCode == 200 || res.statusCode == 201;
  }

  // Get members
  Future<List<Map<String, dynamic>>> getCommunityMembers(
    String token,
    String id,
  ) async {
    final res = await _dio.get(
      ApiConstants.getCommunityMembers(id),
      options: _authOpts(token),
    );
    print('getCommunityMembers status: ${res.statusCode}');
    print('getCommunityMembers data: ${res.data}');
    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map && data['members'] is List) {
        raw = data['members'] as List;
      } else if (data is Map && data['data'] is List) {
        raw = data['data'] as List;
      } else {
        raw = [];
      }
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  // Update community
  Future<bool> updateCommunity(
    String token,
    String id,
    Map<String, dynamic> data,
  ) async {
    final res = await _dio.patch(
      ApiConstants.updateCommunity(id),
      data: data,
      options: _authOpts(token),
    );
    print('updateCommunity status: ${res.statusCode}');
    return res.statusCode == 200 || res.statusCode == 201;
  }

  // Delete community
  Future<bool> deleteCommunity(String token, String id) async {
    final res = await _dio.delete(
      ApiConstants.deleteCommunity(id),
      options: _authOpts(token),
    );
    print('deleteCommunity status: ${res.statusCode}');
    return res.statusCode != null &&
        res.statusCode! >= 200 &&
        res.statusCode! < 300;
  }

  // Get community messages
  Future<List<CommunityMessageModel>> getCommunityMessages(
    String token,
    String communityId, {
    String currentUserId = '',
  }) async {
    final res = await _dio.get(
      ApiConstants.communityMessages(communityId),
      options: _authOpts(token),
    );
    print('getCommunityMessages status: ${res.statusCode}');
    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map && data['messages'] is List) {
        raw = data['messages'] as List;
      } else if (data is Map && data['data'] is List) {
        raw = data['data'] as List;
      } else {
        raw = [];
      }
      return raw
          .whereType<Map>()
          .map(
            (e) => CommunityMessageModel.fromMap(
              Map<String, dynamic>.from(e),
              currentUserId: currentUserId,
            ),
          )
          .toList();
    }
    return [];
  }

  // Send community message
  Future<CommunityMessageModel?> sendCommunityMessage(
    String token,
    String communityId,
    String content,
    String messageType, {
    String currentUserId = '',
  }) async {
    final res = await _dio.post(
      ApiConstants.communityMessages(communityId),
      data: {'message_type': messageType, 'content': content},
      options: _authOpts(token),
    );
    print('sendCommunityMessage status: ${res.statusCode}');
    if (res.statusCode == 200 || res.statusCode == 201) {
      final data = res.data;
      Map<String, dynamic> map;
      if (data is Map && data['message'] is Map) {
        map = Map<String, dynamic>.from(data['message'] as Map);
      } else if (data is Map && data['data'] is Map) {
        map = Map<String, dynamic>.from(data['data'] as Map);
      } else if (data is Map) {
        map = Map<String, dynamic>.from(data);
      } else {
        return null;
      }
      return CommunityMessageModel.fromMap(map, currentUserId: currentUserId);
    }
    return null;
  }

  // React to community message
  Future<bool> reactToMessage(
    String token,
    String communityId,
    String messageId,
    String emoji,
  ) async {
    try {
      final res = await _dio.post(
        ApiConstants.reactToMessage(communityId, messageId),
        data: {'emoji': emoji},
        options: _authOpts(token),
      );
      print('reactToMessage status: ${res.statusCode}');
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (e) {
      print('reactToMessage error: $e');
      return false;
    }
  }

  // Update community settings
  Future<bool> updateCommunitySettings(
    String token,
    String communityId, {
    required bool onlyAdminsCanMessage,
  }) async {
    final res = await _dio.put(
      ApiConstants.communitySettings(communityId),
      data: {'only_admins_can_message': onlyAdminsCanMessage},
      options: _authOpts(token),
    );
    print('updateCommunitySettings status: ${res.statusCode}');
    return res.statusCode == 200 || res.statusCode == 201;
  }

  // Update member role
  Future<bool> updateMemberRole(
    String token,
    String communityId,
    String userId,
    String role,
  ) async {
    final res = await _dio.put(
      ApiConstants.updateMemberRole(communityId, userId),
      data: {'role': role},
      options: _authOpts(token),
    );
    print('updateMemberRole status: ${res.statusCode}');
    print('updateMemberRole data: ${res.data}');
    return res.statusCode == 200 || res.statusCode == 201;
  }

  // Upload chat media file
  Future<String?> uploadMediaFile(String token, File file) async {
    try {
      final fileName = file.path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
      });

      final res = await _dio.post(
        ApiConstants.uploadMedia,
        data: formData,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'multipart/form-data',
          },
        ),
      );
      print('uploadMediaFile status: ${res.statusCode}');
      if (res.statusCode == 200 || res.statusCode == 201) {
        if (res.data is Map && res.data['url'] != null) {
          return res.data['url'].toString();
        }
      }
    } catch (e) {
      print('upload Media File error: $e');
    }
    return null;
  }
}
