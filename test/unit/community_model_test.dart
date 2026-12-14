import 'package:flutter_test/flutter_test.dart';
import 'package:skilltok/model/community_model.dart';

void main() {
  group('CommunityModel Unit Tests', () {
    test('CommunityModel.fromMap parses correctly', () {
      final map = {
        'id': '123',
        'name': 'Flutter Devs',
        'description': 'A community for Flutter developers',
        'category': 'Technology',
        'avatar': 'https://example.com/avatar.png',
        'memberCount': 42,
        'isJoined': true,
        'ownerId': 'user_1',
        'createdAt': '2026-01-01T00:00:00Z',
        'onlyAdminsCanMessage': false,
        'userRole': 'member',
      };

      final community = CommunityModel.fromMap(map);

      expect(community.id, '123');
      expect(community.name, 'Flutter Devs');
      expect(community.description, 'A community for Flutter developers');
      expect(community.category, 'Technology');
      expect(community.avatar, 'https://example.com/avatar.png');
      expect(community.memberCount, 42);
      expect(community.isJoined, true);
      expect(community.ownerId, 'user_1');
      expect(community.createdAt, '2026-01-01T00:00:00Z');
      expect(community.onlyAdminsCanMessage, false);
      expect(community.userRole, 'member');
    });

    test('CommunityModel copyWith works correctly', () {
      const community = CommunityModel(
        id: '123',
        name: 'Flutter Devs',
        description: 'Desc',
        category: 'Tech',
        avatar: '',
        memberCount: 10,
        isJoined: false,
        ownerId: 'u1',
        createdAt: 'now',
      );

      final updated = community.copyWith(isJoined: true, memberCount: 11);
      expect(updated.isJoined, true);
      expect(updated.memberCount, 11);
      expect(updated.name, 'Flutter Devs');
    });
  });
}
