class CommunityModel {
  final String id;
  final String name;
  final String description;
  final String category;
  final String avatar;
  final int memberCount;
  final bool isJoined;
  final String ownerId;
  final String createdAt;
  final bool onlyAdminsCanMessage;
  final String userRole;

  const CommunityModel({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.avatar,
    required this.memberCount,
    required this.isJoined,
    required this.ownerId,
    required this.createdAt,
    this.onlyAdminsCanMessage = true,
    this.userRole = '',
  });

  factory CommunityModel.fromMap(Map<String, dynamic> map) {
    print('DEBUG CommunityModel.fromMap map: $map');
    final rawOnlyAdmin =
        map['onlyAdminsCanMessage'] ?? map['only_admins_can_message'];
    final bool parsedOnlyAdmin = rawOnlyAdmin == null
        ? true
        : (rawOnlyAdmin == true ||
              rawOnlyAdmin.toString() == '1' ||
              rawOnlyAdmin.toString().toLowerCase() == 'true');

    String avatarStr =
        (map['avatar'] ??
                map['avatar_url'] ??
                map['image'] ??
                map['logo'] ??
                '')
            .toString()
            .trim();
    if (avatarStr == 'null' || avatarStr == 'undefined') {
      avatarStr = '';
    }

    String categoryStr = (map['category'] ?? map['topic'] ?? map['type'] ?? '')
        .toString()
        .trim();
    if (categoryStr == 'null' || categoryStr == 'undefined') {
      categoryStr = '';
    }

    return CommunityModel(
      id: (map['id'] ?? map['_id'] ?? '').toString(),
      name: (map['name'] ?? map['title'] ?? '').toString(),
      description: (map['description'] ?? map['desc'] ?? '').toString(),
      category: categoryStr,
      avatar: avatarStr,
      memberCount: _parseInt(
        map['memberCount'] ??
            map['member_count'] ??
            map['members_count'] ??
            map['members'] ??
            0,
      ),
      isJoined:
          map['isJoined'] == true ||
          map['is_joined'] == true ||
          map['joined'] == true ||
          (map['role'] != null &&
              map['role'].toString().trim().isNotEmpty &&
              map['role'].toString().toLowerCase() != 'null'),
      ownerId: _parseOwnerId(map['ownerId'] ?? map['owner_id'] ?? map['owner']),
      createdAt: (map['createdAt'] ?? map['created_at'] ?? '').toString(),
      onlyAdminsCanMessage: parsedOnlyAdmin,
      userRole: (map['userRole'] ?? map['user_role'] ?? map['role'] ?? '')
          .toString(),
    );
  }

  static String _parseOwnerId(dynamic owner) {
    if (owner == null) return '';
    if (owner is Map) {
      return (owner['id'] ?? owner['_id'] ?? '').toString();
    }
    return owner.toString();
  }

  CommunityModel copyWith({
    bool? isJoined,
    int? memberCount,
    bool? onlyAdminsCanMessage,
    String? userRole,
  }) {
    return CommunityModel(
      id: id,
      name: name,
      description: description,
      category: category,
      avatar: avatar,
      memberCount: memberCount ?? this.memberCount,
      isJoined: isJoined ?? this.isJoined,
      ownerId: ownerId,
      createdAt: createdAt,
      onlyAdminsCanMessage: onlyAdminsCanMessage ?? this.onlyAdminsCanMessage,
      userRole: userRole ?? this.userRole,
    );
  }

  static int _parseInt(dynamic val) {
    if (val is int) return val;
    if (val is double) return val.toInt();
    if (val is String) return int.tryParse(val) ?? 0;
    if (val is List) return val.length;
    return 0;
  }
}
