import 'dart:core';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skilltok/screens/mainapp/profile_screen.dart';
import 'package:skilltok/widgets/communitytab.dart';
import '../../../../routes/app_routes.dart';
import '../../bottomnavscreen/story_screen.dart';
import '../../bottomnavscreen/createpost_screen.dart';
import '../../bottomnavscreen/reels_screen.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/community_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/app_update_service.dart';
import '../../screens/communities/create_community_sheet.dart';
import '../../screens/communities/communities_screen.dart';
import '../../widgets/exploretab.dart';
import 'favorites_tab.dart';
import 'following_tab.dart';
import '../../core/services/deep_link_service.dart';
import '../mainapp/video_reel_screen.dart';
import '../widgets/creator_studio_tab.dart';
import '../notification/notification_screen.dart';
import '../../core/constants/app_colors.dart';
import 'package:get/get.dart';

enum FollowingFilter { all, community, favourites }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime? _lastPressedAt;

  int currentIndex = 0;
  final Set<int> _visitedIndices = {0};
  int _tabIndex = 0;
  FollowingFilter _followingFilter = FollowingFilter.all;
  bool _isNavVisible = true;
  static const double _kHeaderMaxHeight = 100.0;

  final GlobalKey<FollowingTabState> followingKey =
      GlobalKey<FollowingTabState>();
  final GlobalKey<ProfileScreenState> profileKey =
      GlobalKey<ProfileScreenState>();
  final GlobalKey<StoryScreenState> storyKey = GlobalKey<StoryScreenState>();

  Worker? _deepLinkWorker;
  Worker? _profileDeepLinkWorker;
  String _userRole = 'user';

  static const _tabLabels = ["Following", "Explore"];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      if (_tabIndex != _tabController.index) {
        setState(() {
          _tabIndex = _tabController.index;
          _isNavVisible = true;
        });
      }
    });
    _loadUserRole();
    Get.find<AuthController>().fetchMyProfile();
    if (!Get.isRegistered<CommunityController>()) {
      Get.put(CommunityController(), permanent: true);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingDeepLink();
      _deepLinkWorker = ever(
        pendingDeepLinkVideo,
        (_) => _checkPendingDeepLink(),
      );
      _checkPendingProfileDeepLink();
      _profileDeepLinkWorker = ever(
        pendingDeepLinkProfile,
        (_) => _checkPendingProfileDeepLink(),
      );

      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && Get.isRegistered<AppUpdateService>()) {
          AppUpdateService.to.checkForUpdate(isManual: false);
        }
      });
    });
  }

  void _checkPendingDeepLink() {
    final videoMap = pendingDeepLinkVideo.value;
    final currentRoute = Get.currentRoute;
    print(
      "HomeScreen: _checkPendingDeepLink called, video null: ${videoMap == null}, currentRoute: $currentRoute",
    );
    if (videoMap != null) {
      if (_isCreator) {
        // Creators cannot watch other creators' video reels
        pendingDeepLinkVideo.value = null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Creators can only manage and view their own uploaded content.",
            ),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      if (currentRoute.contains('VideoReel') ||
          currentRoute.contains('video-reel')) {
        print(
          "HomeScreen: Already on VideoReelScreen, clearing pending link and skipping push",
        );
        pendingDeepLinkVideo.value = null;
        return;
      }
      pendingDeepLinkVideo.value = null;
      print(
        "HomeScreen: Cleared pendingDeepLinkVideo and scheduled push in 500ms",
      );

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          if (Get.currentRoute.contains('VideoReel') ||
              Get.currentRoute.contains('video-reel')) {
            print(
              "HomeScreen: Already on VideoReelScreen after delay, skipping push",
            );
            return;
          }
          print("HomeScreen: Pushing VideoReelScreen now via Get.to");
          Get.to(
            () => VideoReelScreen(videos: [videoMap], initialIndex: 0),
            preventDuplicates: false,
          );
        }
      });
    }
  }

  void _checkPendingProfileDeepLink() {
    final userId = pendingDeepLinkProfile.value;
    final currentRoute = Get.currentRoute;
    print(
      "HomeScreen: _checkPendingProfileDeepLink called, userId: $userId, currentRoute: $currentRoute",
    );
    if (userId != null && userId.isNotEmpty) {
      pendingDeepLinkProfile.value = null;
      print(
        "HomeScreen: Cleared pendingDeepLinkProfile and scheduled push in 500ms",
      );

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          if (Get.currentRoute == '/profile/$userId' ||
              Get.currentRoute.contains(userId)) {
            print(
              "HomeScreen: Already showing profile for $userId, skipping duplicate push.",
            );
            return;
          }
          print(
            "HomeScreen: Pushing ProfileScreen now via Get.to for userId: $userId",
          );
          Get.to(() => ProfileScreen(userId: userId), preventDuplicates: true);
        }
      });
    }
  }

  Future<void> _loadUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedRole = prefs.getString('userRole');
    if (cachedRole != null && cachedRole.isNotEmpty && mounted) {
      setState(() => _userRole = cachedRole);
    }
  }

  bool get _isCreator {
    if (Get.isRegistered<AuthController>()) {
      final r = Get.find<AuthController>().role.value;
      if (r.isNotEmpty) return r.toLowerCase() == 'creator';
    }
    return _userRole.toLowerCase() == 'creator';
  }

  @override
  void dispose() {
    _deepLinkWorker?.dispose();
    _profileDeepLinkWorker?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  String? profileImage;
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;

    // Always show nav bar when near top of scroll view
    if (notification.metrics.pixels <= 10) {
      if (!_isNavVisible) {
        setState(() {
          _isNavVisible = true;
        });
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      // Slide finger UP -> content scrolls DOWN -> hide nav bar
      if (delta > 6 && _isNavVisible) {
        setState(() {
          _isNavVisible = false;
        });
      }
      // Slide finger DOWN -> content scrolls UP -> show nav bar
      else if (delta < -6 && !_isNavVisible) {
        setState(() {
          _isNavVisible = true;
        });
      }
    } else if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.reverse && _isNavVisible) {
        if (notification.metrics.pixels > 30) {
          setState(() {
            _isNavVisible = false;
          });
        }
      } else if (notification.direction == ScrollDirection.forward &&
          !_isNavVisible) {
        setState(() {
          _isNavVisible = true;
        });
      }
    }

    return false;
  }

  void _switchTab(int i) {
    HapticFeedback.selectionClick();
    setState(() {
      _visitedIndices.add(i);
      currentIndex = i;
      _isNavVisible = true;
    });

    if (i == 0) {
      if (!_isCreator) {
        followingKey.currentState?.refreshFeed();
      }
      Get.find<AuthController>().fetchMyProfile();
    } else if (i == 3) {
      storyKey.currentState?.refreshStories();
    } else if (i == 4) {
      profileKey.currentState?.refreshProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        if (currentIndex != 0) {
          _switchTab(0);
          return;
        }

        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: [
                  Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.primaryGreen,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    "Press back again to exit",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              width: 240,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
                side: const BorderSide(color: Colors.white12),
              ),
              backgroundColor: const Color(0xff141414),
            ),
          );
          return;
        }

        SystemNavigator.pop();
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: Colors.transparent,
        bottomNavigationBar: Material(
          color: Colors.transparent,
          elevation: 0,
          child: AnimatedSlide(
            offset: _isNavVisible ? Offset.zero : const Offset(0, 1.2),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: AnimatedOpacity(
              opacity: _isNavVisible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              child: IgnorePointer(
                ignoring: !_isNavVisible,
                child: _NotchedDock(
                  currentIndex: currentIndex,
                  isCreator: _isCreator,
                  onTap: (i) => _switchTab(i),
                ),
              ),
            ),
          ),
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: IndexedStack(
            index: currentIndex,
            children: [
              _isCreator
                  ? CreatorStudioTab(
                      onUploadTap: () => _switchTab(2),
                      onProfileTap: () => _switchTab(4),
                      onStoryTap: () => _switchTab(3),
                    )
                  : Obx(() {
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
                              child: Image.asset(
                                'assets/light_theme.jpeg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          if (isDark)
                            Positioned.fill(
                              child: Container(
                                color: Colors.black.withValues(alpha: 0.78),
                              ),
                            ),
                          SafeArea(
                            bottom: false,
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeInOut,
                                  height: _isNavVisible
                                      ? _kHeaderMaxHeight
                                      : 0.0,
                                  child: ClipRect(
                                    child: OverflowBox(
                                      alignment: Alignment.topCenter,
                                      maxHeight: _kHeaderMaxHeight,
                                      minHeight: 0,
                                      child: AnimatedSlide(
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        curve: Curves.easeInOut,
                                        offset: _isNavVisible
                                            ? Offset.zero
                                            : const Offset(0, -1.0),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildHeader(context),
                                            _buildTabRow(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: TabBarView(
                                    controller: _tabController,
                                    children: [
                                      _buildFollowingArea(),
                                      const ExploreTab(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }),
              _visitedIndices.contains(1)
                  ? (_isCreator
                        ? const _CreatorCommunityView()
                        : ReelsScreen(isActive: currentIndex == 1))
                  : const SizedBox.shrink(),
              _visitedIndices.contains(2)
                  ? const CreatePostScreen()
                  : const SizedBox.shrink(),
              _visitedIndices.contains(3)
                  ? StoryScreen(key: storyKey)
                  : const SizedBox.shrink(),
              _visitedIndices.contains(4)
                  ? Obx(
                      () => ProfileScreen(
                        key: profileKey,
                        userId: Get.find<AuthController>().userId.value,
                      ),
                    )
                  : const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.textBlack,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Image.asset(
              'assets/properlogo.png',
              width: 35,
              height: 35,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            "SkillTok",
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => Get.to(() => const NotificationScreen()),
            child: topIcon(
              Icons.notifications_none_rounded,
              showDot: true,
              isDark: isDark,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _switchTab(4),
            child: Obx(() {
              final avatarUrl = Get.find<AuthController>().avatarUrl.value;
              return Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primaryGreen, width: 1.5),
                ),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.grey.shade800,
                  backgroundImage: avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
                  child: avatarUrl.isEmpty
                      ? const Icon(Icons.person, color: Colors.white, size: 16)
                      : null,
                ),
              );
            }),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            color: isDark ? AppColors.surfaceMenu : Colors.white,
            elevation: 12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: isDark ? Colors.white10 : Colors.grey.shade300,
              ),
            ),
            offset: const Offset(0, 45),
            onSelected: (value) async {
              switch (value) {
                case "profile":
                  _switchTab(4);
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
                  showComingSoon();
                  break;
                case "account":
                  showComingSoon();
                  break;
                case "link_device":
                  showComingSoon();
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
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "communities",
                Icons.groups_2_outlined,
                "Communities",
                AppColors.accent,
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "community",
                Icons.add_circle_outline_rounded,
                "New Community",
                AppColors.accent,
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "appearance",
                Icons.palette_outlined,
                "Appearance",
                AppColors.gold,
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "account",
                Icons.manage_accounts_outlined,
                "Account",
                AppColors.primaryGreen,
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "link_device",
                Icons.devices_other_outlined,
                "Link Device",
                AppColors.accent,
                isDark: isDark,
              ),
              const PopupMenuDivider(),
              _menuItem(
                "logout",
                Icons.logout,
                "Logout",
                AppColors.error,
                textColor: AppColors.error,
                isDark: isDark,
              ),
            ],
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceCard : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(13),
                border: isDark ? null : Border.all(color: Colors.grey.shade300),
              ),
              child: Icon(
                Icons.menu_rounded,
                color: isDark ? Colors.white : Colors.black87,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label,
    Color iconColor, {
    Color textColor = Colors.white,
    required bool isDark,
  }) {
    return PopupMenuItem(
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
            style: TextStyle(color: isDark ? textColor : Colors.black87),
          ),
        ],
      ),
    );
  }

  String _getFollowingLabel() {
    switch (_followingFilter) {
      case FollowingFilter.community:
        return "Community";
      case FollowingFilter.favourites:
        return "Favourites";
      case FollowingFilter.all:
        return "Following";
    }
  }

  Widget _buildTabRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _followingDropdown(
            child: _tabText(
              0,
              _getFollowingLabel(),
              isDropdown: true,
              trailing: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _tabIndex == 0 ? AppColors.accent : Colors.grey,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 28),
          _tabText(1, _tabLabels[1]),
        ],
      ),
    );
  }

  double _measureTextWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  Widget _tabText(
    int index,
    String label, {
    Widget? trailing,
    bool isDropdown = false,
  }) {
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
    final selected = _tabIndex == index;
    final textStyle = TextStyle(
      fontSize: selected ? 16 : 15,
      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
    );

    final underlineWidth = _measureTextWidth(label, textStyle);

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: textStyle.copyWith(
                color: selected
                    ? (isDark ? Colors.white : Colors.black87)
                    : (isDark ? Colors.grey : Colors.grey.shade600),
              ),
              child: Text(label),
            ),
            if (trailing != null) trailing,
          ],
        ),
        const SizedBox(height: 5),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 3,
          width: selected ? underlineWidth : 0,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );

    // If it's a dropdown and already selected, we don't want the GestureDetector
    // to intercept the tap because we want the PopupMenuButton (parent) to handle it.
    if (isDropdown && selected) {
      return content;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _tabIndex = index;
          _isNavVisible = true;
        });
        _tabController.animateTo(index);
      },
      child: content,
    );
  }

  Widget _followingDropdown({required Widget child}) {
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
    return PopupMenuButton<FollowingFilter>(
      color: isDark ? AppColors.surfaceMenu : Colors.white,
      elevation: 12,
      tooltip: '',
      offset: const Offset(0, 28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade300),
      ),
      onSelected: (filter) {
        setState(() {
          _followingFilter = filter;
          _tabIndex = 0;
        });
        _tabController.animateTo(0);
      },
      itemBuilder: (context) => [
        _filterItem(
          FollowingFilter.all,
          Icons.dynamic_feed_rounded,
          "Following",
          isDark,
        ),
        _filterItem(
          FollowingFilter.community,
          Icons.groups_2_rounded,
          "Community",
          isDark,
        ),
        _filterItem(
          FollowingFilter.favourites,
          Icons.star_rounded,
          "Favourites",
          isDark,
        ),
      ],
      child: child,
    );
  }

  PopupMenuItem<FollowingFilter> _filterItem(
    FollowingFilter filter,
    IconData icon,
    String label,
    bool isDark,
  ) {
    final selected = _followingFilter == filter;
    return PopupMenuItem(
      value: filter,
      child: Row(
        children: [
          Icon(
            icon,
            color: selected
                ? AppColors.accent
                : (isDark ? Colors.white70 : Colors.grey.shade700),
            size: 18,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: selected
                  ? AppColors.accent
                  : (isDark ? Colors.white : Colors.black87),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowingArea() {
    return IndexedStack(
      index: _followingFilter.index,
      children: [
        FollowingTab(key: followingKey, tabController: _tabController),
        const Communitytab(),
        FavoritesTab(
          key: ValueKey(_followingFilter),
          tabController: _tabController,
        ),
      ],
    );
  }

  Widget topIcon(IconData icon, {bool showDot = false, required bool isDark}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceCard : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(13),
            border: isDark ? null : Border.all(color: Colors.grey.shade300),
          ),
          child: Icon(
            icon,
            color: isDark ? Colors.white : Colors.black87,
            size: 20,
          ),
        ),
        if (showDot)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              height: 10,
              width: 10,
              decoration: BoxDecoration(
                color: AppColors.error,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.black : Colors.white,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void showComingSoon() {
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
        margin: const EdgeInsets.only(top: 20, left: 16, right: 16),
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
}

class _NotchedDock extends StatelessWidget {
  final int currentIndex;
  final bool isCreator;
  final ValueChanged<int> onTap;

  const _NotchedDock({
    required this.currentIndex,
    required this.isCreator,
    required this.onTap,
  });

  static const List<IconData> _items = [
    Icons.home_rounded,
    Icons.play_circle_fill_rounded,
    Icons.update,
    Icons.person_rounded,
  ];

  static const _realIndexes = [0, 1, 3, 4];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;
      final double systemBottomPadding = MediaQuery.of(context).padding.bottom;
      final bool hasNotch = systemBottomPadding > 0;

      return Padding(
        padding: EdgeInsets.only(
          left: 10,
          right: 10,
          bottom: hasNotch ? systemBottomPadding : 12,
        ),
        child: SizedBox(
          height: 62,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Using ClipRRect or ClipPath to ensure BackdropFilter is contained
              ClipPath(
                clipper: isCreator ? _DockNotchClipper() : null,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      height: 62,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.55)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: isDark ? Colors.white10 : Colors.grey.shade300,
                        ),
                        boxShadow: isDark
                            ? []
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          if (isCreator) ...[
                            _dockIcon(Icons.dashboard_rounded, 0, isDark),
                            _dockIcon(Icons.groups_2_rounded, 1, isDark),
                            const SizedBox(width: 56),
                            _dockIcon(Icons.update, 3, isDark),
                            _dockIcon(Icons.person_rounded, 4, isDark),
                          ] else ...[
                            _dockIcon(_items[0], _realIndexes[0], isDark),
                            _dockIcon(_items[1], _realIndexes[1], isDark),
                            _dockIcon(_items[2], _realIndexes[2], isDark),
                            _dockIcon(_items[3], _realIndexes[3], isDark),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (isCreator)
                Positioned(
                  top: -12, // Adjusted to match the new 62 height container
                  child: GestureDetector(
                    onTap: () => onTap(2),
                    child: Container(
                      width: 55,
                      height: 55,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [AppColors.primaryGreen, AppColors.accent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: isDark ? Colors.black : Colors.white,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryGreen.withValues(
                              alpha: 0.5,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        color: isDark ? Colors.black : Colors.white,
                        size: currentIndex == 2 ? 35 : 30,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _dockIcon(IconData icon, int index, bool isDark) {
    final selected = currentIndex == index;

    return GestureDetector(
      onTap: () => onTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          color: selected
              ? AppColors.accent
              : (isDark ? Colors.grey : Colors.grey.shade600),
          size: 24,
        ),
      ),
    );
  }
}

class _DockNotchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    const radius = 28.0;
    final notchCenter = size.width / 2;
    const notchRadius = 34.0;

    path.moveTo(radius, 0);
    path.lineTo(notchCenter - notchRadius - 8, 0);
    path.arcToPoint(
      Offset(notchCenter + notchRadius + 8, 0),
      radius: const Radius.circular(notchRadius + 8),
      clockwise: false,
    );
    path.lineTo(size.width - radius, 0);
    path.arcToPoint(
      Offset(size.width, radius),
      radius: const Radius.circular(radius),
    );
    path.lineTo(size.width, size.height - radius);
    path.arcToPoint(
      Offset(size.width - radius, size.height),
      radius: const Radius.circular(radius),
    );
    path.lineTo(radius, size.height);
    path.arcToPoint(
      Offset(0, size.height - radius),
      radius: const Radius.circular(radius),
    );
    path.lineTo(0, radius);
    path.arcToPoint(Offset(radius, 0), radius: const Radius.circular(radius));
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

class _CreatorCommunityView extends StatelessWidget {
  const _CreatorCommunityView();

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
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceCard,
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
                      Text(
                        'Communities',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'New Community',
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const CreateCommunitySheet(),
                          );
                        },
                        icon: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: AppColors.accent,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Expanded(child: Communitytab(fabBottom: 100)),
              ],
            ),
          ),
        ],
      );
    });
  }
}
