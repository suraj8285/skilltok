import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/like_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../mainapp/profile_screen.dart';

class CommentsSheet extends StatefulWidget {
  final String videoId;
  const CommentsSheet({super.key, required this.videoId});

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _commentCtrl = TextEditingController();
  final FocusNode _commentFocus = FocusNode();
  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  bool _posting = false;

  String? _replyToCommentId;
  String? _replyToUsername;

  static const _accent = Color(0xff00E5A0);

  @override
  void initState() {
    super.initState();
    _fetchComments();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  String _getCommentId(Map<String, dynamic> c) {
    return (c['id'] ?? c['_id'] ?? c['comment_id'] ?? c['commentId'] ?? '')
        .toString();
  }

  String? _getCommentParentId(Map<String, dynamic> c) {
    final val =
        c['parent_id'] ??
        c['parentId'] ??
        c['parent_comment_id'] ??
        c['parentCommentId'];
    if (val == null || val.toString().isEmpty || val.toString() == 'null')
      return null;
    return val.toString();
  }

  bool _isCommentLiked(Map<String, dynamic> c) {
    final val = c['is_liked'] ?? c['isLiked'] ?? c['liked'] ?? c['is_favorite'];
    return val == true || val == 1 || val == 'true' || val == '1';
  }

  int _getCommentLikesCount(Map<String, dynamic> c) {
    final val = c['likes_count'] ?? c['likesCount'] ?? c['likes'];
    return int.tryParse(val?.toString() ?? '0') ?? 0;
  }

  List<Map<String, dynamic>> _organizeComments(List<Map<String, dynamic>> raw) {
    final List<Map<String, dynamic>> topLevel = [];
    final Map<String, List<Map<String, dynamic>>> repliesMap = {};

    for (var c in raw) {
      final pId = _getCommentParentId(c);
      if (pId == null) {
        topLevel.add(c);
      } else {
        repliesMap.putIfAbsent(pId, () => []).add(c);
      }
    }

    final List<Map<String, dynamic>> result = [];
    for (var parent in topLevel) {
      result.add(parent);
      final pId = _getCommentId(parent);
      if (repliesMap.containsKey(pId)) {
        result.addAll(repliesMap[pId]!);
      }
    }

    // Include any replies whose parent might not be in topLevel
    repliesMap.forEach((pId, replies) {
      if (!topLevel.any((p) => _getCommentId(p) == pId)) {
        result.addAll(replies);
      }
    });

    return result;
  }

  Future<void> _fetchComments() async {
    try {
      final token = Get.find<AuthController>().token.value;
      final res = await http.get(
        Uri.parse(ApiConstants.getComments(widget.videoId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        final List raw =
            (data['comments'] ?? data['data'] ?? (data is List ? data : []))
                as List;
        if (!mounted) return;
        final mapped = raw
            .map((c) => Map<String, dynamic>.from(c as Map))
            .toList();
        setState(() {
          _comments = _organizeComments(mapped);
          _loading = false;
        });
        Get.find<LikeController>().updateCommentCount(
          widget.videoId,
          _comments.length,
        );
      } else if (mounted) {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _postComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _posting) return;
    setState(() => _posting = true);
    try {
      final token = Get.find<AuthController>().token.value;
      final replyId = _replyToCommentId;
      final body = {
        'content': text,
        if (replyId != null) 'parent_id': replyId,
        if (replyId != null) 'parentId': replyId,
        if (replyId != null) 'parent_comment_id': replyId,
      };

      final res = await http.post(
        Uri.parse(ApiConstants.addComment(widget.videoId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        Map<String, dynamic> newComment = {};
        if (data is Map) {
          if (data['comment'] is Map) {
            newComment = Map<String, dynamic>.from(data['comment'] as Map);
          } else {
            newComment = Map<String, dynamic>.from(data);
          }
        }

        final authCtrl = Get.find<AuthController>();
        newComment['user_id'] =
            newComment['user_id'] ??
            newComment['userId'] ??
            authCtrl.userId.value;
        newComment['username'] = newComment['username'] ?? 'You';
        if (replyId != null) {
          newComment['parent_id'] = newComment['parent_id'] ?? replyId;
          newComment['parentId'] = newComment['parentId'] ?? replyId;
        }

        if (!mounted) return;
        setState(() {
          if (replyId != null) {
            // Find parent and insert reply directly underneath parent and existing replies
            int parentIdx = _comments.indexWhere(
              (c) => _getCommentId(c) == replyId,
            );
            if (parentIdx != -1) {
              int insertIdx = parentIdx + 1;
              while (insertIdx < _comments.length) {
                final pId = _getCommentParentId(_comments[insertIdx]);
                if (pId != null && pId == replyId) {
                  insertIdx++;
                } else {
                  break;
                }
              }
              _comments.insert(insertIdx, newComment);
            } else {
              _comments.insert(0, newComment);
            }
          } else {
            _comments.insert(0, newComment);
          }
          _posting = false;
          _replyToCommentId = null;
          _replyToUsername = null;
        });

        Get.find<LikeController>().incrementComment(widget.videoId);
        _commentCtrl.clear();
        FocusScope.of(context).unfocus();
      } else if (mounted) {
        setState(() => _posting = false);
      }
    } catch (_) {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _toggleLikeComment(String commentId, int index) async {
    if (!Get.find<AuthController>().isLoggedIn) return;
    if (index < 0 || index >= _comments.length) return;

    final comment = _comments[index];
    final bool currentlyLiked = _isCommentLiked(comment);
    final int currentCount = _getCommentLikesCount(comment);

    final bool newLikedState = !currentlyLiked;
    final int newCount = currentlyLiked
        ? (currentCount > 0 ? currentCount - 1 : 0)
        : currentCount + 1;

    setState(() {
      _comments[index]['is_liked'] = newLikedState;
      _comments[index]['isLiked'] = newLikedState;
      _comments[index]['likes_count'] = newCount;
      _comments[index]['likesCount'] = newCount;
    });

    try {
      final token = Get.find<AuthController>().token.value;
      final res = await http.post(
        Uri.parse(ApiConstants.toggleCommentLike(commentId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        if (data is Map && mounted) {
          setState(() {
            final serverLiked =
                data['is_liked'] ?? data['isLiked'] ?? data['liked'];
            if (serverLiked != null) {
              final bool isL =
                  serverLiked == true ||
                  serverLiked == 1 ||
                  serverLiked == 'true' ||
                  serverLiked == '1';
              _comments[index]['is_liked'] = isL;
              _comments[index]['isLiked'] = isL;
            }
            final serverCount =
                data['likes_count'] ?? data['likesCount'] ?? data['likes'];
            if (serverCount != null) {
              final int cnt = int.tryParse(serverCount.toString()) ?? newCount;
              _comments[index]['likes_count'] = cnt;
              _comments[index]['likesCount'] = cnt;
            }
          });
        }
      } else if (mounted) {
        // Revert on server error
        setState(() {
          _comments[index]['is_liked'] = currentlyLiked;
          _comments[index]['isLiked'] = currentlyLiked;
          _comments[index]['likes_count'] = currentCount;
          _comments[index]['likesCount'] = currentCount;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _comments[index]['is_liked'] = currentlyLiked;
          _comments[index]['isLiked'] = currentlyLiked;
          _comments[index]['likes_count'] = currentCount;
          _comments[index]['likesCount'] = currentCount;
        });
      }
    }
  }

  void _startReply(String commentId, String username) {
    if (!Get.find<AuthController>().isLoggedIn) return;
    setState(() {
      _replyToCommentId = commentId;
      _replyToUsername = username;
    });
    _commentFocus.requestFocus();
  }

  Future<void> _deleteComment(String commentId, int index) async {
    try {
      final token = Get.find<AuthController>().token.value;
      final res = await http.delete(
        Uri.parse(ApiConstants.deleteComment(commentId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
      if ((res.statusCode == 200 || res.statusCode == 204) && mounted) {
        setState(() {
          _comments.removeAt(index);
        });
        final likeCtrl = Get.find<LikeController>();
        likeCtrl.updateCommentCount(widget.videoId, _comments.length);
      }
    } catch (_) {}
  }

  String _timeAgo(String timestamp) {
    try {
      final date = DateTime.parse(timestamp);
      final diff = DateTime.now().difference(date);
      if (diff.inDays > 365) return '${(diff.inDays / 365).floor()}y';
      if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}mo';
      if (diff.inDays > 0) return '${diff.inDays}d';
      if (diff.inHours > 0) return '${diff.inHours}h';
      if (diff.inMinutes > 0) return '${diff.inMinutes}m';
      return 'just now';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xff141418) : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${_comments.length} Comments',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Divider(
                  color: isDark ? Colors.white10 : Colors.grey.shade300,
                  height: 1,
                ),
                Expanded(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(color: _accent),
                        )
                      : _comments.isEmpty
                      ? Center(
                          child: Text(
                            'Be the first to comment',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white54
                                  : Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          itemCount: _comments.length,
                          itemBuilder: (_, i) => _buildCommentTile(i, isDark),
                        ),
                ),
                Divider(
                  color: isDark ? Colors.white10 : Colors.grey.shade300,
                  height: 1,
                ),
                if (_replyToUsername != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: isDark
                        ? Colors.white.withAlpha(13)
                        : Colors.grey.shade100,
                    child: Row(
                      children: [
                        const Icon(Icons.reply, color: _accent, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Replying to @$_replyToUsername',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black87,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => setState(() {
                            _replyToCommentId = null;
                            _replyToUsername = null;
                          }),
                          child: Icon(
                            Icons.close,
                            color: isDark
                                ? Colors.white54
                                : Colors.grey.shade600,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 12,
                    top: 10,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentCtrl,
                          focusNode: _commentFocus,
                          enabled: Get.find<AuthController>().isLoggedIn,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 14,
                          ),
                          maxLines: null,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: Get.find<AuthController>().isLoggedIn
                                ? (_replyToUsername != null
                                      ? 'Reply to @$_replyToUsername...'
                                      : 'Add a comment...')
                                : 'Login to comment...',
                            hintStyle: TextStyle(
                              color: isDark
                                  ? Colors.white38
                                  : Colors.grey.shade500,
                            ),
                            filled: true,
                            fillColor: isDark
                                ? Colors.white.withAlpha(15)
                                : Colors.grey.shade100,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Colors.transparent
                                    : Colors.grey.shade300,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Colors.transparent
                                    : Colors.grey.shade300,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (Get.find<AuthController>().isLoggedIn) ...[
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _postComment,
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: const BoxDecoration(
                              color: _accent,
                              shape: BoxShape.circle,
                            ),
                            child: _posting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.black,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.arrow_upward_rounded,
                                    color: Colors.black,
                                    size: 20,
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    });
  }

  void _openAuthorProfile(String authorId) {
    if (authorId.isEmpty) return;
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: authorId)),
    );
  }

  Widget _buildCommentTile(int index, bool isDark) {
    final comment = _comments[index];
    final username = (comment['username'] ?? comment['user_name'] ?? 'User')
        .toString();
    final avatar =
        (comment['avatar_url'] ??
                comment['avatarUrl'] ??
                comment['avatar'] ??
                '')
            .toString();
    final content = (comment['content'] ?? '').toString();
    final commentId = _getCommentId(comment);
    final isLiked = _isCommentLiked(comment);
    final likesCount = _getCommentLikesCount(comment);
    final parentId = _getCommentParentId(comment);

    final currentUserId = Get.find<AuthController>().userId.value;
    final commentUserId =
        (comment['user_id'] ??
                comment['userId'] ??
                comment['author_id'] ??
                comment['authorId'] ??
                '')
            .toString();
    final isMyComment =
        currentUserId.isNotEmpty &&
        commentUserId.isNotEmpty &&
        currentUserId == commentUserId;

    final createdAt =
        comment['created_at'] != null || comment['createdAt'] != null
        ? _timeAgo((comment['created_at'] ?? comment['createdAt']).toString())
        : '';

    return Padding(
      padding: EdgeInsets.only(
        top: 8,
        bottom: 8,
        left: parentId != null ? 36 : 0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _openAuthorProfile(commentUserId),
            child: CircleAvatar(
              radius: parentId != null ? 13 : 16,
              backgroundColor: isDark
                  ? Colors.grey[800]!
                  : Colors.grey.shade300,
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty
                  ? Icon(
                      Icons.person,
                      color: isDark ? Colors.white : Colors.grey.shade700,
                      size: parentId != null ? 15 : 18,
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _openAuthorProfile(commentUserId),
                      child: Text(
                        username,
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black87,
                          fontSize: parentId != null ? 12 : 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (createdAt.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        createdAt,
                        style: TextStyle(
                          color: isDark ? Colors.white38 : Colors.grey.shade500,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  content,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: parentId != null ? 13 : 14,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _startReply(commentId, username),
                      child: Text(
                        'Reply',
                        style: TextStyle(
                          color: isDark ? Colors.white54 : Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isMyComment) ...[
                      const SizedBox(width: 16),
                      GestureDetector(
                        onTap: () => _deleteComment(commentId, index),
                        child: Icon(
                          Icons.delete_outline,
                          color: isDark ? Colors.white38 : Colors.grey.shade500,
                          size: 16,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _toggleLikeComment(commentId, index),
            child: Column(
              children: [
                Icon(
                  isLiked ? Icons.favorite : Icons.favorite_border,
                  color: isLiked
                      ? Colors.red
                      : (isDark ? Colors.white38 : Colors.grey.shade500),
                  size: 18,
                ),
                if (likesCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      likesCount.toString(),
                      style: TextStyle(
                        color: isDark ? Colors.white38 : Colors.grey.shade500,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
