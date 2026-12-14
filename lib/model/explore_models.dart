class ExploreVideo {
  final String id;
  final String title;
  final String? description;
  final String thumbnailUrl;
  final String videoUrl;
  final int viewCount;
  final int likeCount;
  final int commentCount;
  final String? userId;
  final String? channelName;
  final String? username;
  final String? avatarUrl;
  final bool? isLiked;
  final String? location;
  final String? taggedUsers;

  ExploreVideo({
    required this.id,
    required this.title,
    this.description,
    required this.thumbnailUrl,
    required this.videoUrl,
    required this.viewCount,
    required this.likeCount,
    this.commentCount = 0,
    this.userId,
    this.channelName,
    this.username,
    this.avatarUrl,
    this.isLiked,
    this.location,
    this.taggedUsers,
  });

  factory ExploreVideo.fromJson(Map<String, dynamic> json) {
    return ExploreVideo(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      thumbnailUrl:
          (json['thumbnail_url'] ??
                  json['thumbnailUrl'] ??
                  json['thumbnail'] ??
                  '')
              .toString(),
      videoUrl: (json['video_url'] ?? json['videoUrl'] ?? '').toString(),
      viewCount: (json['view_count'] ?? json['views'] ?? 0) as int,
      likeCount:
          (json['like_count'] ??
                  json['likes_count'] ??
                  json['likesCount'] ??
                  json['likes'] ??
                  0) as int,
      commentCount: (json['comment_count'] ?? json['comments'] ?? 0) as int,
      userId:
          (json['user_id'] ??
                  json['userId'] ??
                  json['creator_id'] ??
                  json['creatorId'] ??
                  '')
              .toString(),
      channelName: json['channel_name']?.toString(),
      username: json['username']?.toString(),
      avatarUrl: (json['avatar_url'] ?? json['avatarUrl'] ?? '').toString(),
      isLiked: (json['is_liked'] ?? json['_isLiked']) as bool?,
      location: json['location']?.toString(),
      taggedUsers: (json['tagged_users'] ?? json['taggedUsers'])?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'thumbnail_url': thumbnailUrl,
      'video_url': videoUrl,
      'view_count': viewCount,
      'like_count': likeCount,
      'comment_count': commentCount,
      'user_id': userId,
      'channel_name': channelName,
      'username': username,
      'avatar_url': avatarUrl,
      'is_liked': isLiked,
      'location': location,
      'tagged_users': taggedUsers,
    };
  }
}

class ExploreCreator {
  final String id;
  final String username;
  final String avatarUrl;
  final String channelName;
  final String fullName;
  final int followerCount;

  ExploreCreator({
    required this.id,
    required this.username,
    required this.avatarUrl,
    required this.channelName,
    this.fullName = '',
    required this.followerCount,
  });

  factory ExploreCreator.fromJson(Map<String, dynamic> json) {
    final rawFollowers = json['follower_count'];
    int parsedFollowers = 0;
    if (rawFollowers is num) {
      parsedFollowers = rawFollowers.toInt();
    } else if (rawFollowers is String) {
      parsedFollowers = int.tryParse(rawFollowers) ?? 0;
    }
    return ExploreCreator(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      avatarUrl: (json['avatar_url'] ?? json['avatar'] ?? '').toString(),
      channelName: (json['channel_name'] ?? '').toString(),
      fullName: (json['full_name'] ?? json['fullName'] ?? '').toString(),
      followerCount: parsedFollowers,
    );
  }
}

class ExploreResponse {
  final bool success;
  final List<ExploreVideo> videos;
  final Pagination? pagination;

  ExploreResponse({
    required this.success,
    required this.videos,
    this.pagination,
  });

  factory ExploreResponse.fromJson(Map<String, dynamic> json) {
    final rawVideos = (json['videos'] as List?) ?? [];
    final activeVideos = rawVideos
        .whereType<Map<String, dynamic>>()
        .where((v) {
          final user = v['user'] ?? v['creator'] ?? v['author'];
          if (user is Map) {
            final isDeactivated =
                user['is_deactivated'] == true ||
                user['isDeactivated'] == true ||
                user['is_active'] == false ||
                user['isActive'] == false ||
                user['status'] == 'deactivated';
            if (isDeactivated) return false;
          }
          final isDeactivated =
              v['is_deactivated'] == true ||
              v['isDeactivated'] == true ||
              v['is_active'] == false ||
              v['status'] == 'deactivated';
          return !isDeactivated;
        })
        .map((v) => ExploreVideo.fromJson(v))
        .toList();

    return ExploreResponse(
      success: (json['success'] ?? false) as bool,
      videos: activeVideos,
      pagination: json['pagination'] != null
          ? Pagination.fromJson(json['pagination'] as Map<String, dynamic>)
          : null,
    );
  }
}

class SearchResponse {
  final bool success;
  final List<ExploreCreator> creators;
  final List<ExploreVideo> videos;
  final Pagination? pagination;

  SearchResponse({
    required this.success,
    required this.creators,
    required this.videos,
    this.pagination,
  });

  factory SearchResponse.fromJson(Map<String, dynamic> json) {
    final searchResults = json['search_results'] as Map<String, dynamic>?;
    final rawCreators = (searchResults?['creators'] as List?) ?? [];
    final rawVideos = (searchResults?['videos'] as List?) ?? [];

    final activeCreators = rawCreators
        .whereType<Map<String, dynamic>>()
        .where((c) {
          final isDeactivated =
              c['is_deactivated'] == true ||
              c['isDeactivated'] == true ||
              c['is_active'] == false ||
              c['isActive'] == false ||
              c['status'] == 'deactivated';
          return !isDeactivated;
        })
        .map((c) => ExploreCreator.fromJson(c))
        .toList();

    final activeVideos = rawVideos
        .whereType<Map<String, dynamic>>()
        .where((v) {
          final user = v['user'] ?? v['creator'] ?? v['author'];
          if (user is Map) {
            final isDeactivated =
                user['is_deactivated'] == true ||
                user['isDeactivated'] == true ||
                user['is_active'] == false ||
                user['isActive'] == false ||
                user['status'] == 'deactivated';
            if (isDeactivated) return false;
          }
          final isDeactivated =
              v['is_deactivated'] == true ||
              v['isDeactivated'] == true ||
              v['is_active'] == false ||
              v['status'] == 'deactivated';
          return !isDeactivated;
        })
        .map((v) => ExploreVideo.fromJson(v))
        .toList();

    return SearchResponse(
      success: (json['success'] ?? false) as bool,
      creators: activeCreators,
      videos: activeVideos,
      pagination: json['pagination'] != null
          ? Pagination.fromJson(json['pagination'] as Map<String, dynamic>)
          : null,
    );
  }
}

class Pagination {
  final int page;
  final int limit;
  final int? total;
  final int? totalPages;

  Pagination({
    required this.page,
    required this.limit,
    this.total,
    this.totalPages,
  });

  factory Pagination.fromJson(Map<String, dynamic> json) {
    return Pagination(
      page: (json['page'] ?? 1) as int,
      limit: (json['limit'] ?? 20) as int,
      total: json['total'] as int?,
      totalPages: json['totalPages'] as int?,
    );
  }
}
