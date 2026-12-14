import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart';
import '../../model/community_model.dart';
import '../../model/community_message_model.dart';
import '../services/community_service.dart';
import 'auth_controller.dart';

class CommunityController extends GetxController {
  final CommunityService _service = CommunityService();

  // Observables
  final communities = <CommunityModel>[].obs;
  final myCommunities = <CommunityModel>[].obs;
  final isLoading = false.obs;
  final isCreating = false.obs;
  final isUpdating = false.obs;
  final isActionLoading = ''.obs; // holds community id during join/leave

  String get _token => Get.find<AuthController>().token.value;
  String get _myUserId => Get.find<AuthController>().userId.value;
  String get myUserId => _myUserId;

  void clearData() {
    communities.clear();
    myCommunities.clear();
  }

  @override
  void onInit() {
    super.onInit();
    fetchCommunities();
  }

  // Fetch all communities
  Future<void> fetchCommunities() async {
    if (_token.isEmpty) return;
    isLoading.value = true;
    try {
      final all = await _service.listCommunities(_token);
      communities.assignAll(all);
      myCommunities.assignAll(all.where((c) => c.isJoined).toList());
      update();
    } catch (e) {
      print('fetchCommunities error: $e');
      _showError('Failed to load communities. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  // Create community
  Future<bool> createCommunity({
    required String name,
    required String description,
    required String category,
    String? avatar,
  }) async {
    if (_token.isEmpty) return false;
    isCreating.value = true;
    try {
      final newCommunity = await _service.createCommunity(
        _token,
        name: name,
        description: description,
        category: category,
        avatar: avatar,
      );
      if (newCommunity != null) {
        await fetchCommunities();
        _showSuccess('Community "${newCommunity.name}" created successfully!');
        return true;
      } else {
        _showError('Failed to create community. Please try again.');
        return false;
      }
    } catch (e) {
      print('createCommunity error: $e');
      _showError('Failed to create community.');
      return false;
    } finally {
      isCreating.value = false;
    }
  }

  // Join community
  Future<void> joinCommunity(String id) async {
    if (_token.isEmpty) return;
    isActionLoading.value = id;
    try {
      final ok = await _service.joinCommunity(_token, id);
      if (ok) {
        _updateJoinStatus(id, joined: true);
        _showSuccess('Successfully joined the community!');
      } else {
        _showError('Failed to join community. Please try again.');
      }
    } catch (e) {
      print('joinCommunity error: $e');
      _showError('Failed to join community.');
    } finally {
      isActionLoading.value = '';
    }
  }

  // Leave community
  Future<void> leaveCommunity(String id) async {
    if (_token.isEmpty) return;
    isActionLoading.value = id;
    try {
      final ok = await _service.leaveCommunity(_token, id);
      if (ok) {
        _updateJoinStatus(id, joined: false);
        _showSuccess('You have left the community.');
      } else {
        _showError('Failed to leave community. Please try again.');
      }
    } catch (e) {
      print('leaveCommunity error: $e');
      _showError('Failed to leave community.');
    } finally {
      isActionLoading.value = '';
    }
  }

  // Delete community (owner only)
  Future<bool> deleteCommunity(String id) async {
    if (_token.isEmpty) return false;
    try {
      final ok = await _service.deleteCommunity(_token, id);
      if (ok) {
        communities.removeWhere((c) => c.id == id);
        myCommunities.removeWhere((c) => c.id == id);
        _showSuccess('Community deleted successfully.');
        return true;
      } else {
        _showError('Failed to delete community. Please try again.');
        return false;
      }
    } catch (e) {
      print('deleteCommunity error: $e');
      _showError('Failed to delete community.');
      return false;
    }
  }

  // Get members of a community
  Future<List<Map<String, dynamic>>> getCommunityMembers(String id) async {
    if (_token.isEmpty) return [];
    try {
      return await _service.getCommunityMembers(_token, id);
    } catch (e) {
      print('getCommunityMembers error: $e');
      return [];
    }
  }

  // Helpers
  bool isOwner(CommunityModel community) => community.ownerId == _myUserId;

  void _updateJoinStatus(String id, {required bool joined}) {
    final idx = communities.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final updated = communities[idx].copyWith(
        isJoined: joined,
        userRole: joined ? 'member' : '',
        memberCount: (communities[idx].memberCount + (joined ? 1 : -1)).clamp(
          0,
          9999999,
        ),
      );
      communities[idx] = updated;
      myCommunities.value = communities.where((c) => c.isJoined).toList();
      communities.refresh();
      myCommunities.refresh();
      update();
    }
  }

  void _showSuccess(String msg) {
    if (Get.context == null) return;
    Get.snackbar(
      'Success',
      msg,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xff00F5A0).withValues(alpha: 0.9),
      colorText: Colors.black,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
    );
  }

  void _showError(String msg) {
    if (Get.context == null) return;
    Get.snackbar(
      'Error',
      msg,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xffFF4C6A).withValues(alpha: 0.9),
      colorText: Colors.white,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
    );
  }

