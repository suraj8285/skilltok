import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/services/video_cache_service.dart';
import '../../core/controllers/like_controller.dart';
import '../../core/controllers/auth_controller.dart';
import '../../api_Constant/api_Constant.dart';
import '../widgets/comments_sheet.dart';
import '../../widgets/tagged_users_sheet.dart';
import 'profile_screen.dart';
import '../../core/controllers/theme_controller.dart';

class VideoReelScreen extends StatefulWidget {
  final List<Map<String, dynamic>> videos;
  final int initialIndex;
  final bool isFollowingFeed;

  const VideoReelScreen({
    super.key,
    required this.videos,
    required this.initialIndex,
    this.isFollowingFeed = false,
  });

  @override
  State<VideoReelScreen> createState() => _VideoReelScreenState();
}

class _VideoReelScreenState extends State<VideoReelScreen> {
  late PageController _pageController;
  List<Map<String, dynamic>> _videos = [];
  int _currentIndex = 0;
  bool _muted = false;
  Timer? _preloadTimer;
  final Set<String> _viewedVideoIds = {};

  static const _accent = Color(0xff00E5A0);

  @override
  void initState() {
    super.initState();
    HttpOverrides.global = _MyHttpOverrides();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _videos = List<Map<String, dynamic>>.from(
      widget.videos.map((v) {
        final map = Map<String, dynamic>.from(v);
        if (widget.isFollowingFeed) {
          map['is_following'] = true;
          map['_isFollowing'] = true;
        }
        return map;
      }),
    );

    // Initialize LikeController counts
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (int i = 0; i < _videos.length; i++) {
        final videoId = (_videos[i]['id'] ?? _videos[i]['_id'] ?? '')
            .toString();
        if (videoId.isNotEmpty) {
          final likeCtrl = Get.find<LikeController>();
          final rawLikes =
              _videos[i]['likes_count'] ??
              _videos[i]['like_count'] ??
              _videos[i]['likesCount'] ??
              _videos[i]['likes'] ??
              0;
          final int initialCount = (rawLikes is int)
              ? rawLikes
              : int.tryParse(rawLikes.toString()) ?? 0;
          final rawComments =
              _videos[i]['comment_count'] ?? _videos[i]['comments'] ?? 0;
          final int initialCCount = (rawComments is int)
              ? rawComments
              : int.tryParse(rawComments.toString()) ?? 0;
          likeCtrl.setInitialData(
            videoId,
            _videos[i]['is_liked'] == true || _videos[i]['_isLiked'] == true,
            initialCount,
            initialCCount,
          );
        }
      }
    });

    _initVideo(_currentIndex);
    if (_currentIndex + 1 < _videos.length) _initVideo(_currentIndex + 1);
    if (_currentIndex - 1 >= 0) _initVideo(_currentIndex - 1);
    _recordView(_currentIndex);

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _recordView(int index) {
    if (index < 0 || index >= _videos.length) return;
    final video = _videos[index];
    final videoId = (video['id'] ?? video['_id'] ?? video['videoId'] ?? '')
        .toString()
        .trim();
    if (videoId.isEmpty || _viewedVideoIds.contains(videoId)) return;

    _viewedVideoIds.add(videoId);

    Future.microtask(() async {
      try {
        final token = await _getToken();
        final headers = <String, String>{'Content-Type': 'application/json'};
        if (token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
        final res = await http.post(
          Uri.parse(ApiConstants.recordView(videoId)),
          headers: headers,
        );
        if (res.statusCode == 200) {
          debugPrint(
            '👁️ [VideoReelScreen] Video $videoId view recorded successfully',
          );
          final currentViews = video['view_count'] ?? video['viewCount'] ?? 0;
          if (currentViews is num) {
            video['view_count'] = currentViews.toInt() + 1;
          }
        }
      } catch (e) {
        debugPrint('⚠️ [VideoReelScreen View Error] $e');
      }
    });
  }

  Future<String> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') ?? '';
  }

  Future<void> _fetchFollowStatus(String creatorId, int index) async {
    try {
      final token = await _getToken();
      if (token.isEmpty) return;

      final myId = Get.find<AuthController>().userId.value;
      if (creatorId == myId) {
        if (mounted && index < _videos.length) {
          setState(() {
            _videos[index]['is_following'] = true;
            _videos[index]['_isFollowing'] = true;
          });
        }
        return;
      }

      final res = await http.get(
        Uri.parse(ApiConstants.followStatus(creatorId)),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (mounted && index < _videos.length) {
          setState(() {
            _videos[index]['is_following'] = data['following'] == true;
            _videos[index]['_isFollowing'] = data['following'] == true;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _initVideo(int index) async {
    if (index < 0 || index >= _videos.length) return;

    final creatorId =
        (_videos[index]['user_id'] ??
                _videos[index]['userId'] ??
                _videos[index]['creator_id'] ??
                _videos[index]['creatorId'] ??
                '')
            .toString();
    if (creatorId.isNotEmpty) {
      _fetchFollowStatus(creatorId, index);
    }

    if (_videos[index]['_ctrl'] != null) return;

    final video = _videos[index];
    final mediaType =
        (video['media_type'] ?? video['mediaType'] ?? video['type'] ?? '')
            .toString()
            .toLowerCase();
    final url = (video['video_url'] ?? video['videoUrl'] ?? '')
        .toString()
        .trim();

    if (mediaType == 'image' ||
        mediaType == 'photo' ||
        url.isEmpty ||
        !VideoCacheService().isVideoUrl(url)) {
      debugPrint(
        '📷 Index $index is an image/photo post ($url), skipping VideoPlayer initialization',
      );
      return;
    }

    final cachedFile = await VideoCacheService().getCachedFile(url);

    if (!mounted || index < _currentIndex - 1 || index > _currentIndex + 1) {
      debugPrint(
        '[_initVideo] Index $index is no longer in sliding window, aborting initialization',
      );
      return;
    }

    final VideoPlayerController ctrl;

    if (cachedFile != null) {
      debugPrint('[VideoReelScreen] Initializing from CACHE for index $index');
      ctrl = VideoPlayerController.file(cachedFile);
    } else {
      debugPrint(
        '[VideoReelScreen] Initializing from NETWORK for index $index',
      );
      ctrl = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Accept': '*/*'},
      );

      if (index != _currentIndex) {
        Future.delayed(const Duration(milliseconds: 8000), () {
          if (mounted) VideoCacheService().cacheVideo(url);
        });
      }
    }

    _videos[index]['_ctrl'] = ctrl;

    try {
      await ctrl.initialize();
      if (!mounted) {
        if (_videos[index]['_ctrl'] == ctrl) {
          _videos[index]['_ctrl'] = null;
          ctrl.dispose();
        }
        return;
      }

      if (index < _currentIndex - 1 || index > _currentIndex + 1) {
        debugPrint(
          '[_initVideo] Index $index scrolled past during initialization, disposing controller',
        );
        if (_videos[index]['_ctrl'] == ctrl) {
          _videos[index]['_ctrl'] = null;
          ctrl.dispose();
        }
        VideoCacheService().cacheVideo(url);
        return;
      }

      if (_videos[index]['_ctrl'] != ctrl) {
        return;
      }
      await ctrl.setLooping(true);
      await ctrl.setVolume(_muted ? 0 : 1);
      if (index == _currentIndex) {
        await ctrl.play();
        _recordView(index);
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[$index] Init failed: $e');
      if (_videos[index]['_ctrl'] == ctrl) {
        _videos[index]['_ctrl'] = null;
        try {
          ctrl.dispose();
        } catch (_) {}
      }
      if (cachedFile != null) {
        try {
          if (await cachedFile.exists()) {
            await cachedFile.delete();
            debugPrint('Deleted corrupted cache file: ${cachedFile.path}');
          }
        } catch (_) {}
        if (mounted &&
            index >= _currentIndex - 1 &&
            index <= _currentIndex + 1) {
          _initVideoFromNetwork(index, url);
        }
      }
    }
  }

  Future<void> _initVideoFromNetwork(int index, String url) async {
    if (index < 0 || index >= _videos.length) return;
    if (_videos[index]['_ctrl'] != null) return;

    final ctrl = VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Accept': '*/*'},
    );
    _videos[index]['_ctrl'] = ctrl;

    try {
      await ctrl.initialize();
      if (!mounted || _videos[index]['_ctrl'] != ctrl) {
        if (_videos[index]['_ctrl'] == ctrl) {
          _videos[index]['_ctrl'] = null;
          ctrl.dispose();
        }
        return;
      }
      await ctrl.setLooping(true);
      await ctrl.setVolume(_muted ? 0 : 1);
      if (index == _currentIndex) {
        await ctrl.play();
        _recordView(index);
      }
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[$index] Network init failed: $e');
      if (_videos[index]['_ctrl'] == ctrl) {
        _videos[index]['_ctrl'] = null;
        try {
          ctrl.dispose();
        } catch (_) {}
      }
    }
  }

  void _onPageChanged(int index) {
    (_videos[_currentIndex]['_ctrl'] as VideoPlayerController?)?.pause();
    setState(() => _currentIndex = index);

    final ctrl = _videos[index]['_ctrl'] as VideoPlayerController?;
    if (ctrl != null && ctrl.value.isInitialized) {
      ctrl.seekTo(Duration.zero);
      ctrl.setVolume(_muted ? 0 : 1);
      ctrl.play();
    } else {
      _initVideo(index);
    }
    _recordView(index);

    _preloadTimer?.cancel();
    _preloadTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && _currentIndex == index) {
        if (index + 1 < _videos.length) _initVideo(index + 1);
        if (index - 1 >= 0) _initVideo(index - 1);
      }
    });

    for (int i = 0; i < _videos.length; i++) {
      if (i < index - 1 || i > index + 1) {
        final farCtrl = _videos[i]['_ctrl'] as VideoPlayerController?;
        if (farCtrl != null) {
          _videos[i]['_ctrl'] = null;
          farCtrl.dispose();
          debugPrint('Disposed video controller at index $i to free memory');

          final video = _videos[i];
          final url =
              (video['video_url'] ?? video['videoUrl'] ?? video['video'] ?? '')
                  .toString()
                  .trim();
          if (url.isNotEmpty) {
            VideoCacheService().cacheVideo(url);
          }
        }
      }
    }
  }

  Future<void> _toggleFollow(int index) async {
    if (!Get.find<AuthController>().isLoggedIn) {
      Get.snackbar(
        'Auth Required',
        'Please login to follow creators',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.black54,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
      return;
    }
    final video = _videos[index];
    final creatorId =
        (video['user_id'] ??
                video['userId'] ??
                video['creator_id'] ??
                video['creatorId'] ??
                '')
            .toString();
    if (creatorId.isEmpty) return;
    final token = await _getToken();
    if (token.isEmpty) return;

    final isFollowing =
        video['is_following'] == true || video['_isFollowing'] == true;

    void updateFollowStatus(bool status) {
      setState(() {
        for (var v in _videos) {
          final cid =
              (v['user_id'] ??
                      v['userId'] ??
                      v['creator_id'] ??
                      v['creatorId'] ??
                      '')
                  .toString();
          if (cid == creatorId) {
            v['is_following'] = status;
            v['_isFollowing'] = status;
          }
        }
      });
    }

    updateFollowStatus(!isFollowing);

    try {
      final res = await http.post(
        Uri.parse(ApiConstants.follow(creatorId)),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode != 200 && res.statusCode != 201) {
        if (!mounted) return;
        updateFollowStatus(isFollowing);
      }
    } catch (_) {
      if (!mounted) return;
      updateFollowStatus(isFollowing);
    }
  }

  void _openComments(int index) {
    final video = _videos[index];
    final videoId = (video['id'] ?? video['_id'] ?? '').toString();
    if (videoId.isEmpty) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(videoId: videoId),
    );
  }

  void _openUserProfile(int index) {
    if (index < 0 || index >= _videos.length) return;
    final video = _videos[index];
    final creatorId =
        (video['user_id'] ??
                video['userId'] ??
                video['creator_id'] ??
                video['creatorId'] ??
                '')
            .toString();
    if (creatorId.isEmpty) return;

    final ctrl = video['_ctrl'] as VideoPlayerController?;
    ctrl?.pause();

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: creatorId)),
    );
  }

  void _toggleMute() {
    setState(() {
      _muted = !_muted;
      final ctrl = _videos[_currentIndex]['_ctrl'] as VideoPlayerController?;
      ctrl?.setVolume(_muted ? 0 : 1);
    });
  }

  void _togglePlayPause() {
    final ctrl = _videos[_currentIndex]['_ctrl'] as VideoPlayerController?;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    setState(() {
      ctrl.value.isPlaying ? ctrl.pause() : ctrl.play();
    });
  }

  @override
  void dispose() {
    _preloadTimer?.cancel();
    for (final v in _videos) {
      final ctrl = v['_ctrl'] as VideoPlayerController?;
      if (ctrl != null) {
        v['_ctrl'] = null;
        ctrl.dispose();
      }
    }
    _pageController.dispose();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      if (_videos.isEmpty) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          body: Center(
            child: Text(
              'No videos yet',
              style: TextStyle(
                color: isDark ? Colors.white54 : Colors.grey.shade600,
                fontSize: 16,
              ),
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _videos.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) =>
                  RepaintBoundary(child: _buildReelPage(index)),
            ),

            // ── TOP HEADER (Instagram Style) ──────────────────────────
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 8,
                  bottom: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.6, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.black.withValues(alpha: 0.4),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Text(
                        'Posts',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildReelPage(int index) {
    final video = _videos[index];
    final ctrl = video['_ctrl'] as VideoPlayerController?;
    final videoId = (video['id'] ?? video['_id'] ?? '').toString();
    final title = (video['title'] ?? '').toString();
    final username = (video['username'] ?? video['channel_name'] ?? 'unknown')
        .toString();
    final avatar = (video['avatar_url'] ?? video['avatarUrl'] ?? '').toString();
    final description = (video['description'] ?? '').toString();
    final category =
        (video['category'] ??
                video['interestName'] ??
                video['interest_name'] ??
                '')
            .toString();
    final location = (video['location'] ?? '').toString().trim();
    final taggedUsers = parseTaggedUsers(
      video['tagged_users'] ?? video['taggedUsers'],
    );
    final isFollowing =
        video['is_following'] == true || video['_isFollowing'] == true;

    final isInitialized = ctrl != null && ctrl.value.isInitialized;

    return GestureDetector(
      onTap: _togglePlayPause,
      onDoubleTap: () {
        if (!Get.find<AuthController>().isLoggedIn) {
          Get.snackbar(
            'Auth Required',
            'Please login to like videos',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.black54,
            colorText: Colors.white,
            duration: const Duration(seconds: 2),
          );
          return;
        }
        final likeCtrl = Get.find<LikeController>();
        if (!likeCtrl.isLiked(videoId)) {
          likeCtrl.toggleLike(videoId);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ctrl != null)
            _ReelVideoView(controller: ctrl, thumbnail: _buildThumbnail(video))
          else
            _buildThumbnail(video),

          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const [0.0, 0.35],
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── RIGHT ACTIONS ─────────────────────────────────────────
          Positioned(
            right: 12,
            bottom: 100,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AvatarWithFollow(
                  avatarUrl: avatar,
                  isFollowing: isFollowing,
                  accent: _accent,
                  onTap: () => _toggleFollow(index),
                  onAvatarTap: () => _openUserProfile(index),
                  isMe:
                      (video['user_id'] ??
                                  video['userId'] ??
                                  video['creator_id'] ??
                                  video['creatorId'] ??
                                  '')
                              .toString() ==
                          Get.find<AuthController>().userId.value ||
                      username == Get.find<AuthController>().username.value,
                ),
                const SizedBox(height: 24),
                Obx(() {
                  final likeCtrl = Get.find<LikeController>();
                  final isLiked = likeCtrl.isLiked(videoId);
                  final likes = _formatCount(likeCtrl.likeCount(videoId));
                  return _SideAction(
                    icon: isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    label: likes,
                    color: isLiked ? const Color(0xffFF3B6B) : Colors.white,
                    onTap: () {
                      if (Get.find<AuthController>().isLoggedIn) {
                        likeCtrl.toggleLike(videoId);
                      } else {
                        Get.snackbar(
                          'Auth Required',
                          'Please login to like videos',
                          snackPosition: SnackPosition.BOTTOM,
                          backgroundColor: Colors.black54,
                          colorText: Colors.white,
                          duration: const Duration(seconds: 2),
                        );
                      }
                    },
                  );
                }),
                const SizedBox(height: 20),
                Obx(() {
                  final likeCtrl = Get.find<LikeController>();
                  final cCount = _formatCount(likeCtrl.commentCount(videoId));
                  return _SideAction(
                    icon: Icons.mode_comment_outlined,
                    label: cCount,
                    color: Colors.white,
                    onTap: () => _openComments(index),
                  );
                }),
                const SizedBox(height: 20),
                _SideAction(
                  icon: Icons.reply_rounded,
                  label: '',
                  color: Colors.white,
                  onTap: () {
                    final videoId = (video['id'] ?? video['_id'] ?? '')
                        .toString();
                    final creator =
                        (video['username'] ??
                                video['channel_name'] ??
                                'unknown')
                            .toString();
                    if (videoId.isNotEmpty) {
                      final shareUrl = ApiConstants.shareVideoUrl(videoId);
                      Share.share(
                        'Check out this amazing video by @$creator on Skilltok! \n$shareUrl',
                      );
                    }
                  },
                ),
                if (ctrl != null) ...[
                  const SizedBox(height: 20),
                  _SideAction(
                    icon: _muted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    label: '',
                    color: Colors.white,
                    onTap: _toggleMute,
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),

          // ── BOTTOM INFO ────────────────────────────────────
          Positioned(
            left: 16,
            right: 84,
            bottom: 40,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => _openUserProfile(index),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          username.isNotEmpty ? '@$username' : '@unknown',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 8),
                            ],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: const Color(0xffE8A93A),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (location.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xffFF4C6A),
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          location,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 6),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (taggedUsers.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  GestureDetector(
                    onTap: () => showTaggedUsersSheet(context, taggedUsers),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.person_pin_rounded,
                            color: Color(0xff00F5A0),
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            taggedUsers.length == 1
                                ? '@${taggedUsers.first['username']}'
                                : '${taggedUsers.length} tagged',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (category.isNotEmpty && category != 'General') ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.interests_rounded,
                          color: Color(0xff00F5A0),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (title.isNotEmpty || description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _ExpandableCaption(
                    text: description.isNotEmpty
                        ? description
                        : (title != 'Untitled' ? title : ''),
                  ),
                ],
              ],
            ),
          ),

          // ── PROGRESS BAR (bottom edge) ─────────────────────
          if (isInitialized)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 2.5,
                  child: VideoProgressIndicator(
                    ctrl,
                    allowScrubbing: true,
                    padding: EdgeInsets.zero,
                    colors: const VideoProgressColors(
                      playedColor: _accent,
                      bufferedColor: Colors.white24,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildThumbnail(Map<String, dynamic> video) {
    final img =
        (video['thumbnail_url'] ??
                video['thumbnailUrl'] ??
                video['thumbnail'] ??
                video['image_url'] ??
                video['imageUrl'] ??
                video['image'] ??
                video['video_url'] ??
                video['videoUrl'] ??
                '')
            .toString();
    if (img.isEmpty) return Container(color: Colors.black);
    return Image.network(
      img,
      cacheWidth: 720,
      cacheHeight: 1280,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Container(color: Colors.black),
    );
  }

  String _formatCount(dynamic n) {
    final v = (n is int) ? n : int.tryParse(n.toString()) ?? 0;
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toString();
  }
}

// ─── REEL VIDEO PLAYER VIEW ──────────────────────────────────
class _ReelVideoView extends StatefulWidget {
  final VideoPlayerController controller;
  final Widget thumbnail;
  const _ReelVideoView({required this.controller, required this.thumbnail});

  @override
  State<_ReelVideoView> createState() => _ReelVideoViewState();
}

class _ReelVideoViewState extends State<_ReelVideoView> {
  late VoidCallback _listener;
  bool _isBuffering = false;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _isBuffering = widget.controller.value.isBuffering;
    _isPlaying = widget.controller.value.isPlaying;
    _listener = () {
      if (!mounted) return;
      final newBuffering = widget.controller.value.isBuffering;
      final newPlaying = widget.controller.value.isPlaying;
      if (newBuffering != _isBuffering || newPlaying != _isPlaying) {
        setState(() {
          _isBuffering = newBuffering;
          _isPlaying = newPlaying;
        });
      }
    };
    widget.controller.addListener(_listener);
  }

  @override
  void didUpdateWidget(covariant _ReelVideoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_listener);
      _isBuffering = widget.controller.value.isBuffering;
      _isPlaying = widget.controller.value.isPlaying;
      widget.controller.addListener(_listener);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final isInitialized = ctrl.value.isInitialized;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (isInitialized)
          FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: ctrl.value.size.width,
              height: ctrl.value.size.height,
              child: VideoPlayer(ctrl),
            ),
          )
        else
          widget.thumbnail,

        if (isInitialized && _isBuffering)
          const Center(
            child: CircularProgressIndicator(
              color: Color(0xff00E5A0),
              strokeWidth: 2.5,
            ),
          ),

        if (isInitialized && !_isPlaying && !_isBuffering)
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 54,
              ),
            ),
          ),
      ],
    );
  }
}

