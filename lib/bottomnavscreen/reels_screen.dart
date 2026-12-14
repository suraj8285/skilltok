import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:get/get.dart';
import 'dart:convert';
import '../core/services/video_cache_service.dart';
import '../../api_Constant/api_Constant.dart';
import '../../core/controllers/like_controller.dart';
import '../../core/controllers/auth_controller.dart';
import '../screens/widgets/comments_sheet.dart';
import '../screens/mainapp/profile_screen.dart';
import '../widgets/tagged_users_sheet.dart';
import '../../core/constants/app_colors.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/controllers/theme_controller.dart';

class ReelsScreen extends StatefulWidget {
  final bool isActive;
  const ReelsScreen({super.key, required this.isActive});

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  List<Map<String, dynamic>> _videos = [];
  bool _loading = true;
  String _error = '';
  int _currentIndex = 0;
  bool _muted = false;
  Timer? _preloadTimer;
  final Set<String> _viewedVideoIds = {};

  // Pagination states
  int _page = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  static const _accent = AppColors.primaryGreen;

  Worker? _interestsWorker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadFeed();

    if (Get.isRegistered<AuthController>()) {
      final authCtrl = Get.find<AuthController>();
      _interestsWorker = ever(authCtrl.userInterests, (_) {
        if (mounted) {
          debugPrint('🔄 [ReelsScreen] Interests updated, reloading feed...');
          _loadFeed(refresh: true);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pauseCurrent();
    } else if (state == AppLifecycleState.resumed) {
      if (widget.isActive) {
        _playCurrent();
      }
    }
  }

  @override
  void didUpdateWidget(covariant ReelsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive) {
      _pauseCurrent();
    } else {
      _playCurrent();
    }
  }

  void _pauseCurrent() {
    if (_currentIndex < _videos.length) {
      (_videos[_currentIndex]['_ctrl'] as VideoPlayerController?)?.pause();
    }
  }

  void _playCurrent() {
    if (_currentIndex < _videos.length) {
      final ctrl = _videos[_currentIndex]['_ctrl'] as VideoPlayerController?;
      if (ctrl != null && ctrl.value.isInitialized) {
        ctrl.play();
        _recordView(_currentIndex);
      } else {
        _initVideo(_currentIndex);
      }
    }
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
            '👁️ [ReelsScreen] Video $videoId view recorded successfully',
          );
          final currentViews = video['view_count'] ?? video['viewCount'] ?? 0;
          if (currentViews is num) {
            video['view_count'] = currentViews.toInt() + 1;
          }
        }
      } catch (e) {
        debugPrint('⚠️ [ReelsScreen View Error] $e');
      }
    });
  }

  Future<String> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') ?? '';
  }

  Future<void> _loadFeed({bool refresh = true}) async {
    if (!mounted) return;

    if (refresh) {
      _preloadTimer?.cancel();
      for (final v in _videos) {
        final ctrl = v['_ctrl'] as VideoPlayerController?;
        if (ctrl != null) {
          v['_ctrl'] = null;
          try {
            ctrl.pause();
            ctrl.dispose();
          } catch (_) {}
        }
      }
      _viewedVideoIds.clear();
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      setState(() {
        _videos = [];
        _currentIndex = 0;
        _loading = true;
        _error = '';
        _page = 1;
        _hasMore = true;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() => _isLoadingMore = true);
    }

    try {
      final token = await _getToken();
      final response = await http.get(
        Uri.parse("${ApiConstants.videoFeed}?page=$_page&limit=10"),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint('Reels API Response Page $_page: ${response.body}');

        final List<dynamic> raw =
            (data['videos'] ??
                data['data']?['videos'] ??
                data['data'] ??
                (data is List ? data : [])) as List<dynamic>;

        final newVideos = raw
            .map((v) => Map<String, dynamic>.from(v as Map))
            .where((v) {
              final mediaType =
                  (v['media_type'] ?? v['mediaType'] ?? v['type'] ?? '')
                      .toString()
                      .toLowerCase()
                      .trim();
              final url = (v['video_url'] ?? v['videoUrl'] ?? '')
                  .toString()
                  .trim();
              return mediaType != 'image' &&
                  mediaType != 'photo' &&
                  url.isNotEmpty;
            })
            .toList();

        // Check pagination if available
        final pagination = data['pagination'];
        if (pagination != null) {
          final totalPages = (pagination['totalPages'] ?? 1) as int;
          final currentPage = (pagination['page'] ?? _page) as int;
          _hasMore = currentPage < totalPages;
        } else {
          _hasMore = newVideos.length >= 10;
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          for (int i = 0; i < newVideos.length; i++) {
            final videoId = (newVideos[i]['id'] ?? newVideos[i]['_id'] ?? '')
                .toString();
            if (videoId.isNotEmpty && token.isNotEmpty) {
              final likeCtrl = Get.find<LikeController>();
              final rawLikes =
                  newVideos[i]['likes_count'] ??
                  newVideos[i]['like_count'] ??
                  newVideos[i]['likesCount'] ??
                  newVideos[i]['likes'] ??
                  0;
              final int initialCount = (rawLikes is int)
                  ? rawLikes
                  : int.tryParse(rawLikes.toString()) ?? 0;
              final rawComments =
                  newVideos[i]['comment_count'] ??
                  newVideos[i]['comments'] ??
                  0;
              final int initialCCount = (rawComments is int)
                  ? rawComments
                  : int.tryParse(rawComments.toString()) ?? 0;
              likeCtrl.setInitialData(
                videoId,
                newVideos[i]['is_liked'] == true ||
                    newVideos[i]['_isLiked'] == true,
                initialCount,
                initialCCount,
              );
            }
          }
        });

        if (!mounted) return;
        setState(() {
          if (refresh) {
            _videos = newVideos;
          } else {
            _videos.addAll(newVideos);
          }
          _loading = false;
          _isLoadingMore = false;
          _page++;
        });

        if (refresh && _videos.isNotEmpty) {
          _initVideo(0);
          if (_videos.length > 1) _initVideo(1);
          if (widget.isActive) {
            _recordView(0);
          }

          Future.delayed(const Duration(milliseconds: 10000), () {
            if (!mounted) return;
            for (int i = 2; i < _videos.length && i < 6; i++) {
              final v = _videos[i];
              final u = (v['video_url'] ?? v['videoUrl'] ?? v['video'] ?? '')
                  .toString()
                  .trim();
              if (u.isNotEmpty) VideoCacheService().cacheVideo(u);
            }
          });
        }
      } else {
        if (!mounted) return;
        setState(() {
          if (refresh) _error = 'Failed to load feed (${response.statusCode})';
          _loading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (refresh) {
          final errorMsg = e.toString().toLowerCase();
          if (errorMsg.contains('socketexception') ||
              errorMsg.contains('network') ||
              errorMsg.contains('connection failed') ||
              errorMsg.contains('unreachable')) {
            _error = "Please check your internet connection";
          } else {
            _error = 'Network error: $e';
          }
        }
        _loading = false;
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _fetchFollowStatus(String creatorId, int index) async {
    try {
      final token = await _getToken();
      final res = await http.get(
        Uri.parse(ApiConstants.followStatus(creatorId)),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (mounted && index < _videos.length) {
          setState(
            () => _videos[index]['_isFollowing'] = data['following'] == true,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _initVideo(int index) async {
    if (index < 0 || index >= _videos.length) return;
    if (_videos[index]['_ctrl'] != null) return;

    final video = _videos[index];
    final creatorId =
        (video['user_id'] ??
                video['userId'] ??
                video['creator_id'] ??
                video['creatorId'] ??
                '')
            .toString();
    if (creatorId.isNotEmpty) {
      _fetchFollowStatus(creatorId, index);
    }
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
        '🛑 [_initVideo] Index $index is no longer in sliding window, aborting initialization',
      );
      return;
    }

    final VideoPlayerController ctrl;

    if (cachedFile != null) {
      debugPrint('⚡ [ReelsScreen] Initializing from CACHE for index $index');
      ctrl = VideoPlayerController.file(cachedFile);
    } else {
      debugPrint('🌐 [ReelsScreen] Initializing from NETWORK for index $index');
      ctrl = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Accept': '*/*'},
      );

      // Start caching in background immediately for network videos
      VideoCacheService().cacheVideo(url);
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
          '🧹 [_initVideo] Index $index scrolled past during initialization, disposing controller',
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
      if (index == _currentIndex && widget.isActive) {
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
      if (index == _currentIndex && widget.isActive) {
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
    if (ctrl != null && ctrl.value.isInitialized && widget.isActive) {
      ctrl.seekTo(Duration.zero);
      ctrl.setVolume(_muted ? 0 : 1);
      ctrl.play();
    } else {
      _initVideo(index);
    }
    _recordView(index);

    // Pagination: Load more when reaching near the end
    if (index >= _videos.length - 3 && !_isLoadingMore && _hasMore) {
      _loadFeed(refresh: false);
    }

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
          debugPrint('🧹 Disposed video controller at index $i to free memory');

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
    WidgetsBinding.instance.removeObserver(this);
    _interestsWorker?.dispose();
    _preloadTimer?.cancel();
    for (final v in _videos) {
      final ctrl = v['_ctrl'] as VideoPlayerController?;
      if (ctrl != null) {
        v['_ctrl'] = null;
        ctrl.dispose();
      }
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      if (_loading) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          body: Center(child: CircularProgressIndicator(color: _accent)),
        );
      }
      if (_error.isNotEmpty) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  color: isDark ? Colors.white38 : Colors.grey.shade400,
                  size: 56,
                ),
                const SizedBox(height: 14),
                Text(
                  _error,
                  style: TextStyle(
                    color: isDark ? Colors.white60 : Colors.grey.shade700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _loadFeed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      if (_videos.isEmpty) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.interests_outlined,
                  color: isDark ? Colors.white38 : Colors.grey.shade400,
                  size: 56,
                ),
                const SizedBox(height: 14),
                Text(
                  'No reels related to your interest',
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _loadFeed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('Refresh'),
                ),
              ],
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: _videos.length,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, index) =>
              RepaintBoundary(child: _buildReelPage(index)),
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
    final creatorId =
        (video['user_id'] ??
                video['userId'] ??
                video['creator_id'] ??
                video['creatorId'] ??
                '')
            .toString();
    final isFollowing =
        video['is_following'] == true || video['_isFollowing'] == true;

    return GestureDetector(
      onTap: _togglePlayPause,
      onDoubleTap: () {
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
                    end: Alignment.center,
                    colors: [
                      Colors.black.withValues(alpha: 0.65),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          Positioned(
            right: 10,
            bottom: 130,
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
                      creatorId ==
                      (Get.isRegistered<AuthController>()
                          ? Get.find<AuthController>().userId.value
                          : ''),
                ),
                const SizedBox(height: 22),
                Obx(() {
                  final likeCtrl = Get.find<LikeController>();
                  final isLiked = likeCtrl.isLiked(videoId);
                  final likes = _formatCount(likeCtrl.likeCount(videoId));
                  return _SideAction(
                    icon: isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    label: likes,
                    color: isLiked ? AppColors.danger : Colors.white,
                    onTap: () => likeCtrl.toggleLike(videoId),
                  );
                }),
                const SizedBox(height: 18),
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
                const SizedBox(height: 18),
                _SideAction(
                  icon: Icons.reply_outlined,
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
                        'Check out this amazing video by @$creator on Skilltok! 🚀\n$shareUrl',
                      );
                    }
                  },
                  flipHorizontally: true,
                ),
                const SizedBox(height: 18),
                _SideAction(
                  icon: _muted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  label: '',
                  color: Colors.white,
                  onTap: _toggleMute,
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),

          // ── BOTTOM INFO ────────────────────────────────────
          Positioned(
            left: 16,
            right: 80,
            bottom: 90,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => _openUserProfile(index),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          username.isNotEmpty ? username : 'unknown',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            shadows: [
                              Shadow(color: Colors.black45, blurRadius: 6),
                            ],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: Colors.white,
                          size: 12,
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
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.person_pin_rounded,
                            color: AppColors.primaryGreen,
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
                  const SizedBox(height: 8),
                  _ExpandableCaption(
                    text: description.isNotEmpty
                        ? description
                        : (title != 'Untitled' ? title : ''),
                  ),
                ],
              ],
            ),
          ),
          //
          //
          //
          // // ── PROGRESS BAR (bottom edge) ─────────────────────
          // if (isInitialized)
          //   Positioned(
          //     left: 0,
          //     right: 0,
          //     bottom: 2,
          //     child: SafeArea(
          //       top: false,
          //       child: SizedBox(
          //         height: 4,
          //         child: VideoProgressIndicator(
          //           ctrl!,
          //           allowScrubbing: true,
          //           padding: EdgeInsets.zero,
          //           colors: const VideoProgressColors(
          //             playedColor: _accent,
          //             bufferedColor: Colors.white38,
          //             backgroundColor: Colors.white12,
          //           ),
          //         ),
          //       ),
          //     ),
          //   ),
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
      fit: BoxFit.cover,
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
            fit: BoxFit.cover,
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
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 58,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            onTap: onAvatarTap ?? onTap,
            child: Container(
              width: 46,
              height: 46,
              padding: const EdgeInsets.all(2.2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent, AppColors.accent, Colors.white],
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black,
                ),
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey[800],
                  backgroundImage: avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
                  child: avatarUrl.isEmpty
                      ? const Icon(Icons.person, color: Colors.white, size: 20)
                      : null,
                ),
              ),
            ),
          ),
          if (!isMe)
            Positioned(
              bottom: 0,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    gradient: isFollowing
                        ? null
                        : LinearGradient(
                            colors: [accent, AppColors.accent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    color: isFollowing ? Colors.white24 : null,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black, width: 2),
                  ),
                  child: Icon(
                    isFollowing ? Icons.check_rounded : Icons.add_rounded,
                    color: isFollowing ? Colors.white : Colors.black,
                    size: 14,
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
  final bool flipHorizontally;
  final String? overlayCorner;
  const _SideAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.flipHorizontally = false,
  }) : overlayCorner = null;

  @override
  Widget build(BuildContext context) {
    Widget iconWidget = Icon(icon, color: color, size: 26);
    if (flipHorizontally) {
      iconWidget = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..scale(-1.0, 1.0),
        child: iconWidget,
      );
    }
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
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.28),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: iconWidget,
                ),
                if (overlayCorner != null)
                  Positioned(
                    right: -4,
                    top: -2,
                    child: Text(
                      overlayCorner!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                      ),
                    ),
                  ),
              ],
            ),
            if (label.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 5)],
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
      fontSize: 14,
      height: 1.35,
      shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final span = TextSpan(text: widget.text, style: style);
        final tp = TextPainter(
          text: span,
          textDirection: TextDirection.ltr,
          maxLines: 1,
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  widget.text,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Show more',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
