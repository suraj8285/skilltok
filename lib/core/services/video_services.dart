import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';

class VideoService {
  bool _isItemActive(dynamic item) {
    if (item is Map) {
      final user =
          item['user'] ?? item['creator'] ?? item['author'] ?? item['userId'];
      if (user is Map) {
        final bool isDeactivated =
            user['is_deactivated'] == true ||
            user['isDeactivated'] == true ||
            user['deactivated'] == true ||
            user['is_active'] == false ||
            user['isActive'] == false ||
            user['status'] == 'deactivated' ||
            user['status'] == 'inactive';
        if (isDeactivated) return false;
      }
      final bool isDeactivated =
          item['is_deactivated'] == true ||
          item['isDeactivated'] == true ||
          item['is_active'] == false ||
          item['status'] == 'deactivated';
      if (isDeactivated) return false;
    }
    return true;
  }

  Future<List<dynamic>> getFeed(String token) async {
    final response = await http.get(
      Uri.parse(ApiConstants.videoFeed),
      headers: {"Authorization": "Bearer $token"},
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      List rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data["videos"] != null && data["videos"] is List) {
        rawList = data["videos"] as List;
      }
      return rawList.where(_isItemActive).toList();
    }

    throw Exception("Feed load failed");
  }

  Future<List<dynamic>> getMyLikes(String token) async {
    final response = await http.get(
      Uri.parse(ApiConstants.myLikes()),
      headers: {"Authorization": "Bearer $token", "Accept": "application/json"},
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      List rawList = [];
      if (data is List) {
        rawList = data;
      } else if (data is Map) {
        if (data["videos"] is List) {
          rawList = data["videos"] as List;
        } else if (data["data"] is List) {
          rawList = data["data"] as List;
        } else if (data["likes"] is List) {
          rawList = data["likes"] as List;
        } else if (data["results"] is List) {
          rawList = data["results"] as List;
        }
      }
      return rawList.where(_isItemActive).toList();
    }

    throw Exception("My Likes load failed");
  }

  Future<Map<String, dynamic>> getFollowingFeed(
    String token, {
    int page = 1,
    int limit = 12,
  }) async {
    final response = await http.get(
      Uri.parse("${ApiConstants.followingFeed}?page=$page&limit=$limit"),
      headers: {"Authorization": "Bearer $token", "Accept": "application/json"},
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) {
        if (data['videos'] is List) {
          data['videos'] = (data['videos'] as List)
              .where(_isItemActive)
              .toList();
        } else if (data['data'] is List) {
          data['data'] = (data['data'] as List).where(_isItemActive).toList();
        }
        return data;
      }
      throw Exception("Invalid response structure");
    }

    throw Exception("Following feed load failed");
  }
}
