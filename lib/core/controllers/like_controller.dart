import 'dart:convert';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';
import 'auth_controller.dart';

class LikeController extends GetxController {
  // Map of videoId to like status
  final RxMap<String, bool> likedStatus = <String, bool>{}.obs;
  // Map of videoId to like count
  final RxMap<String, int> likeCounts = <String, int>{}.obs;
  // Map of videoId to comment count
  final RxMap<String, int> commentCounts = <String, int>{}.obs;

  bool isLiked(String videoId) => likedStatus[videoId] ?? false;
  int likeCount(String videoId, [int fallback = 0]) =>
      likeCounts[videoId] ?? fallback;
  int commentCount(String videoId, [int fallback = 0]) =>
      commentCounts[videoId] ?? fallback;

  void clearData() {
    likedStatus.clear();
    likeCounts.clear();
    commentCounts.clear();
  }

  void setInitialData(
    String videoId,
    bool isLiked,
    int count, [
    int cCount = 0,
  ]) {
    bool updated = false;
    if (!likedStatus.containsKey(videoId)) {
      likedStatus[videoId] = isLiked;
      updated = true;
    }
    if (!likeCounts.containsKey(videoId)) {
      likeCounts[videoId] = count;
      updated = true;
    }
    if (!commentCounts.containsKey(videoId)) {
      commentCounts[videoId] = cCount;
      updated = true;
    }
    if (updated) {
      likedStatus.refresh();
      likeCounts.refresh();
      commentCounts.refresh();
    }
  }

  void incrementComment(String videoId) {
    commentCounts[videoId] = (commentCounts[videoId] ?? 0) + 1;
    commentCounts.refresh();
  }

  void updateCommentCount(String videoId, int count) {
    commentCounts[videoId] = count;
    commentCounts.refresh();
  }

  Future<void> fetchLikeStatus(String videoId) async {
    if (videoId.isEmpty) return;
    try {
      final token = Get.find<AuthController>().token.value;
      if (token.isEmpty) return;
      final res = await http.get(
        Uri.parse(ApiConstants.likeStatus(videoId)),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        likedStatus[videoId] = data['liked'] == true;
        likedStatus.refresh();
      }
    } catch (_) {}
  }

  Future<void> fetchLikeCount(String videoId) async {
    if (videoId.isEmpty) return;
    try {
      final token = Get.find<AuthController>().token.value;
      if (token.isEmpty) return;
      final res = await http.get(
        Uri.parse(ApiConstants.likeCount(videoId)),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        likeCounts[videoId] = (data['like_count'] ?? 0) as int;
        likeCounts.refresh();
      }
    } catch (_) {}
  }

  Future<void> fetchCommentCount(String videoId) async {
    if (videoId.isEmpty) return;
    try {
      final token = Get.find<AuthController>().token.value;
      final res = await http.get(
        Uri.parse(ApiConstants.getComments(videoId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List raw = (data['comments'] as List?) ?? [];
        commentCounts[videoId] = raw.length;
        commentCounts.refresh();
      }
    } catch (_) {}
  }

  Future<void> toggleLike(String videoId) async {
    if (videoId.isEmpty) return;
    final currentlyLiked = isLiked(videoId);
    final currentCount = likeCount(videoId);

    // Optimistic UI update
    likedStatus[videoId] = !currentlyLiked;
    likeCounts[videoId] = currentlyLiked
        ? (currentCount - 1).clamp(0, 999999)
        : currentCount + 1;
    likedStatus.refresh();
    likeCounts.refresh();

    try {
      final token = Get.find<AuthController>().token.value;
      if (token.isEmpty) return;
      final res = await http.post(
        Uri.parse(ApiConstants.toggleLike(videoId)),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode != 200 && res.statusCode != 201) {
        // Revert on failure
        likedStatus[videoId] = currentlyLiked;
        likeCounts[videoId] = currentCount;
        likedStatus.refresh();
        likeCounts.refresh();
      }
    } catch (_) {
      // Revert on failure
      likedStatus[videoId] = currentlyLiked;
      likeCounts[videoId] = currentCount;
      likedStatus.refresh();
      likeCounts.refresh();
    }
  }
}