  // Chat State
  final chatMessages = <CommunityMessageModel>[].obs;
  final isMessagesLoading = false.obs;
  final isSending = false.obs;

  // Fetch Chat Messages
  Future<void> fetchMessages(String communityId) async {
    if (_token.isEmpty) return;
    isMessagesLoading.value = true;
    try {
      final list = await _service.getCommunityMessages(
        _token,
        communityId,
        currentUserId: _myUserId,
      );
      chatMessages.value = list.reversed.toList();
    } catch (e) {
      print('fetchMessages error: $e');
    } finally {
      isMessagesLoading.value = false;
    }
  }

  // Send Chat Message
  Future<bool> sendChatMessage(
    String communityId,
    String content,
    String type,
  ) async {
    if (_token.isEmpty) return false;
    isSending.value = true;
    try {
      final newMsg = await _service.sendCommunityMessage(
        _token,
        communityId,
        content,
        type,
        currentUserId: _myUserId,
      );
      if (newMsg != null) {
        chatMessages.insert(0, newMsg);
        return true;
      }
      return false;
    } catch (e) {
      print('sendChatMessage error: $e');
      return false;
    } finally {
      isSending.value = false;
    }
  }

  // Toggle Message Reaction
  Future<void> toggleMessageReaction(
    String communityId,
    String messageId,
    String emoji,
  ) async {
    if (_token.isEmpty) return;

    final index = chatMessages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;

    final originalMsg = chatMessages[index];
    List<MessageReaction> reactions = List.from(originalMsg.reactions);

    final reactIdx = reactions.indexWhere((r) => r.emoji == emoji);
    if (reactIdx != -1) {
      final r = reactions[reactIdx];
      if (r.isMyReaction) {
        if (r.count <= 1) {
          reactions.removeAt(reactIdx);
        } else {
          reactions[reactIdx] = r.copyWith(
            count: r.count - 1,
            isMyReaction: false,
            userIds: r.userIds.where((u) => u != _myUserId).toList(),
          );
        }
      } else {
        reactions[reactIdx] = r.copyWith(
          count: r.count + 1,
          isMyReaction: true,
          userIds: [...r.userIds, _myUserId],
        );
      }
    } else {
      reactions.add(
        MessageReaction(
          emoji: emoji,
          count: 1,
          isMyReaction: true,
          userIds: [_myUserId],
        ),
      );
    }

    chatMessages[index] = originalMsg.copyWith(reactions: reactions);
    chatMessages.refresh();

    final success = await _service.reactToMessage(
      _token,
      communityId,
      messageId,
      emoji,
    );
    if (!success &&
        index < chatMessages.length &&
        chatMessages[index].id == messageId) {
      chatMessages[index] = originalMsg;
      chatMessages.refresh();
    }
  }

