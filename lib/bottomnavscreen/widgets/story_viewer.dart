import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import '../../api_Constant/api_Constant.dart';
import '../../model/story_model.dart';
import '../../core/services/story_cache_service.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<StoryModel> stories;
  final int initialIndex;
  final Future<void> Function(StoryModel story) onSegmentViewed;
  final String? currentUserId;
  final Map<String, String>? authHeader;

  const StoryViewerScreen({
    super.key,
    required this.stories,
    required this.initialIndex,
    required this.onSegmentViewed,
    this.currentUserId,
    this.authHeader,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  static const _imageDuration = Duration(seconds: 5);

  late int _currentIndex;
  VideoPlayerController? _videoController;
  bool _isReady = false;
  bool _hasError = false;
  bool _isPaused = false;

  late AnimationController _progressController;
  Timer? _watcherTimer;

  int _loadToken = 0;
  int? _preloadedIndex;
  VideoPlayerController? _preloadedVideoController;
  int? _imageReadyForIndex;

  bool _hasDeleted = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _progressController = AnimationController(vsync: this);
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _goToNext();
      }
    });

    if (widget.stories.isNotEmpty &&
        _currentIndex >= 0 &&
        _currentIndex < widget.stories.length) {
      _loadCurrent();
    } else {
      Future.microtask(() {
        if (mounted) Navigator.pop(context, _hasDeleted);
      });
    }
  }

  @override
  void dispose() {
    _watcherTimer?.cancel();
    _videoController?.dispose();
    _preloadedVideoController?.dispose();
    _progressController.dispose();
    super.dispose();
  }

  StoryModel get _current => widget.stories[_currentIndex];

  Future<void> _loadCurrent() async {
    if (widget.stories.isEmpty) return;
    final int myToken = ++_loadToken;

    setState(() {
      _isReady = false;
      _hasError = false;
      _imageReadyForIndex = null;
    });

    _watcherTimer?.cancel();
    _progressController.stop();
    _progressController.reset();

    final bool usingPreloaded =
        _current.mediaType == 'video' &&
        _preloadedIndex == _currentIndex &&
        _preloadedVideoController != null;

    await _videoController?.dispose();
    _videoController = null;

    widget.onSegmentViewed(_current);

    if (_current.mediaType == 'video') {
      VideoPlayerController? controller;
      if (usingPreloaded) {
        controller = _preloadedVideoController!;
        _preloadedVideoController = null;
        _preloadedIndex = null;
      } else {
        try {
          final fileInfo = await storyMediaCacheManager.getFileFromCache(
            'story_media_${_current.id}',
          );
          if (fileInfo != null && await fileInfo.file.exists()) {
            controller = VideoPlayerController.file(fileInfo.file);
          } else {
            final file = await storyMediaCacheManager.getSingleFile(
              _current.mediaUrl,
              key: 'story_media_${_current.id}',
            );
            if (myToken == _loadToken) {
              controller = VideoPlayerController.file(file);
            }
          }
        } catch (e) {
          debugPrint('Video cache/load error, fallback to network: $e');
          controller = VideoPlayerController.networkUrl(
            Uri.parse(_current.mediaUrl),
          );
        }
      }

      if (controller == null || myToken != _loadToken) {
        controller?.dispose();
        return;
      }

      _videoController = controller;
      try {
        if (!controller.value.isInitialized) {
          await controller.initialize();
        }
        if (!mounted || myToken != _loadToken) return;
        controller.setLooping(false);
        controller.seekTo(Duration.zero);
        controller.play();
        setState(() => _isReady = true);
        _progressController.duration = controller.value.duration;
        _progressController.forward();
        _preloadNext();
      } catch (e) {
        debugPrint('Story video init error: $e');
        if (!mounted || myToken != _loadToken) return;
        setState(() => _hasError = true);
        _watcherTimer = Timer(const Duration(seconds: 2), _goToNext);
      }
    } else {
      _imageReadyForIndex = null;
    }
  }

  void _onImageReady(StoryModel story) {
    if (!mounted || widget.stories.isEmpty) return;
    if (story.id != _current.id) return;
    if (_imageReadyForIndex == _currentIndex) return;
    _imageReadyForIndex = _currentIndex;
    setState(() => _isReady = true);
    _progressController.duration = _imageDuration;
    _progressController.forward();
    _preloadNext();
  }

  void _onImageError(StoryModel story) {
    if (!mounted || widget.stories.isEmpty) return;
    if (story.id != _current.id) return;
    if (_hasError) return;
    debugPrint('Story image load error for ${story.mediaUrl}');
    setState(() => _hasError = true);
    _watcherTimer = Timer(const Duration(seconds: 2), _goToNext);
  }

  Future<void> _preloadNext() async {
    final nextIndex = _currentIndex + 1;
    if (nextIndex >= widget.stories.length) return;
    if (_preloadedIndex == nextIndex) return;

    final nextStory = widget.stories[nextIndex];
    final int tokenAtSchedule = _loadToken;

    if (nextStory.mediaType == 'image') {
      try {
        await precacheImage(
          CachedNetworkImageProvider(
            nextStory.mediaUrl,
            cacheManager: storyMediaCacheManager,
            cacheKey: 'story_media_${nextStory.id}',
          ),
          context,
        );
      } catch (_) {}
      return;
    }

    try {
      final file = await storyMediaCacheManager.getSingleFile(
        nextStory.mediaUrl,
        key: 'story_media_${nextStory.id}',
      );

      if (!mounted || tokenAtSchedule != _loadToken) return;

      final controller = VideoPlayerController.file(file);
      await controller.initialize();

      if (!mounted || tokenAtSchedule != _loadToken) {
        await controller.dispose();
        return;
      }
      await controller.pause();
      await controller.seekTo(Duration.zero);
      _preloadedVideoController = controller;
      _preloadedIndex = nextIndex;
    } catch (e) {
      debugPrint('Story preload-next video error: $e');
    }
  }

  void _goToNext() {
    if (_currentIndex < widget.stories.length - 1) {
      if (_preloadedIndex != _currentIndex + 1) {
        _preloadedVideoController?.dispose();
        _preloadedVideoController = null;
        _preloadedIndex = null;
      }
      setState(() => _currentIndex++);
      _loadCurrent();
    } else {
      Navigator.pop(context, _hasDeleted);
    }
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      _preloadedVideoController?.dispose();
      _preloadedVideoController = null;
      _preloadedIndex = null;
      setState(() => _currentIndex--);
      _loadCurrent();
    } else {
      _progressController.reset();
      _progressController.forward();
    }
  }

  void _togglePause() {
    setState(() => _isPaused = !_isPaused);
    if (_isPaused) {
      _progressController.stop();
      _videoController?.pause();
    } else {
      _progressController.forward();
      _videoController?.play();
    }
  }

  Future<void> _deleteStory(StoryModel story) async {
    setState(() => _isPaused = true);
    _progressController.stop();
    _videoController?.pause();

    try {
      final response = await http.delete(
        Uri.parse(ApiConstants.deleteStory(story.id.toString())),
        headers: widget.authHeader ?? {},
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Story deleted')));

        setState(() {
          _hasDeleted = true;
          widget.stories.removeAt(_currentIndex);
          if (widget.stories.isEmpty) {
            Navigator.pop(context, true);
          } else {
            if (_currentIndex >= widget.stories.length) {
              _currentIndex = widget.stories.length - 1;
            }
            _isPaused = false;
            _loadCurrent();
          }
        });
      } else {
        throw Exception('Failed to delete story: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error deleting story: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      setState(() => _isPaused = false);
      _progressController.forward();
      _videoController?.play();
    }
  }

  void _confirmDelete(StoryModel story) {
    final wasPaused = _isPaused;
    setState(() => _isPaused = true);
    _progressController.stop();
    _videoController?.pause();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text(
          'Delete Status',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to delete this status update?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _isPaused = wasPaused);
              if (!_isPaused) {
                _progressController.forward();
                _videoController?.play();
              }
            },
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteStory(story);
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  Future<Map<String, dynamic>> _fetchViewers(StoryModel story) async {
    try {
      final response = await http.get(
        Uri.parse(ApiConstants.storyViewers(story.id.toString())),
        headers: widget.authHeader ?? {},
      );

      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) {
        return data;
      } else if (data is List) {
        return {'viewers': data, 'view_count': data.length};
      }
      return {'viewers': [], 'view_count': 0};
    } catch (e) {
      debugPrint('Error in _fetchViewers: $e');
      rethrow;
    }
  }

  void _showViewersSheet(StoryModel story) {
    _progressController.stop();
    _videoController?.pause();

    final viewersFuture = _fetchViewers(story);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey.shade900,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.55,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              const Icon(Icons.remove_red_eye, color: Colors.white54, size: 20),
              const SizedBox(height: 6),
              FutureBuilder<Map<String, dynamic>>(
                future: viewersFuture,
                builder: (context, snapshot) {
                  int count = story.viewCount;
                  if (snapshot.hasData) {
                    count =
                        (snapshot.data!['view_count'] ??
                        snapshot.data!['viewCount'] ??
                        count) as int;
                  }
                  return Text(
                    '$count view${count == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                },
              ),
              const Divider(color: Colors.white24, height: 24),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: viewersFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Viewers loading error!',
                              style: TextStyle(color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _showViewersSheet(story);
                              },
                              child: const Text(
                                'Try Again',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final data = snapshot.data;
                    final viewers =
                        (data?['viewers'] as List?) ??
                        (data?['data'] as List?) ??
                        (data?['users'] as List?) ??
                        [];

                    if (viewers.isEmpty) {
                      return const Center(
                        child: Text(
                          'No Views ',
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: viewers.length,
                      itemBuilder: (_, i) {
                        final v = viewers[i] as Map<String, dynamic>;
                        final avatar =
                            v['avatar_url'] ??
                            v['avatarUrl'] ??
                            v['avatar'] ??
                            '';
                        final name =
                            v['username'] ??
                            v['fullName'] ??
                            v['full_name'] ??
                            'Unknown';

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.white10,
                            backgroundImage: avatar.toString().isNotEmpty
                                ? CachedNetworkImageProvider(
                                    avatar.toString(),
                                    cacheManager: storyMediaCacheManager,
                                  )
                                : null,
                            child: avatar.toString().isEmpty
                                ? const Icon(
                                    Icons.person,
                                    color: Colors.white54,
                                  )
                                : null,
                          ),
                          title: Text(
                            name.toString(),
                            style: const TextStyle(color: Colors.white),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      if (mounted && !_isPaused) {
        _progressController.forward();
        _videoController?.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stories.isEmpty || _currentIndex >= widget.stories.length) {
      return const Scaffold(backgroundColor: Colors.black);
    }
    final story = _current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (details) {
            final width = MediaQuery.of(context).size.width;
            if (details.globalPosition.dx < width / 3) {
              _goToPrevious();
            } else if (details.globalPosition.dx > width * 2 / 3) {
              _goToNext();
            } else {
              _togglePause();
            }
          },
          onLongPress: () {
            setState(() => _isPaused = true);
            _progressController.stop();
            _videoController?.pause();
          },
          onLongPressUp: () {
            setState(() => _isPaused = false);
            _progressController.forward();
            _videoController?.play();
          },
          child: Stack(
            children: [
              Center(child: _buildMedia()),

              if (_isPaused)
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pause,
                      color: Colors.white,
                      size: 48,
                    ),
                  ),
                ),

              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  children: List.generate(widget.stories.length, (i) {
                    return Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: i < _currentIndex
                            ? const DecoratedBox(
                                decoration: BoxDecoration(color: Colors.white),
                              )
                            : i == _currentIndex
                            ? AnimatedBuilder(
                                animation: _progressController,
                                builder: (context, _) {
                                  return FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: _progressController.value,
                                    child: const DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                      ),
                                    ),
                                  );
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                    );
                  }),
                ),
              ),

              Positioned(
                top: 20,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.white10,
                      backgroundImage:
                          (story.avatarUrl != null &&
                              story.avatarUrl!.isNotEmpty)
                          ? CachedNetworkImageProvider(
                              story.avatarUrl!,
                              cacheManager: storyMediaCacheManager,
                            )
                          : null,
                      child:
                          (story.avatarUrl == null || story.avatarUrl!.isEmpty)
                          ? const Icon(
                              Icons.person,
                              color: Colors.white54,
                              size: 18,
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              (story.channelName?.isNotEmpty ?? false)
                                  ? story.channelName!
                                  : story.username,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            story.timeAgo,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.currentUserId != null &&
                        story.userId == widget.currentUserId)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          size: 22,
                        ),
                        onPressed: () => _confirmDelete(story),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context, _hasDeleted),
                    ),
                  ],
                ),
              ),

              if (widget.currentUserId != null &&
                  story.userId == widget.currentUserId)
                Positioned(
                  bottom: 20,
                  left: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () => _showViewersSheet(story),
                    onVerticalDragEnd: (details) {
                      if ((details.primaryVelocity ?? 0) < 0) {
                        _showViewersSheet(story);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 3,
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.white54,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.remove_red_eye,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${story.viewCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMedia() {
    final story = _current;

    if (story.mediaType == 'image') {
      return CachedNetworkImage(
        key: ValueKey('story_image_${story.id}'),
        imageUrl: story.mediaUrl,
        cacheManager: storyMediaCacheManager,
        cacheKey: 'story_media_${story.id}',
        fit: BoxFit.contain,
        placeholder: (context, url) =>
            const CircularProgressIndicator(color: Colors.white),
        imageBuilder: (context, imageProvider) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _onImageReady(story),
          );
          return Image(image: imageProvider, fit: BoxFit.contain);
        },
        errorWidget: (context, url, error) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _onImageError(story),
          );
          return const Text(
            'Photo loading error',
            style: TextStyle(color: Colors.grey),
          );
        },
      );
    }

    if (_hasError) {
      return const Text(
        'Video loading error',
        style: TextStyle(color: Colors.grey),
      );
    }

    if (!_isReady) {
      return const CircularProgressIndicator(color: Colors.white);
    }

    return AspectRatio(
      aspectRatio: _videoController!.value.aspectRatio,
      child: VideoPlayer(_videoController!),
    );
  }
}
