// lib/screens/widgets/creator_studio_tab.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../communities/communities_screen.dart';
import '../communities/create_community_sheet.dart';
import '../mainapp/profile_screen.dart';
import '../mainapp/video_reel_screen.dart';
import '../notification/notification_screen.dart';

class CreatorStudioTab extends StatefulWidget {
  final VoidCallback onUploadTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onStoryTap;
  const CreatorStudioTab({
    super.key,
    required this.onUploadTap,
    this.onProfileTap,
    this.onStoryTap,
  });

  @override
  State<CreatorStudioTab> createState() => CreatorStudioTabState();
}

class CreatorStudioTabState extends State<CreatorStudioTab> {
  final AuthService _authService = AuthService();
  List<Map<String, dynamic>> _myVideos = [];
  bool _isLoading = true;
  String _errorMessage = '';

  int get _totalViews {
    int total = 0;
    for (var v in _myVideos) {
      final views = v['view_count'] ?? v['viewCount'] ?? 0;
      if (views is num) total += views.toInt();
    }
    return total;
  }

  int get _totalLikes {
    int total = 0;
    for (var v in _myVideos) {
      final likes = v['like_count'] ?? v['likes_count'] ?? v['likeCount'] ?? 0;
      if (likes is num) total += likes.toInt();
    }
    return total;
  }

  @override
  void initState() {
    super.initState();
    loadVideos();
  }

