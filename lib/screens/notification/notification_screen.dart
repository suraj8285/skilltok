import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_Constant/api_Constant.dart';
import '../../core/constants/app_colors.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/notification_service.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final List<Map<String, dynamic>> _notifications = [];
  final ScrollController _scrollController = ScrollController();

  int _currentPage = 1;
  int _totalPages = 1;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _fetchNotifications(page: 1);
    _scrollController.addListener(_onScroll);
    _markAllAsRead();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _hasMore && _currentPage < _totalPages) {
        _fetchNotifications(page: _currentPage + 1, isLoadMore: true);
      }
    }
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') ??
        prefs.getString('access_token') ??
        prefs.getString('auth_token');
  }

  Future<void> _fetchNotifications({
    required int page,
    bool isLoadMore = false,
  }) async {
    if (isLoadMore) {
      setState(() => _isLoadingMore = true);
    } else {
      setState(() => _isLoading = true);
    }

    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
        return;
      }

      final response = await http.get(
        Uri.parse(ApiConstants.getNotifications(page: page, limit: 20)),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final resData = jsonDecode(response.body);
        final List<dynamic> list =
            ((resData['data'] ?? resData['notifications'] ?? []) as List);

        final fetchedNotifications = list
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        setState(() {
          _currentPage = (resData['page'] ?? page) as int;
          _totalPages = (resData['total_pages'] ?? 1) as int;
          _hasMore = _currentPage < _totalPages;

          if (isLoadMore) {
            _notifications.addAll(fetchedNotifications);
          } else {
            _notifications.clear();
            _notifications.addAll(fetchedNotifications);
          }
        });
      }
    } catch (e) {
      debugPrint('❌ Error fetching notifications: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _deleteNotification(String notificationId, int index) async {
    final removedItem = _notifications[index];
    setState(() {
      _notifications.removeAt(index);
    });

    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return;

      final response = await http.delete(
        Uri.parse(ApiConstants.deleteNotification(notificationId)),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        Get.snackbar(
          'Notification Deleted',
          'Notification removed successfully',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surfaceCard,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        // Rollback if failed
        setState(() {
          _notifications.insert(index, removedItem);
        });
      }
    } catch (e) {
      debugPrint('❌ Error deleting notification: $e');
      setState(() {
        _notifications.insert(index, removedItem);
      });
    }
  }

  Future<void> _clearAllNotifications() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        title: const Text(
          'Clear All Notifications',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to clear all notifications?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Clear All',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return;

      final response = await http.delete(
        Uri.parse(ApiConstants.clearAllNotifications),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _notifications.clear();
        });
        Get.snackbar(
          'Cleared All',
          'All notifications cleared',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surfaceCard,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('❌ Error clearing all notifications: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) return;

      await http.put(
        Uri.parse(ApiConstants.markAllNotificationsAsRead),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    } catch (e) {
      debugPrint('❌ Error marking all notifications read: $e');
    }
  }

  Future<void> _onNotificationTap(Map<String, dynamic> item) async {
    final notificationId = item['id']?.toString();
    if (notificationId != null) {
      try {
        final token = await _getToken();
        if (token != null) {
          http.put(
            Uri.parse(ApiConstants.markNotificationAsRead(notificationId)),
            headers: {'Authorization': 'Bearer $token'},
          );
        }
      } catch (_) {}
    }

    // Pass parameters to NotificationService for redirection
    final payloadData = {
      'type': item['type'],
      'communityId': item['community_id'] ?? item['communityId'],
      'videoId': item['video_id'] ?? item['videoId'],
      'userId': item['actor_id'] ?? item['userId'],
      'communityName': item['community_name'],
    };

    NotificationService.handleNotificationClick(payloadData);
  }

  String _formatTime(dynamic rawDate) {
    if (rawDate == null) return '';
    try {
      final DateTime dt = DateTime.parse(rawDate.toString()).toLocal();
      final Duration diff = DateTime.now().difference(dt);

      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (e) {
      return '';
    }
  }

  Widget _getNotificationIcon(String type) {
    IconData iconData = Icons.notifications_rounded;
    Color iconColor = AppColors.primaryGreen;

    switch (type) {
      case 'COMMUNITY_REACTION':
        iconData = Icons.favorite_rounded;
        iconColor = const Color(0xFFFF4B72);
        break;
      case 'COMMUNITY_CREATED':
        iconData = Icons.group_add_rounded;
        iconColor = AppColors.primaryPurple;
        break;
      case 'COMMUNITY_JOINED':
        iconData = Icons.person_add_alt_1_rounded;
        iconColor = AppColors.primaryBlue;
        break;
      case 'CHAT':
        iconData = Icons.forum_rounded;
        iconColor = AppColors.primaryGreen;
        break;
      case 'LIKE':
        iconData = Icons.favorite_rounded;
        iconColor = const Color(0xFFFF4B72);
        break;
      case 'COMMENT':
        iconData = Icons.chat_bubble_rounded;
        iconColor = AppColors.accent;
        break;
      case 'FOLLOW':
        iconData = Icons.person_add_rounded;
        iconColor = AppColors.primaryBlue;
        break;
      case 'TAG':
        iconData = Icons.local_offer_rounded;
        iconColor = AppColors.accent;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      child: Icon(iconData, size: 16, color: iconColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      final bgColor = isDark ? Colors.black : Colors.white;
      final overlayColor = isDark
          ? Colors.black.withValues(alpha: 0.78)
          : Colors.white.withValues(alpha: 0.85);
      final textColor = isDark ? Colors.white : Colors.black87;
      final subtitleColor = isDark
          ? AppColors.textSecondary
          : Colors.grey.shade700;
      final cardBg = isDark ? AppColors.surface : Colors.grey.shade100;
      final cardBgHi = isDark ? AppColors.surfaceHi : Colors.white;

      return Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            /// BACKGROUND IMAGE
            if (isDark)
              Positioned.fill(
                child: Image.asset(
                  'assets/background_skilltok.png',
                  fit: BoxFit.cover,
                ),
              )
            else
              Positioned.fill(
                child: Image.asset(
                  'assets/light_theme.jpeg',
                  fit: BoxFit.cover,
                ),
              ),

            /// OVERLAY
            Positioned.fill(child: Container(color: overlayColor)),

            /// CONTENT
            SafeArea(
              child: Column(
                children: [
                  /// APP BAR
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 12.0,
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: isDark ? Colors.white : Colors.black87,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          'Notifications',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        if (_notifications.isNotEmpty)
                          IconButton(
                            icon: Icon(
                              Icons.delete_sweep_rounded,
                              color: isDark
                                  ? AppColors.textSecondary
                                  : Colors.grey.shade700,
                            ),
                            tooltip: 'Clear All',
                            onPressed: _clearAllNotifications,
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.primaryGreen,
                      backgroundColor: cardBg,
                      onRefresh: () => _fetchNotifications(page: 1),
                      child: _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primaryGreen,
                              ),
                            )
                          : _notifications.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.05)
                                          : Colors.grey.shade200,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.notifications_off_outlined,
                                      size: 64,
                                      color: isDark
                                          ? AppColors.textDim
                                          : Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No Notifications Yet',
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'When someone reacts to your messages,\njoins your community, or creates a community,\nyou will see it here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isDark
                                          ? AppColors.textDim
                                          : Colors.grey.shade600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              itemCount:
                                  _notifications.length + (_hasMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _notifications.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16.0),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: AppColors.primaryGreen,
                                      ),
                                    ),
                                  );
                                }

                                final item = _notifications[index];
                                final id = item['id']?.toString() ?? '';
                                final title =
                                    item['title']?.toString() ?? 'Notification';
                                final body = item['body']?.toString() ?? '';
                                final type = item['type']?.toString() ?? '';
                                final actorAvatar =
                                    item['actor_avatar']?.toString() ?? '';
                                final createdAt = item['created_at'];
                                final isRead = item['is_read'] == true;

                                return Dismissible(
                                  key: Key(id),
                                  direction: DismissDirection.endToStart,
                                  onDismissed: (_) =>
                                      _deleteNotification(id, index),
                                  background: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 20),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: AppColors.danger,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Icon(
                                      Icons.delete_forever_rounded,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                  ),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: isRead ? cardBg : cardBgHi,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isRead
                                            ? (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.04,
                                                    )
                                                  : Colors.grey.shade300)
                                            : AppColors.primaryGreen.withValues(
                                                alpha: 0.3,
                                              ),
                                        width: 1,
                                      ),
                                      boxShadow: isDark
                                          ? []
                                          : [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.04,
                                                ),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                    ),
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                      onTap: () => _onNotificationTap(item),
                                      leading: Stack(
                                        children: [
                                          CircleAvatar(
                                            radius: 24,
                                            backgroundColor: isDark
                                                ? Colors.grey.shade800
                                                : Colors.grey.shade300,
                                            backgroundImage:
                                                (actorAvatar.isNotEmpty)
                                                ? NetworkImage(actorAvatar)
                                                : null,
                                            child: actorAvatar.isEmpty
                                                ? Icon(
                                                    Icons.person_rounded,
                                                    color: isDark
                                                        ? Colors.white70
                                                        : Colors.black54,
                                                    size: 24,
                                                  )
                                                : null,
                                          ),
                                          Positioned(
                                            right: 0,
                                            bottom: 0,
                                            child: _getNotificationIcon(type),
                                          ),
                                        ],
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: TextStyle(
                                                color: textColor,
                                                fontWeight: isRead
                                                    ? FontWeight.w600
                                                    : FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatTime(createdAt),
                                            style: TextStyle(
                                              color: isDark
                                                  ? AppColors.textDim
                                                  : Colors.grey.shade600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(
                                          top: 4.0,
                                        ),
                                        child: Text(
                                          body,
                                          style: TextStyle(
                                            color: subtitleColor,
                                            fontSize: 13.5,
                                            height: 1.3,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      trailing: IconButton(
                                        icon: Icon(
                                          Icons.close_rounded,
                                          color: isDark
                                              ? AppColors.textDim
                                              : Colors.grey.shade500,
                                          size: 18,
                                        ),
                                        onPressed: () =>
                                            _deleteNotification(id, index),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