  // Fetch Community Details
  Future<CommunityModel?> fetchCommunityDetails(String id) async {
    if (_token.isEmpty) return null;
    try {
      final updated = await _service.getCommunityById(_token, id);
      if (updated != null) {
        final idx = communities.indexWhere((c) => c.id == id);
        if (idx != -1) {
          communities[idx] = updated;
          myCommunities.value = communities.where((c) => c.isJoined).toList();
          communities.refresh();
        }
        return updated;
      }
    } catch (e) {
      print('fetchCommunityDetails error: $e');
    }
    return null;
  }

  // Toggle Admin Messaging Setting
  Future<bool> toggleAdminMessaging(String communityId, bool onlyAdmins) async {
    if (_token.isEmpty) return false;
    try {
      final ok = await _service.updateCommunitySettings(
        _token,
        communityId,
        onlyAdminsCanMessage: onlyAdmins,
      );
      if (ok) {
        final idx = communities.indexWhere((c) => c.id == communityId);
        if (idx != -1) {
          communities[idx] = communities[idx].copyWith(
            onlyAdminsCanMessage: onlyAdmins,
          );
          myCommunities.value = communities.where((c) => c.isJoined).toList();
          communities.refresh();
        }
        _showSuccess('Community settings updated.');
        return true;
      }
      return false;
    } catch (e) {
      print('toggleAdminMessaging error: $e');
      _showError('Failed to update community settings.');
      return false;
    }
  }

  // Update community
  Future<bool> updateCommunity({
    required String id,
    required String name,
    required String description,
    required String category,
    String? avatar,
  }) async {
    if (_token.isEmpty) return false;
    isUpdating.value = true;
    try {
      final data = <String, dynamic>{
        'name': name,
        'description': description,
        'category': category,
      };
      if (avatar != null) {
        data['avatar'] = avatar;
        data['avatarUrl'] = avatar;
        data['avatar_url'] = avatar;
      }
      print('CommunityController.updateCommunity sending: $data');
      final ok = await _service.updateCommunity(_token, id, data);
      print('CommunityController.updateCommunity result: $ok');
      if (ok) {
        await fetchCommunities();
        _showSuccess('Community updated successfully!');
        return true;
      } else {
        _showError('Failed to update community. Please try again.');
        return false;
      }
    } catch (e) {
      print('updateCommunity error: $e');
      _showError('Failed to update community.');
      return false;
    } finally {
      isUpdating.value = false;
    }
  }

  // Change Member Role
  Future<bool> changeMemberRole(
    String communityId,
    String userId,
    String role,
  ) async {
    if (_token.isEmpty) return false;
    try {
      final ok = await _service.updateMemberRole(
        _token,
        communityId,
        userId,
        role,
      );
      if (ok) {
        _showSuccess('Member role updated to $role.');
        return true;
      }
      return false;
    } catch (e) {
      print('changeMemberRole error: $e');
      String msg = 'Failed to update member role.';
      if (e is DioException) {
        print('Response status: ${e.response?.statusCode}');
        print('Response data: ${e.response?.data}');
        if (e.response?.data != null && e.response?.data is Map) {
          msg =
              e.response?.data['message']?.toString() ??
              e.response?.data['error']?.toString() ??
              msg;
        }
      }
      _showError(msg);
      return false;
    }
  }

  // Helper Permissions
  bool isAdminOrOwner(CommunityModel community) {
    return isOwner(community) ||
        community.userRole.toLowerCase() == 'admin' ||
        community.userRole.toLowerCase() == 'owner';
  }

  bool canMessage(CommunityModel community) {
    if (!community.isJoined && !isOwner(community)) return false;
    // If onlyAdminsCanMessage is false, all joined members can send messages.
    // If onlyAdminsCanMessage is true, ONLY admins/owners can send messages.
    if (!community.onlyAdminsCanMessage) return true;
    return isAdminOrOwner(community);
  }

  // Upload Chat Media File
  Future<String?> uploadChatMedia(File file) async {
    if (_token.isEmpty) return null;
    try {
      return await _service.uploadMediaFile(_token, file);
    } catch (e) {
      print('uploadChatMedia error: $e');
      return null;
    }
  }
}
