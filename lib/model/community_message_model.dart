import 'dart:convert';

class MessageReaction {
  final String emoji;
  final int count;
  final List<String> userIds;
  final bool isMyReaction;

  const MessageReaction({
    required this.emoji,
    required this.count,
    this.userIds = const [],
    this.isMyReaction = false,
  });

  factory MessageReaction.fromMap(
    Map<String, dynamic> map, {
    String currentUserId = '',
  }) {
    List<String> uIds = [];
    dynamic rawUsers = map['users'] ?? map['userIds'] ?? map['user_ids'];

    if (rawUsers is String && rawUsers.trim().startsWith('[')) {
      try {
        rawUsers = jsonDecode(rawUsers);
      } catch (_) {}
    }

    if (rawUsers is List) {
      uIds = rawUsers.map((e) => e.toString()).toList();
    }

    final emojiStr = (map['emoji'] ?? map['reaction'] ?? '').toString();
    final cnt = map['count'] != null
        ? (int.tryParse(map['count'].toString()) ?? uIds.length)
        : (uIds.isNotEmpty ? uIds.length : 1);
    final myReacted =
        map['isMyReaction'] == true ||
        (currentUserId.isNotEmpty && uIds.contains(currentUserId));

    return MessageReaction(
      emoji: emojiStr,
      count: cnt > 0 ? cnt : 1,
      userIds: uIds,
      isMyReaction: myReacted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'emoji': emoji,
      'count': count,
      'userIds': userIds,
      'isMyReaction': isMyReaction,
    };
  }

  MessageReaction copyWith({
    String? emoji,
    int? count,
    List<String>? userIds,
    bool? isMyReaction,
  }) {
    return MessageReaction(
      emoji: emoji ?? this.emoji,
      count: count ?? this.count,
      userIds: userIds ?? this.userIds,
      isMyReaction: isMyReaction ?? this.isMyReaction,
    );
  }
}

class CommunityMessageModel {
  final String id;
  final String communityId;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String messageType; // 'text', 'image', 'video', 'link'
  final String content;
  final DateTime createdAt;
  final List<MessageReaction> reactions;

  const CommunityMessageModel({
    required this.id,
    required this.communityId,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.messageType,
    required this.content,
    required this.createdAt,
    this.reactions = const [],
  });

  factory CommunityMessageModel.fromMap(
    Map<String, dynamic> map, {
    String currentUserId = '',
  }) {
    List<MessageReaction> parsedReactions = [];
    dynamic rawReactions = map['reactions'];

    if (rawReactions is String && rawReactions.trim().startsWith('[')) {
      try {
        rawReactions = jsonDecode(rawReactions);
      } catch (_) {}
    }

    if (rawReactions is List) {
      parsedReactions = rawReactions
          .whereType<Map>()
          .map(
            (e) => MessageReaction.fromMap(
              Map<String, dynamic>.from(e),
              currentUserId: currentUserId,
            ),
          )
          .toList();
    }

    return CommunityMessageModel(
      id: (map['id'] ?? map['_id'] ?? '').toString(),
      communityId: (map['community_id'] ?? map['communityId'] ?? '').toString(),
      senderId: (map['sender_id'] ?? map['senderId'] ?? '').toString(),
      senderName:
          (map['sender_name'] ??
                  map['senderName'] ??
                  map['sender_username'] ??
                  'User')
              .toString(),
      senderAvatar:
          (map['sender_avatar'] ??
                  map['senderAvatar'] ??
                  map['avatar_url'] ??
                  '')
              .toString(),
      messageType: (map['message_type'] ?? map['messageType'] ?? 'text')
          .toString(),
      content: (map['content'] ?? '').toString(),
      createdAt:
          DateTime.tryParse(
            (map['created_at'] ?? map['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      reactions: parsedReactions,
    );
  }

  CommunityMessageModel copyWith({List<MessageReaction>? reactions}) {
    return CommunityMessageModel(
      id: id,
      communityId: communityId,
      senderId: senderId,
      senderName: senderName,
      senderAvatar: senderAvatar,
      messageType: messageType,
      content: content,
      createdAt: createdAt,
      reactions: reactions ?? this.reactions,
    );
  }
}
