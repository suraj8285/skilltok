import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:share_plus/share_plus.dart';
import '../../api_Constant/api_Constant.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/like_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../provider/video_provider.dart';
import '../../core/services/video_cache_service.dart';
import '../mainapp/video_reel_screen.dart';
import '../mainapp/profile_screen.dart';
import '../widgets/comments_sheet.dart';
import '../../widgets/tagged_users_sheet.dart';

class FollowingTab extends ConsumerStatefulWidget {
  final TabController tabController;
  const FollowingTab({super.key, required this.tabController});

  @override
  ConsumerState<FollowingTab> createState() => FollowingTabState();
}

class FollowingTabState extends ConsumerState<FollowingTab> {
  final ScrollController _scrollController = ScrollController();
  bool _postsLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;
  List<Map<String, dynamic>> _userPosts = [];
  String? _errorMessage;

  int? _focusedIndex = 0;
  final Map<int, double> _visibilityFractions = {};
  final Set<String> _viewedPostIds = {};

  void _recordView(int index) {
    if (index < 0 || index >= _userPosts.length) return;
    if (widget.tabController.index != 0) return;
    final post = _userPosts[index];
    final videoId = (post['id'] ?? post['_id'] ?? post['videoId'] ?? '')
        .toString()
        .trim();
    if (videoId.isEmpty || _viewedPostIds.contains(videoId)) return;

    _viewedPostIds.add(videoId);

    Future.microtask(() async {
      try {
        final auth = Get.find<AuthController>();
        final token = auth.token.value;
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
            '👁️ [FollowingTab] Post $videoId view recorded successfully',
          );
          final currentViews = post['view_count'] ?? post['viewCount'] ?? 0;
          if (currentViews is num) {
            post['view_count'] = currentViews.toInt() + 1;
          }
        }
      } catch (e) {
        debugPrint('⚠️ [FollowingTab View Error] $e');
      }
    });
  }

  void _onVisibilityChanged(int index, double fraction) {
    _visibilityFractions[index] = fraction;
    int? maxIndex;
    double maxFraction = 0.0;
    _visibilityFractions.forEach((idx, frac) {
      if (frac > maxFraction) {
        maxFraction = frac;
        maxIndex = idx;
      }
    });

    if (maxIndex != _focusedIndex) {
      if (mounted) {
        setState(() {
          _focusedIndex = maxIndex;
        });
      }
      if (maxIndex != null) {
        _recordView(maxIndex!);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
    widget.tabController.addListener(_handleTabSelection);
    _fetchFollowing(refresh: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    widget.tabController.removeListener(_handleTabSelection);
    super.dispose();
  }

  void _handleTabSelection() {
    if (mounted) setState(() {});
    if (widget.tabController.index == 0 &&
        !widget.tabController.indexIsChanging) {
      if (_userPosts.isEmpty && !_postsLoading && _errorMessage == null) {
        _fetchFollowing(refresh: true);
      } else if (_focusedIndex != null && _focusedIndex! < _userPosts.length) {
        _recordView(_focusedIndex!);
      }
    }
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _fetchFollowing();
    }
  }

  Future<void> refreshFeed() async {
    await _fetchFollowing(refresh: true);
  }

  Future<void> _fetchFollowing({
    bool refresh = false,
    bool isPullToRefresh = false,
  }) async {
    if (!mounted) return;
    if (refresh) {
      setState(() {
        _currentPage = 1;
        _hasMore = true;
        if (!isPullToRefresh) {
          _postsLoading = true;
        }
        _errorMessage = null;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() {
        _isLoadingMore = true;
      });
    }

    try {
      final auth = Get.find<AuthController>();
      final service = ref.read(videoServiceProvider);
      final result = await service.getFollowingFeed(
        auth.token.value,
        page: _currentPage,
        limit: 12,
      );

      final rawPosts = result['videos'] as List? ?? [];
      final pagination = result['pagination'] as Map? ?? {};
      final totalPages = pagination['totalPages'] as int? ?? 1;
      final currentPage = pagination['page'] as int? ?? _currentPage;

      if (mounted) {
        setState(() {
          final List<Map<String, dynamic>> newPosts = rawPosts
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();

          if (refresh) {
            _userPosts = newPosts;
            _viewedPostIds.clear();
          } else {
            _userPosts.addAll(newPosts);
          }
          _currentPage = currentPage + 1;
          _hasMore = currentPage < totalPages;
          _postsLoading = false;
          _isLoadingMore = false;
        });

        if (_userPosts.isNotEmpty && widget.tabController.index == 0) {
          _recordView(0);
        }
      }
    } catch (e) {
      debugPrint("Error fetching following feed: $e");
      if (mounted) {
        setState(() {
          if (refresh) {
            final msg = e.toString().toLowerCase();
            if (msg.contains('socketexception') ||
                msg.contains('network') ||
                msg.contains('connection failed') ||
                msg.contains('unreachable')) {
              _errorMessage = "Please check your internet connection";
            } else {
              _errorMessage = e.toString();
            }
          }
          _postsLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      itemCount: 3,
      itemBuilder: (context, index) {
        Widget shimmerBox({
          double? width,
          double height = 14,
          BorderRadius? radius,
        }) {
          return Shimmer.fromColors(
            baseColor: Colors.white.withValues(alpha: 0.06),
            highlightColor: Colors.white.withValues(alpha: 0.16),
            period: const Duration(milliseconds: 1400),
            child: Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: radius ?? BorderRadius.circular(8),
              ),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [const Color(0xff161616), const Color(0xff101010)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    shimmerBox(
                      width: 38,
                      height: 38,
                      radius: BorderRadius.circular(19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          shimmerBox(
                            width: 120,
                            height: 13,
                            radius: BorderRadius.circular(6),
                          ),
                          const SizedBox(height: 8),
                          shimmerBox(
                            width: 80,
                            height: 10,
                            radius: BorderRadius.circular(6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: shimmerBox(
                      radius: BorderRadius.zero,
                      height: double.infinity,
                      width: double.infinity,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: shimmerBox(
                  width: double.infinity,
                  height: 13,
                  radius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: shimmerBox(
                  width: 180,
                  height: 13,
                  radius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_postsLoading) {
      return _buildShimmerList();
    }

    Widget content;
    if (_errorMessage != null) {
      content = SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xff00F5A0).withValues(alpha: 0.15),
                          const Color(0xff00D2FF).withValues(alpha: 0.08),
                        ],
                      ),
                    ),
                    child: const Icon(
                      Icons.wifi_off_rounded,
                      color: Color(0xff00F5A0),
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    "Couldn't load your feed",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _fetchFollowing(refresh: true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xff00F5A0), Color(0xff00D2FF)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xff00F5A0,
                              ).withValues(alpha: 0.25),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.refresh_rounded,
                              color: Colors.black,
                              size: 18,
                            ),
                            SizedBox(width: 6),
                            Text(
                              "Try again",
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (_userPosts.isEmpty) {
      content = SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: 340,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.dynamic_feed_rounded,
                      color: Colors.white.withValues(alpha: 0.35),
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    "Your feed is quiet for now",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Follow creators you like and their posts\nwill show up here",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      content = CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final post = _userPosts[index];
                final auth = Get.find<AuthController>();
                final isTabVisible = widget.tabController.index == 0;
                final isFocused = isTabVisible && index == _focusedIndex;

                return VisibilityDetector(
                  key: Key('following_post_${post['id'] ?? index}'),
                  onVisibilityChanged: (info) {
                    _onVisibilityChanged(index, info.visibleFraction);
                  },
                  child: InstagramFeedPostWidget(
                    post: post,
                    token: auth.token.value,
                    isFocused: isFocused,
                    onViewed: () => _recordView(index),
                    onFullscreen: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VideoReelScreen(
                            videos: _userPosts,
                            initialIndex: index,
                            isFollowingFeed: true,
                          ),
                        ),
                      );
                    },
                  ),
                );
              }, childCount: _userPosts.length),
            ),
          ),
          if (_isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xff00F5A0)),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchFollowing(refresh: true, isPullToRefresh: true),
      color: const Color(0xff00F5A0),
      backgroundColor: const Color(0xff1E1E1E),
      child: content,
    );
  }
}

class InstagramFeedPostWidget extends StatefulWidget {
  final Map<String, dynamic> post;
  final String token;
  final bool isFocused;
  final VoidCallback? onFullscreen;
  final VoidCallback? onViewed;
  const InstagramFeedPostWidget({
    super.key,
    required this.post,
    required this.token,
    required this.isFocused,
    this.onFullscreen,
    this.onViewed,
  });

  // Shared mute state across all feed posts
  static final RxBool globalMuted = false.obs;

  @override
  State<InstagramFeedPostWidget> createState() =>
      _InstagramFeedPostWidgetState();
}

class _InstagramFeedPostWidgetState extends State<InstagramFeedPostWidget>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  bool _isInitialized = false;
  bool _isPlaying = false;
  late AnimationController _heartAnimController;
  late Animation<double> _heartScale;
  Worker? _muteWorker;

  @override
  void initState() {
    super.initState();
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _heartScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: 1.2,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.2,
          end: 0.9,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 20,
      ),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.0), weight: 15),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 35,
      ),
    ]).animate(_heartAnimController);

    final likeCtrl = Get.find<LikeController>();
    final videoId = (widget.post['id'] ?? widget.post['_id'] ?? '').toString();
    if (videoId.isNotEmpty) {
      final rawLikes =
          widget.post['likes_count'] ??
          widget.post['like_count'] ??
          widget.post['likesCount'] ??
          widget.post['likes'] ??
          0;
      final int initialCount = (rawLikes is int)
          ? rawLikes
          : int.tryParse(rawLikes.toString()) ?? 0;
      final rawComments =
          widget.post['comment_count'] ?? widget.post['comments'] ?? 0;
      final int initialCCount = (rawComments is int)
          ? rawComments
          : int.tryParse(rawComments.toString()) ?? 0;
      final bool initialLike =
          widget.post['is_liked'] == true || widget.post['_isLiked'] == true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        likeCtrl.setInitialData(
          videoId,
          initialLike,
          initialCount,
          initialCCount,
        );
      });
    }

    if (widget.isFocused) {
      _initializePlayer();
    }
  }

  bool get _isCurrentVideoPost {
    final post = widget.post;
    final type =
        (post['type'] ??
                post['media_type'] ??
                post['mediaType'] ??
                post['post_type'] ??
                '')
            .toString()
            .toLowerCase();
    if (type == 'image' || type == 'photo') return false;

    final videoUrl =
        (post['video_url'] ?? post['videoUrl'] ?? post['video'] ?? '')
            .toString()
            .trim();
    if (videoUrl.isEmpty) return false;

    final lower = videoUrl.toLowerCase();
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif')) {
      return false;
    }
    return true;
  }

  Future<void> _initializePlayer() async {
    if (!_isCurrentVideoPost) return;
    if (_videoController != null || _isInitialized) return;

    final post = widget.post;
    final url = (post['video_url'] ?? post['videoUrl'] ?? post['video'] ?? '')
        .toString()
        .trim();

    if (url.isEmpty) return;

    try {
      final file = await VideoCacheService().getCachedFile(url);
      if (!mounted || !widget.isFocused) return;

      final VideoPlayerController controller;
      if (file != null) {
        controller = VideoPlayerController.file(file);
      } else {
        VideoCacheService().cacheVideo(url);
        controller = VideoPlayerController.networkUrl(
          Uri.parse(url),
          httpHeaders: const {
            'User-Agent': 'Mozilla/5.0',
            'Accept': '*/*',
            'Accept-Encoding': 'identity',
          },
        );
      }

      _videoController = controller;

      await controller.initialize();
      if (!mounted || !widget.isFocused || _videoController != controller) {
        if (_videoController == controller) {
          _videoController = null;
          controller.dispose();
        }
        return;
      }

      controller.setVolume(
        InstagramFeedPostWidget.globalMuted.value ? 0.0 : 1.0,
      );
      controller.setLooping(true);

      setState(() {
        _isInitialized = true;
        controller.play();
        _isPlaying = true;
      });
      widget.onViewed?.call();

      _muteWorker?.dispose();
      _muteWorker = ever(InstagramFeedPostWidget.globalMuted, (bool muted) {
        if (mounted && _videoController == controller) {
          controller.setVolume(muted ? 0.0 : 1.0);
          setState(() {});
        }
      });
    } catch (e) {
      debugPrint("Error initializing video player in feed: $e");
      _isInitialized = false;
      _isPlaying = false;
      _videoController = null;
    }
  }

  void _disposePlayer({bool isDisposing = false}) {
    _muteWorker?.dispose();
    _muteWorker = null;
    final controller = _videoController;
    _videoController = null;
    _isInitialized = false;
    _isPlaying = false;
    if (controller != null) {
      controller.dispose();
    }
    if (mounted && !isDisposing) {
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant InstagramFeedPostWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFocused != oldWidget.isFocused) {
      if (widget.isFocused) {
        _initializePlayer();
      } else {
        _disposePlayer();
      }
    }
  }

  @override
  void dispose() {
    _disposePlayer(isDisposing: true);
    _heartAnimController.dispose();
    super.dispose();
  }

  void _onDoubleTap() {
    final videoId = (widget.post['id'] ?? widget.post['_id'] ?? '').toString();
    final likeCtrl = Get.find<LikeController>();
    if (!likeCtrl.isLiked(videoId)) {
      likeCtrl.toggleLike(videoId);
      _heartAnimController.forward(from: 0.0);
    }
    _heartAnimController.reset();
    _heartAnimController.forward();
  }

  void _togglePlayPause() {
    if (!_isCurrentVideoPost) {
      if (widget.onFullscreen != null) {
        widget.onFullscreen!();
      }
      return;
    }
    if (_videoController == null || !_isInitialized) return;
    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _isPlaying = false;
      } else {
        _videoController!.play();
        _isPlaying = true;
      }
    });
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    return "${(count / 1000).toStringAsFixed(1)}K";
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final videoId = (widget.post['id'] ?? widget.post['_id'] ?? '').toString();
    final likeCtrl = Get.find<LikeController>();
    final username = (post['username'] ?? post['channel_name'] ?? 'creator')
        .toString();
    final avatar = (post['avatar_url'] ?? post['avatarUrl'] ?? '').toString();
    final title = (post['title'] ?? '').toString();
    final description = (post['description'] ?? '').toString();
    final category = (post['category'] ?? '').toString();
    final location = (post['location'] ?? '').toString().trim();
    final taggedUsers = parseTaggedUsers(
      post['tagged_users'] ?? post['taggedUsers'],
    );
    final creatorId =
        (post['user_id'] ??
                post['userId'] ??
                post['creator_id'] ??
                post['creatorId'] ??
                post['author_id'] ??
                post['authorId'] ??
                '')
            .toString();
    final isVideo = _isCurrentVideoPost;
    final img =
        (post['image_url'] ??
                post['imageUrl'] ??
                post['image'] ??
                post['thumbnail_url'] ??
                post['thumbnailUrl'] ??
                post['thumbnail'] ??
                post['cover_url'] ??
                post['coverUrl'] ??
                (!isVideo
                    ? (post['video_url'] ??
                          post['videoUrl'] ??
                          post['video'] ??
                          '')
                    : ''))
            .toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xff171717), const Color(0xff0F0F0F)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    if (creatorId.isNotEmpty) {
                      _videoController?.pause();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProfileScreen(userId: creatorId),
                        ),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(2.2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xff00F5A0), Color(0xff00D2FF)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xff00F5A0,
                          ).withValues(alpha: 0.25),
                          blurRadius: 8,
                          spreadRadius: 0.5,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xff1E1E1E),
                      backgroundImage: avatar.isNotEmpty
                          ? NetworkImage(avatar)
                          : null,
                      child: avatar.isEmpty
                          ? const Icon(
                              Icons.person,
                              color: Colors.white70,
                              size: 18,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (creatorId.isNotEmpty) {
                            _videoController?.pause();
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProfileScreen(userId: creatorId),
                              ),
                            );
                          }
                        },
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                username,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xff00F5A0,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                "Following",
                                style: TextStyle(
                                  color: Color(0xff00F5A0),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (category.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          category,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 11,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                      if (location.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xffFF4C6A),
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                location,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (taggedUsers.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        GestureDetector(
                          onTap: () =>
                              showTaggedUsersSheet(context, taggedUsers),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_pin_rounded,
                                color: Color(0xff00F5A0),
                                size: 12,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  taggedUsers
                                      .map((u) => '@${u['username']}')
                                      .join(', '),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xff00F5A0),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: Icon(
                      Icons.more_vert,
                      color: Colors.white.withValues(alpha: 0.6),
                      size: 20,
                    ),
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ),

          // Media (Video / Thumbnail)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: GestureDetector(
              onTap: _togglePlayPause,
              onDoubleTap: _onDoubleTap,
              child: AspectRatio(
                aspectRatio: 1.0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: (isVideo && _isInitialized)
                            ? FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: _videoController!.value.size.width,
                                  height: _videoController!.value.size.height,
                                  child: VideoPlayer(_videoController!),
                                ),
                              )
                            : img.isNotEmpty
                            ? Image.network(
                                img,
                                cacheWidth: 720,
                                cacheHeight: 1280,
                                fit: BoxFit.contain,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Shimmer.fromColors(
                                        baseColor: Colors.white.withValues(
                                          alpha: 0.06,
                                        ),
                                        highlightColor: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                        child: Container(color: Colors.white),
                                      );
                                    },
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      color: const Color(0xff1A1A1A),
                                      child: Icon(
                                        Icons.image_not_supported_outlined,
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        size: 32,
                                      ),
                                    ),
                              )
                            : Shimmer.fromColors(
                                baseColor: Colors.white.withValues(alpha: 0.06),
                                highlightColor: Colors.white.withValues(
                                  alpha: 0.16,
                                ),
                                child: Container(color: Colors.white),
                              ),
                      ),

                      // Media type badge
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isVideo
                                    ? Icons.videocam_rounded
                                    : Icons.photo_library_rounded,
                                color: const Color(0xff00F5A0),
                                size: 13,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isVideo ? 'Video' : 'Photo',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Subtle bottom scrim for legibility of any future overlay content
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.center,
                                colors: [
                                  Colors.black.withValues(alpha: 0.18),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      if (!_isPlaying && _isInitialized)
                        AnimatedOpacity(
                          opacity: 1,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.38),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 34,
                            ),
                          ),
                        ),

                      ScaleTransition(
                        scale: _heartScale,
                        child: Icon(
                          Icons.favorite,
                          color: Colors.white,
                          size: 100,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Action Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Row(
              children: [
                Obx(() {
                  final isLiked = likeCtrl.isLiked(videoId);
                  return _FeedActionButton(
                    icon: isLiked ? Icons.favorite : Icons.favorite_border,
                    color: isLiked ? const Color(0xffFF3B5C) : Colors.white,
                    onTap: () {
                      if (!isLiked) _heartAnimController.forward(from: 0.0);
                      likeCtrl.toggleLike(videoId);
                    },
                  );
                }),
                const SizedBox(width: 4),
                _FeedActionButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: Colors.white,
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => CommentsSheet(videoId: videoId),
                    );
                  },
                ),
                const SizedBox(width: 4),
                _FeedActionButton(
                  icon: Icons.send_rounded,
                  color: Colors.white,
                  onTap: () {
                    final videoId =
                        (widget.post['id'] ?? widget.post['_id'] ?? '')
                            .toString();
                    final creator =
                        (widget.post['username'] ??
                                widget.post['channel_name'] ??
                                'unknown')
                            .toString();
                    if (videoId.isNotEmpty) {
                      final shareUrl = ApiConstants.shareVideoUrl(videoId);
                      Share.share(
                        'Check out this amazing video by @$creator on Skilltok! 🚀\n$shareUrl',
                      );
                    }
                  },
                ),
                const Spacer(),
                if (widget.onFullscreen != null)
                  _FeedActionButton(
                    icon: Icons.fullscreen_rounded,
                    color: Colors.white,
                    size: 24,
                    onTap: widget.onFullscreen!,
                  ),
                const SizedBox(width: 4),
                Obx(() {
                  final isMuted = InstagramFeedPostWidget.globalMuted.value;
                  return _FeedActionButton(
                    icon: isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white.withValues(alpha: 0.75),
                    size: 20,
                    onTap: () {
                      InstagramFeedPostWidget.globalMuted.value = !isMuted;
                    },
                  );
                }),
              ],
            ),
          ),

          // Likes & Caption
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(() {
                  final likes = _formatCount(likeCtrl.likeCount(videoId));
                  final comments = _formatCount(likeCtrl.commentCount(videoId));
                  return Row(
                    children: [
                      Text(
                        likes,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        " likes  •  ",
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        comments,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        " comments",
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                      height: 1.45,
                    ),
                    children: [
                      TextSpan(
                        text: "$username  ",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (category.isNotEmpty && category != 'General')
                        TextSpan(
                          text: "#$category ",
                          style: const TextStyle(
                            color: Color(0xff00F5A0),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      TextSpan(
                        text: description.isNotEmpty
                            ? description
                            : (title != 'Untitled' ? title : ''),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final double size;
  const _FeedActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: color, size: size),
        ),
      ),
    );
  }
}

class FollowingListSheet extends StatelessWidget {
  final String userId;
  final bool isFollowers;
  const FollowingListSheet({
    super.key,
    required this.userId,
    this.isFollowers = false,
  });

  @override
  Widget build(BuildContext context) {
    return _UserListSheet(userId: userId, isFollowers: isFollowers);
  }
}

class _UserListSheet extends ConsumerStatefulWidget {
  final String userId;
  final bool isFollowers;
  const _UserListSheet({required this.userId, required this.isFollowers});

  @override
  ConsumerState<_UserListSheet> createState() => _UserListSheetState();
}

class _UserListSheetState extends ConsumerState<_UserListSheet> {
  bool _isLoading = true;
  List<dynamic> _userList = [];
  String? _errorMessage;
  final Set<String> _followingUserIds = {};
  final Set<String> _unfollowedUserIds = {};

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    try {
      final auth = Get.find<AuthController>();
      final token = auth.token.value;
      final currentUserId = auth.userId.value;

      if (token.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = "Auth session expired";
          });
        }
        return;
      }

      if (currentUserId.isNotEmpty) {
        try {
          final fRes = await http.get(
            Uri.parse(ApiConstants.following(currentUserId)),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          );
          if (fRes.statusCode == 200) {
            final fData = jsonDecode(fRes.body);
            var fList =
                fData['following'] ??
                fData['data'] ??
                fData['users'] ??
                fData['list'];
            if (fList is Map) {
              fList =
                  fList['following'] ?? fList['users'] ?? fList['data'] ?? [];
            }
            if (fList is List) {
              for (var item in fList) {
                var uObj = item;
                if (item is Map) {
                  if (item['followingId'] is Map) {
                    uObj = item['followingId'];
                  } else if (item['user'] is Map) {
                    uObj = item['user'];
                  }
                }
                final id = (uObj['id'] ?? uObj['_id'] ?? uObj['userId'] ?? '')
                    .toString();
                if (id.isNotEmpty) {
                  _followingUserIds.add(id);
                }
              }
            }
          }
        } catch (e) {
          debugPrint("Error fetching current user following IDs: $e");
        }
      }

      final url = widget.isFollowers
          ? ApiConstants.followers(widget.userId)
          : ApiConstants.following(widget.userId);

      final res = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint(
          '${widget.isFollowers ? "Followers" : "Following"} Response: ${res.body}',
        );
        if (mounted) {
          setState(() {
            // Try various common keys for the list
            var list =
                data[widget.isFollowers ? 'followers' : 'following'] ??
                data['data'] ??
                data['users'] ??
                data['list'];

            if (list is Map) {
              list =
                  list[widget.isFollowers ? 'followers' : 'following'] ??
                  list['users'] ??
                  list['data'] ??
                  [];
            }

            List<dynamic> rawList = [];
            if (list is List) {
              rawList = list;
            } else if (data is List) {
              rawList = data;
            } else {
              rawList = [];
            }

            // Filter out deactivated or inactive users from list
            _userList = rawList.where((item) {
              if (item is Map) {
                var userObj = item;
                if (widget.isFollowers && item['followerId'] is Map) {
                  userObj = item['followerId'] as Map<dynamic, dynamic>;
                } else if (!widget.isFollowers && item['followingId'] is Map) {
                  userObj = item['followingId'] as Map<dynamic, dynamic>;
                } else if (item['user'] is Map) {
                  userObj = item['user'] as Map<dynamic, dynamic>;
                }

                final bool isDeactivated =
                    userObj['is_deactivated'] == true ||
                    userObj['isDeactivated'] == true ||
                    userObj['deactivated'] == true ||
                    userObj['is_active'] == false ||
                    userObj['isActive'] == false ||
                    userObj['status'] == 'deactivated' ||
                    userObj['status'] == 'inactive';

                if (isDeactivated) {
                  return false;
                }
              }
              return true;
            }).toList();

            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = "Failed to load list";
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          final msg = e.toString().toLowerCase();
          if (msg.contains('socketexception') ||
              msg.contains('network') ||
              msg.contains('connection failed') ||
              msg.contains('unreachable')) {
            _errorMessage = "Please check your internet connection";
          } else {
            _errorMessage = e.toString();
          }
        });
      }
    }
  }

  String _ensureFullUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (url.startsWith('http')) return url;
    // Prepend base URL if it's a relative path
    final base = ApiConstants.baseUrl;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  Future<void> _toggleFollow(String targetUserId, int index) async {
    final auth = Get.find<AuthController>();
    final token = auth.token.value;
    final currentUserId = auth.userId.value;
    if (token.isEmpty) return;

    var rawItem = _userList[index];
    Map<String, dynamic>? itemMap;
    if (rawItem is Map) {
      itemMap = Map<String, dynamic>.from(rawItem);
    }
    Map<String, dynamic>? targetMap;

    if (itemMap != null) {
      if (widget.isFollowers && itemMap['followerId'] is Map) {
        targetMap = Map<String, dynamic>.from(itemMap['followerId'] as Map);
      } else if (!widget.isFollowers && itemMap['followingId'] is Map) {
        targetMap = Map<String, dynamic>.from(itemMap['followingId'] as Map);
      } else if (itemMap['user'] is Map) {
        targetMap = Map<String, dynamic>.from(itemMap['user'] as Map);
      } else {
        targetMap = Map<String, dynamic>.from(itemMap);
      }
    }

    if (targetMap == null) return;

    final bool explicitFollowing =
        (itemMap != null &&
            (itemMap['is_following'] == true ||
                itemMap['following'] == true ||
                itemMap['isFollowing'] == true ||
                itemMap['is_followed_by_me'] == true ||
                itemMap['isFollowedByMe'] == true ||
                itemMap['viewer_is_following'] == true ||
                itemMap['viewerIsFollowing'] == true)) ||
        targetMap['is_following'] == true ||
        targetMap['following'] == true ||
        targetMap['isFollowing'] == true ||
        targetMap['is_followed_by_me'] == true ||
        targetMap['isFollowedByMe'] == true ||
        targetMap['viewer_is_following'] == true ||
        targetMap['viewerIsFollowing'] == true;

    final bool explicitUnfollowed =
        (itemMap != null &&
            (itemMap['is_following'] == false ||
                itemMap['following'] == false ||
                itemMap['isFollowing'] == false)) ||
        targetMap['is_following'] == false ||
        targetMap['following'] == false ||
        targetMap['isFollowing'] == false;

    bool isCurrentlyFollowing = false;
    if (_unfollowedUserIds.contains(targetUserId)) {
      isCurrentlyFollowing = false;
    } else if (_followingUserIds.contains(targetUserId)) {
      isCurrentlyFollowing = true;
    } else if (explicitUnfollowed) {
      isCurrentlyFollowing = false;
    } else if (explicitFollowing) {
      isCurrentlyFollowing = true;
    } else if (widget.userId == currentUserId && !widget.isFollowers) {
      isCurrentlyFollowing = true;
    }

    final bool willFollow = !isCurrentlyFollowing;

    setState(() {
      if (willFollow) {
        _followingUserIds.add(targetUserId);
        _unfollowedUserIds.remove(targetUserId);
      } else {
        _followingUserIds.remove(targetUserId);
        _unfollowedUserIds.add(targetUserId);
      }
      targetMap!['is_following'] = willFollow;
      targetMap['following'] = willFollow;
      targetMap['isFollowing'] = willFollow;
      targetMap['viewer_is_following'] = willFollow;
      targetMap['viewerIsFollowing'] = willFollow;

      if (itemMap != null) {
        itemMap['is_following'] = willFollow;
        itemMap['following'] = willFollow;
        itemMap['isFollowing'] = willFollow;
        itemMap['viewer_is_following'] = willFollow;
        itemMap['viewerIsFollowing'] = willFollow;

        if (widget.isFollowers && itemMap['followerId'] is Map) {
          itemMap['followerId'] = targetMap;
        } else if (!widget.isFollowers && itemMap['followingId'] is Map) {
          itemMap['followingId'] = targetMap;
        } else if (itemMap['user'] is Map) {
          itemMap['user'] = targetMap;
        }
        _userList[index] = itemMap;
      } else {
        _userList[index] = targetMap;
      }
    });

    try {
      final followUrl = ApiConstants.followExplicit(targetUserId);
      final fallbackFollowUrl = ApiConstants.follow(targetUserId);
      final unfollowUrl = ApiConstants.unfollow(targetUserId);

      final url = willFollow ? followUrl : unfollowUrl;

      var res = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (willFollow && res.statusCode != 200 && res.statusCode != 201) {
        res = await http.post(
          Uri.parse(fallbackFollowUrl),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        );
      }

      if (res.statusCode != 200 && res.statusCode != 201) {
        setState(() {
          if (willFollow) {
            _followingUserIds.remove(targetUserId);
          } else {
            _followingUserIds.add(targetUserId);
          }
          targetMap!['is_following'] = !willFollow;
          targetMap['following'] = !willFollow;
          targetMap['isFollowing'] = !willFollow;
          targetMap['viewer_is_following'] = !willFollow;
          targetMap['viewerIsFollowing'] = !willFollow;

          if (itemMap != null) {
            itemMap['is_following'] = !willFollow;
            itemMap['following'] = !willFollow;
            itemMap['isFollowing'] = !willFollow;
            itemMap['viewer_is_following'] = !willFollow;
            itemMap['viewerIsFollowing'] = !willFollow;

            if (widget.isFollowers && itemMap['followerId'] is Map) {
              itemMap['followerId'] = targetMap;
            } else if (!widget.isFollowers && itemMap['followingId'] is Map) {
              itemMap['followingId'] = targetMap;
            } else if (itemMap['user'] is Map) {
              itemMap['user'] = targetMap;
            }
            _userList[index] = itemMap;
          } else {
            _userList[index] = targetMap;
          }
        });
      }
    } catch (e) {
      debugPrint("Error toggling follow in list: $e");
      setState(() {
        if (willFollow) {
          _followingUserIds.remove(targetUserId);
        } else {
          _followingUserIds.add(targetUserId);
        }
        targetMap!['is_following'] = !willFollow;
        targetMap['following'] = !willFollow;
        targetMap['isFollowing'] = !willFollow;
        targetMap['viewer_is_following'] = !willFollow;
        targetMap['viewerIsFollowing'] = !willFollow;

        if (itemMap != null) {
          itemMap['is_following'] = !willFollow;
          itemMap['following'] = !willFollow;
          itemMap['isFollowing'] = !willFollow;
          itemMap['viewer_is_following'] = !willFollow;
          itemMap['viewerIsFollowing'] = !willFollow;

          if (widget.isFollowers && itemMap['followerId'] is Map) {
            itemMap['followerId'] = targetMap;
          } else if (!widget.isFollowers && itemMap['followingId'] is Map) {
            itemMap['followingId'] = targetMap;
          } else if (itemMap['user'] is Map) {
            itemMap['user'] = targetMap;
          }
          _userList[index] = itemMap;
        } else {
          _userList[index] = targetMap;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isFollowers ? "Followers" : "Following";
    final emptyMsg = widget.isFollowers
        ? "No followers yet"
        : "Not following anyone yet";
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xff181818), Color(0xff0D0D0D)],
              )
            : null,
        color: isDark ? null : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.shade300,
          ),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.18)
                  : Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 12),
          Divider(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.grey.shade200,
            height: 1,
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xff00F5A0),
                      strokeWidth: 2.5,
                    ),
                  )
                : _errorMessage != null
                ? Center(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.45)
                            : Colors.grey.shade600,
                      ),
                    ),
                  )
                : _userList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.isFollowers
                              ? Icons.people_outline_rounded
                              : Icons.person_search_rounded,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.2)
                              : Colors.grey.shade400,
                          size: 36,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          emptyMsg,
                          style: TextStyle(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.45)
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: _userList.length,
                    itemBuilder: (context, index) {
                      var rawItem = _userList[index];
                      var user = rawItem;

                      // Handle nested user object
                      if (user is Map) {
                        if (widget.isFollowers && user['followerId'] is Map) {
                          user = user['followerId'];
                        } else if (!widget.isFollowers &&
                            user['followingId'] is Map) {
                          user = user['followingId'];
                        } else if (user['user'] is Map) {
                          user = user['user'];
                        }
                      }

                      final name = (user['fullName'] ??
                          user['full_name'] ??
                          user['username'] ??
                          'User')
                          .toString();
                      final handle = (user['username'] ?? '').toString();
                      final avatarRaw =
                          user['avatar_url'] ??
                          user['avatarUrl'] ??
                          user['avatar'] ??
                          '';
                      final avatar = _ensureFullUrl(avatarRaw.toString());
                      final targetId =
                          (user['_id'] ?? user['id'] ?? user['userId'] ?? '')
                              .toString();
                      final currentUserId =
                          Get.find<AuthController>().userId.value;
                      final bool isMe =
                          currentUserId.isNotEmpty &&
                          targetId.isNotEmpty &&
                          targetId == currentUserId;

                      final bool explicitFollowing =
                          (rawItem is Map &&
                              (rawItem['is_following'] == true ||
                                  rawItem['following'] == true ||
                                  rawItem['isFollowing'] == true ||
                                  rawItem['is_followed_by_me'] == true ||
                                  rawItem['isFollowedByMe'] == true ||
                                  rawItem['viewer_is_following'] == true ||
                                  rawItem['viewerIsFollowing'] == true)) ||
                          (user is Map &&
                              (user['is_following'] == true ||
                                  user['following'] == true ||
                                  user['isFollowing'] == true ||
                                  user['is_followed_by_me'] == true ||
                                  user['isFollowedByMe'] == true ||
                                  user['viewer_is_following'] == true ||
                                  user['viewerIsFollowing'] == true));

                      final bool explicitUnfollowed =
                          (rawItem is Map &&
                              (rawItem['is_following'] == false ||
                                  rawItem['following'] == false ||
                                  rawItem['isFollowing'] == false)) ||
                          (user is Map &&
                              (user['is_following'] == false ||
                                  user['following'] == false ||
                                  user['isFollowing'] == false));

                      bool isCurrentlyFollowing = false;
                      if (_unfollowedUserIds.contains(targetId)) {
                        isCurrentlyFollowing = false;
                      } else if (_followingUserIds.contains(targetId)) {
                        isCurrentlyFollowing = true;
                      } else if (explicitUnfollowed) {
                        isCurrentlyFollowing = false;
                      } else if (explicitFollowing) {
                        isCurrentlyFollowing = true;
                      } else if (widget.userId == currentUserId &&
                          !widget.isFollowers) {
                        isCurrentlyFollowing = true;
                      }

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            if (targetId.isNotEmpty) {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProfileScreen(userId: targetId),
                                ),
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              leading: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(
                                        0xff00F5A0,
                                      ).withValues(alpha: 0.6),
                                      const Color(
                                        0xff00D2FF,
                                      ).withValues(alpha: 0.6),
                                    ],
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 22,
                                  backgroundColor: isDark
                                      ? const Color(0xff1E1E1E)
                                      : Colors.grey.shade200,
                                  backgroundImage: avatar.isNotEmpty
                                      ? NetworkImage(avatar)
                                      : null,
                                  child: avatar.isEmpty
                                      ? Icon(
                                          Icons.person,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.grey.shade600,
                                          size: 20,
                                        )
                                      : null,
                                ),
                              ),
                              title: Text(
                                name,
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                ),
                              ),
                              subtitle: Text(
                                "@$handle",
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.45)
                                      : Colors.grey.shade600,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: isMe
                                  ? null
                                  : GestureDetector(
                                      onTap: () {
                                        if (targetId.isNotEmpty) {
                                          _toggleFollow(targetId, index);
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: isCurrentlyFollowing
                                              ? null
                                              : const LinearGradient(
                                                  colors: [
                                                    Color(0xff00F5A0),
                                                    Color(0xff00D2FF),
                                                  ],
                                                ),
                                          color: isCurrentlyFollowing
                                              ? (isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.06,
                                                      )
                                                    : Colors.grey.shade200)
                                              : null,
                                          border: isCurrentlyFollowing
                                              ? Border.all(
                                                  color: isDark
                                                      ? Colors.white.withValues(
                                                          alpha: 0.15,
                                                        )
                                                      : Colors.grey.shade300,
                                                )
                                              : null,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          isCurrentlyFollowing
                                              ? "Following"
                                              : "Follow",
                                          style: TextStyle(
                                            color: isCurrentlyFollowing
                                                ? (isDark
                                                      ? Colors.white.withValues(
                                                          alpha: 0.8,
                                                        )
                                                      : Colors.black87)
                                                : Colors.black,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