  Future<void> loadVideos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final res = await _authService.getMyVideos(token);
      if (res['success'] == true && res['data'] != null) {
        final data = res['data'];
        List rawList = [];
        if (data is Map && data['videos'] is List) {
          rawList = data['videos'] as List;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        } else if (data is List) {
          rawList = data;
        }

        if (mounted) {
          setState(() {
            _myVideos = rawList
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList();
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Could not load your videos.';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Network error while loading studio data.';
          _isLoading = false;
        });
      }
    }
  }

  String _formatNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return Stack(
        children: [
          if (isDark)
            Positioned.fill(
              child: Image.asset(
                'assets/background_skilltok.png',
                fit: BoxFit.cover,
              ),
            )
          else
            Positioned.fill(
              child: Image.asset('assets/light_theme.jpeg', fit: BoxFit.cover),
            ),
          if (isDark)
            Positioned.fill(
              child: Container(color: Colors.black.withValues(alpha: 0.78)),
            ),
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppColors.accent,
              backgroundColor: isDark ? AppColors.surface : Colors.white,
              onRefresh: loadVideos,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader(context, isDark)),
                  SliverToBoxAdapter(child: _buildPerformanceOverview(isDark)),
                  SliverToBoxAdapter(child: _buildUploadBanner(isDark)),
                  SliverToBoxAdapter(child: _buildCommunityBanner(isDark)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'My Uploaded Videos (${_myVideos.length})',
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.refresh_rounded,
                              color: isDark
                                  ? Colors.white54
                                  : Colors.grey.shade600,
                              size: 20,
                            ),
                            onPressed: loadVideos,
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildVideosGridSliver(isDark),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
    String username = 'Creator';
    if (Get.isRegistered<AuthController>()) {
      final name = Get.find<AuthController>().username.value;
      if (name.isNotEmpty) username = name;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceCard : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Image.asset(
                  'assets/properlogo.png',
                  width: 32,
                  height: 32,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'SkillTok',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00F5A0), Color(0xFF00D9F5)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'STUDIO',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '@$username',
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () => Get.to(() => const NotificationScreen()),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceCard
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.notifications_none_rounded,
                    color: isDark ? Colors.white : Colors.black87,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  if (widget.onProfileTap != null) {
                    widget.onProfileTap!();
                  } else {
                    Get.to(
                      () => ProfileScreen(
                        userId: Get.find<AuthController>().userId.value,
                      ),
                    );
                  }
                },
                child: Obx(() {
                  final avatarUrl = Get.isRegistered<AuthController>()
                      ? Get.find<AuthController>().avatarUrl.value
                      : '';
                  return Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryGreen,
                        width: 1.5,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: isDark
                          ? Colors.grey.shade800
                          : Colors.grey.shade300,
                      backgroundImage: avatarUrl.isNotEmpty
                          ? NetworkImage(avatarUrl)
                          : null,
                      child: avatarUrl.isEmpty
                          ? Icon(
                              Icons.person,
                              color: isDark ? Colors.white : Colors.black87,
                              size: 16,
                            )
                          : null,
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              _buildMenuButton(context, isDark),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuButton(BuildContext context, bool isDark) {
    return PopupMenuButton<String>(
      color: isDark ? AppColors.surfaceMenu : Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade300),
      ),
      offset: const Offset(0, 45),
      onSelected: (value) async {
        switch (value) {
          case "profile":
            if (widget.onProfileTap != null) {
              widget.onProfileTap!();
            } else {
              Get.to(
                () => ProfileScreen(
                  userId: Get.find<AuthController>().userId.value,
                ),
              );
            }
            break;
          case "settings":
            Navigator.pushNamed(context, AppRoutes.settings);
            break;
          case "communities":
            Get.to(() => const CommunitiesScreen());
            break;
          case "community":
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const CreateCommunitySheet(),
            );
            break;
          case "appearance":
            _showComingSoon(context);
            break;
          case "account":
            _showComingSoon(context);
            break;
          case "link_device":
            _showComingSoon(context);
            break;
          case "logout":
            _confirmLogout(context);
            break;
        }
      },
      itemBuilder: (context) => [
        _menuItem(
          "settings",
          Icons.settings_outlined,
          "Settings",
          AppColors.primaryGreen,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "communities",
          Icons.groups_2_outlined,
          "Communities",
          AppColors.accent,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "community",
          Icons.add_circle_outline_rounded,
          "New Community",
          AppColors.accent,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "appearance",
          Icons.palette_outlined,
          "Appearance",
          AppColors.gold,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "account",
          Icons.manage_accounts_outlined,
          "Account",
          AppColors.primaryGreen,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "link_device",
          Icons.devices_other_outlined,
          "Link Device",
          AppColors.accent,
          isDark,
        ),
        const PopupMenuDivider(),
        _menuItem(
          "logout",
          Icons.logout,
          "Logout",
          AppColors.error,
          isDark,
          textColor: AppColors.error,
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceCard : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          Icons.menu_rounded,
          color: isDark ? Colors.white : Colors.black87,
          size: 18,
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label,
    Color iconColor,
    bool isDark, {
    Color? textColor,
  }) {
    final resolvedTextColor =
        textColor ?? (isDark ? Colors.white : Colors.black87);
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: resolvedTextColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.hourglass_top_rounded, color: AppColors.gold, size: 18),
            SizedBox(width: 8),
            Text(
              "Coming Soon",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white12),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xff141414),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xff1A1A1A) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isDark ? Colors.white10 : Colors.grey.shade300,
          ),
        ),
        title: Text(
          "Logout",
          style: TextStyle(
            color: isDark ? Colors.white : Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          "Are you sure you want to logout?",
          style: TextStyle(
            color: isDark ? Colors.white70 : Colors.grey.shade700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              "Cancel",
              style: TextStyle(
                color: isDark ? Colors.grey : Colors.grey.shade600,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await Get.find<AuthController>().logout();
            },
            child: const Text(
              "Logout",
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceOverview(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceCard : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.grey.shade300,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.analytics_outlined,
                  color: AppColors.accent,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Channel Analytics',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _buildStatColumn(
                  'Total Videos',
                  _formatNumber(_myVideos.length),
                  Icons.video_collection_outlined,
                  isDark,
                ),
                _buildDivider(isDark),
                _buildStatColumn(
                  'Total Views',
                  _formatNumber(_totalViews),
                  Icons.remove_red_eye_outlined,
                  isDark,
                ),
                _buildDivider(isDark),
                _buildStatColumn(
                  'Total Likes',
                  _formatNumber(_totalLikes),
                  Icons.favorite_border_rounded,
                  isDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Container(
      width: 1,
      height: 38,
      color: isDark ? Colors.white12 : Colors.grey.shade300,
    );
  }

  Widget _buildStatColumn(
    String label,
    String value,
    IconData icon,
    bool isDark,
  ) {
    return Expanded(
      child: Column(
        children: [
          Icon(
            icon,
            color: isDark ? Colors.white38 : Colors.grey.shade600,
            size: 18,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isDark ? Colors.white54 : Colors.grey.shade600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadBanner(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: GestureDetector(
        onTap: widget.onUploadTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF00F5A0), Color(0xFF00D9F5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00F5A0).withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.black,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upload New Content',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        'Record, edit, add music and publish',
                        style: TextStyle(color: Colors.black87, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.black87,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommunityBanner(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceCard : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.grey.shade300,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.groups_2_rounded,
                    color: AppColors.accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Creator Communities',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'View & manage communities or build a new one',
                        style: TextStyle(
                          color: isDark ? Colors.white54 : Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : Colors.black87,
                      side: BorderSide(
                        color: isDark ? Colors.white24 : Colors.grey.shade400,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => Get.to(() => const CommunitiesScreen()),
                    icon: const Icon(Icons.explore_outlined, size: 16),
                    label: const Text(
                      'Explore',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const CreateCommunitySheet(),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'New Community',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideosGridSliver(bool isDark) {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: Center(
            child: Text(
              _errorMessage,
              style: TextStyle(
                color: isDark ? Colors.white54 : Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    if (_myVideos.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : Colors.grey.shade200,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.video_library_outlined,
                  color: isDark ? Colors.white38 : Colors.grey.shade600,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No Videos Uploaded Yet',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Upload videos to showcase your skills to Skilltok viewers.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.white54 : Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                ),
                onPressed: widget.onUploadTap,
                icon: const Icon(Icons.add, size: 18),
                label: const Text(
                  'Create First Video',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.68,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final video = _myVideos[index];
          final thumbUrl =
              (video['thumbnail_url'] ??
                      video['thumbnailUrl'] ??
                      video['thumbnail'] ??
                      '')
                  .toString();
          final title = (video['title'] ?? 'Untitled Video').toString();
          final views = video['view_count'] ?? video['viewCount'] ?? 0;
          final likes = video['like_count'] ?? video['likes_count'] ?? 0;

          return GestureDetector(
            onTap: () {
              Get.to(() => VideoReelScreen(videos: [video], initialIndex: 0));
            },
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceCard : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.grey.shade300,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (thumbUrl.isNotEmpty)
                    Image.network(
                      thumbUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: isDark
                            ? AppColors.surfaceHi
                            : Colors.grey.shade200,
                        child: Icon(
                          Icons.movie_creation_outlined,
                          color: isDark ? Colors.white30 : Colors.grey.shade600,
                          size: 32,
                        ),
                      ),
                    )
                  else
                    Container(
                      color: isDark
                          ? AppColors.surfaceHi
                          : Colors.grey.shade200,
                      child: Icon(
                        Icons.movie_creation_outlined,
                        color: isDark ? Colors.white30 : Colors.grey.shade600,
                        size: 32,
                      ),
                    ),
                  // Gradient shadow
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.85),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  // Center play button
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  // Bottom info
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.remove_red_eye_outlined,
                              color: Colors.white70,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatNumber(views is num ? views.toInt() : 0),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.favorite_rounded,
                              color: Colors.redAccent,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatNumber(likes is num ? likes.toInt() : 0),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }, childCount: _myVideos.length),
      ),
    );
  }
}