// ─── AVATAR WITH FOLLOW (+) BADGE ────────────────────────────

class _AvatarWithFollow extends StatelessWidget {
  final String avatarUrl;
  final bool isFollowing;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onAvatarTap;
  final bool isMe;
  const _AvatarWithFollow({
    required this.avatarUrl,
    required this.isFollowing,
    required this.accent,
    required this.onTap,
    this.onAvatarTap,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 60,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            onTap: onAvatarTap ?? onTap,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
                image: avatarUrl.isNotEmpty
                    ? DecorationImage(
                        image: NetworkImage(avatarUrl),
                        fit: BoxFit.cover,
                      )
                    : null,
                color: Colors.grey[900],
              ),
              child: avatarUrl.isEmpty
                  ? const Icon(Icons.person, color: Colors.white, size: 24)
                  : null,
            ),
          ),
          if (!isMe)
            Positioned(
              bottom: 4,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isFollowing
                        ? Colors.white.withValues(alpha: 0.2)
                        : accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black, width: 2),
                  ),
                  child: Icon(
                    isFollowing ? Icons.check_rounded : Icons.add_rounded,
                    color: isFollowing ? Colors.white : Colors.black,
                    size: 13,
                    weight: 900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── SIDE ACTION BUTTON ──────────────────────────────────────

class _SideAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? overlayCorner;
  const _SideAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.overlayCorner,
  });

  @override
  Widget build(BuildContext context) {
    Widget iconWidget = Icon(
      icon,
      color: color,
      size: 30,
      shadows: [
        Shadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10),
      ],
    );
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 48,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                iconWidget,
                if (overlayCorner != null)
                  Positioned(
                    right: -4,
                    top: -2,
                    child: Text(
                      overlayCorner!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                      ),
                    ),
                  ),
              ],
            ),
            if (label.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── EXPANDABLE CAPTION ("Show more") ────────────────────────

class _ExpandableCaption extends StatefulWidget {
  final String text;
  const _ExpandableCaption({required this.text});

  @override
  State<_ExpandableCaption> createState() => _ExpandableCaptionState();
}

class _ExpandableCaptionState extends State<_ExpandableCaption> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final style = const TextStyle(
      color: Colors.white,
      fontSize: 14.5,
      height: 1.4,
      fontWeight: FontWeight.w400,
      shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final span = TextSpan(text: widget.text, style: style);
        final tp = TextPainter(
          text: span,
          textDirection: TextDirection.ltr,
          maxLines: 2,
        )..layout(maxWidth: constraints.maxWidth);
        final isOverflowing = tp.didExceedMaxLines;

        if (!isOverflowing || _expanded) {
          return GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Text(widget.text, style: style),
          );
        }

        return GestureDetector(
          onTap: () => setState(() => _expanded = true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.text,
                style: style,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                'Show more',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}
