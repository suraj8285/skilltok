class StoryModel {
  final int id;
  final String userId;
  final String username;
  final String? channelName;
  final String? avatarUrl;
  final String mediaUrl;
  final String mediaType; // 'video' or 'image'
  final DateTime createdAt;
  final DateTime expiresAt;
  final int viewCount;
  final bool isFollowing;

  StoryModel({
    required this.id,
    required this.userId,
    required this.username,
    this.channelName,
    this.avatarUrl,
    required this.mediaUrl,
    required this.mediaType,
    required this.createdAt,
    required this.expiresAt,
    required this.viewCount,
    this.isFollowing = false,
  });

  factory StoryModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value, {int defaultDays = 0}) {
      if (value == null) return DateTime.now().add(Duration(days: defaultDays));
      try {
        return DateTime.parse(value.toString());
      } catch (_) {
        return DateTime.now().add(Duration(days: defaultDays));
      }
    }

    return StoryModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(
                  json['id']?.toString() ?? json['_id']?.toString() ?? '0',
                ) ??
                0,
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      username: json['username']?.toString() ?? 'Unknown',
      channelName: (json['channel_name'] ?? json['channelName'])?.toString(),
      avatarUrl: (json['avatar_url'] ?? json['avatarUrl'])?.toString(),
      mediaUrl: (json['media_url'] ?? json['mediaUrl'] ?? '').toString(),
      mediaType: (json['media_type'] ?? json['mediaType'] ?? 'image')
          .toString(),
      createdAt: parseDate(json['created_at'] ?? json['createdAt']),
      expiresAt: parseDate(
        json['expires_at'] ?? json['expiresAt'],
        defaultDays: 1,
      ),
      viewCount: json['view_count'] is int
          ? json['view_count'] as int
          : int.tryParse(
                  (json['view_count'] ?? json['viewCount'] ?? '0').toString(),
                ) ??
                0,
      isFollowing:
          json['is_following'] == true ||
          json['isFollowing'] == true ||
          json['is_follower'] == true ||
          json['isFollower'] == true,
    );
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
    return '${(diff.inDays / 365).floor()}y ago';
  }
}

class UserStoryGroup {
  final String userId;
  final String displayName;
  final String? avatarUrl;
  final List<StoryModel> stories;

  UserStoryGroup({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.stories,
  });

  StoryModel get latest => stories.last;
  DateTime get latestCreatedAt => latest.createdAt;
}
