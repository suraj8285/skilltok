import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_Constant/api_Constant.dart';
import '../core/controllers/auth_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../core/services/story_cache_service.dart';
import '../model/story_model.dart';
import 'widgets/story_segment_painter.dart';
import 'widgets/story_viewer.dart';

class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key});

  @override
  State<StoryScreen> createState() => StoryScreenState();
}

class StoryScreenState extends State<StoryScreen> {
  bool _loading = true;
  bool _uploading = false;
  String? _error;

  List<UserStoryGroup> _recentGroups = [];
  List<UserStoryGroup> _viewedGroups = [];
  Set<String> _viewedIds = {};

  UserStoryGroup? _myGroup;
  String? _currentUserId;

  bool get _isCreator => _auth.role.value.toLowerCase() == 'creator';

  final ImagePicker _picker = ImagePicker();
  final AuthController _auth = Get.find<AuthController>();

  @override
  void initState() {
    super.initState();
    _loadViewedIds().then((_) => _fetchStories());
  }

  Future<void> _loadViewedIds() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('viewed_story_ids') ?? [];
    _viewedIds = saved.toSet();
  }

  Future<void> _saveViewedIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('viewed_story_ids', _viewedIds.toList());
  }

  bool _isGroupFullyViewed(UserStoryGroup group) {
    return group.stories.every((s) => _viewedIds.contains(s.id.toString()));
  }

  Future<Set<String>> _fetchFollowingUserIds() async {
    final Set<String> followingIds = {};
    try {
      final currentUserId = _auth.userId.value;
      if (currentUserId.isEmpty) return followingIds;

      final url = ApiConstants.following(currentUserId);
      final res = await http.get(Uri.parse(url), headers: _auth.authHeader);

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        var list =
            data['following'] ?? data['data'] ?? data['users'] ?? data['list'];
        if (list is Map) {
          list = list['following'] ?? list['users'] ?? list['data'] ?? [];
        }
        if (list is List) {
          for (var item in list) {
            if (item is Map) {
              var userObj = item;
              if (item['followingId'] is Map) {
                userObj = item['followingId'];
              } else if (item['user'] is Map) {
                userObj = item['user'];
              }
              final id =
                  (userObj['id'] ??
                          userObj['_id'] ??
                          userObj['user_id'] ??
                          userObj['userId'] ??
                          item['followingId'] ??
                          '')
                      .toString();
              if (id.isNotEmpty) {
                followingIds.add(id);
              }
            } else if (item != null) {
              followingIds.add(item.toString());
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching following list for stories: $e');
    }
    return followingIds;
  }

  void refreshStories() {
    _fetchStories();
  }

  Future<void> _fetchStories() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      _currentUserId = _auth.userId.value;

      final followingIdsFuture = _fetchFollowingUserIds();

      final response = await http.get(
        Uri.parse(ApiConstants.storyFeed),
        headers: _auth.authHeader,
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to load stories (${response.statusCode})');
      }

      final followingIds = await followingIdsFuture;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final List<dynamic> rawStories = (data['stories'] as List?) ?? [];

      final Map<String, List<StoryModel>> byUser = {};
      for (final raw in rawStories) {
        final story = StoryModel.fromJson(raw as Map<String, dynamic>);
        final isOwnStory =
            _currentUserId != null &&
            (story.userId.toLowerCase().trim() ==
                    _currentUserId!.toLowerCase().trim() ||
                _isCreator);
        final isFollowed =
            story.isFollowing || followingIds.contains(story.userId);

        if (_isCreator) {
          // Creators can only see their own stories
          if (isOwnStory) {
            byUser.putIfAbsent(story.userId, () => []).add(story);
          }
        } else {
          if (isOwnStory || isFollowed) {
            byUser.putIfAbsent(story.userId, () => []).add(story);
          }
        }
      }

      final groups = <UserStoryGroup>[];
      byUser.forEach((userId, stories) {
        stories.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        final latest = stories.last;
        final displayName = (latest.channelName?.isNotEmpty ?? false)
            ? latest.channelName!
            : latest.username;
        groups.add(
          UserStoryGroup(
            userId: userId,
            displayName: displayName,
            avatarUrl: latest.avatarUrl,
            stories: stories,
          ),
        );
      });

      groups.sort((a, b) => b.latestCreatedAt.compareTo(a.latestCreatedAt));

      UserStoryGroup? myGroup;
      final othersGroups = <UserStoryGroup>[];
      for (final g in groups) {
        if (_currentUserId != null &&
            (g.userId.toLowerCase().trim() ==
                    _currentUserId!.toLowerCase().trim() ||
                _isCreator)) {
          myGroup = g;
        } else {
          othersGroups.add(g);
        }
      }

      if (!mounted) return;
      setState(() {
        _myGroup = myGroup;
        if (_isCreator) {
          _recentGroups = [];
          _viewedGroups = [];
        } else {
          _recentGroups = othersGroups
              .where((g) => !_isGroupFullyViewed(g))
              .toList();
          _viewedGroups = othersGroups
              .where((g) => _isGroupFullyViewed(g))
              .toList();
        }
        _loading = false;
      });

      if (!_isCreator) {
        _precacheUpcomingThumbnails(othersGroups);
      }
    } catch (e) {
      debugPrint('Story fetch error: $e');
      if (!mounted) return;
      setState(() {
        final errorMsg = e.toString().toLowerCase();
        if (errorMsg.contains('socketexception') ||
            errorMsg.contains('network') ||
            errorMsg.contains('connection failed') ||
            errorMsg.contains('unreachable')) {
          _error = 'Please check your internet connection';
        } else {
          _error = 'Failed to load stories. Please try again';
        }
        _loading = false;
      });
    }
  }

  void _precacheUpcomingThumbnails(List<UserStoryGroup> groups) {
    if (!mounted) return;
    for (final group in groups.take(6)) {
      final firstUnviewed = group.stories.firstWhere(
        (s) => !_viewedIds.contains(s.id.toString()),
        orElse: () => group.stories.first,
      );
      if (firstUnviewed.mediaType == 'image') {
        precacheImage(
          CachedNetworkImageProvider(
            firstUnviewed.mediaUrl,
            cacheManager: storyMediaCacheManager,
            cacheKey: 'story_media_${firstUnviewed.id}',
          ),
          context,
        ).catchError((_) {});
      } else if (firstUnviewed.mediaType == 'video') {
        storyMediaCacheManager
            .downloadFile(
              firstUnviewed.mediaUrl,
              key: 'story_media_${firstUnviewed.id}',
            )
            .catchError((_) => Future.value(null));
      }
    }
  }

  Future<void> _markSegmentViewed(StoryModel story) async {
    if (story.userId != _auth.userId.value) {
      try {
        await http.post(
          Uri.parse(ApiConstants.recordStoryView(story.id.toString())),
          headers: _auth.authHeader,
        );
      } catch (_) {}
    }

    if (_viewedIds.add(story.id.toString())) {
      await _saveViewedIds();
    }
  }

  Future<void> _openStoryGroup(UserStoryGroup group) async {
    if (_isCreator && group.userId != _currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Creators can only view their own uploaded stories."),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final startIndex = group.stories.indexWhere(
      (s) => !_viewedIds.contains(s.id.toString()),
    );

    if (!mounted) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          stories: group.stories,
          initialIndex: startIndex == -1 ? 0 : startIndex,
          onSegmentViewed: _markSegmentViewed,
          currentUserId: _currentUserId,
          authHeader: _auth.authHeader,
        ),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      _fetchStories();
      return;
    }

    setState(() {
      final allOthers = [..._recentGroups, ..._viewedGroups];
      _recentGroups = allOthers.where((g) => !_isGroupFullyViewed(g)).toList();
      _viewedGroups = allOthers.where((g) => _isGroupFullyViewed(g)).toList();
    });
  }

  Future<void> _pickAndUploadStory() async {
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    final choice = await showModalBottomSheet<_PickChoice>(
      context: context,
      backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.camera_alt,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Photo - Camera',
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
              ),
              onTap: () => Navigator.pop(
                ctx,
                _PickChoice(ImageSource.camera, isVideo: false),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.photo_library,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Photo - Gallery',
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
              ),
              onTap: () => Navigator.pop(
                ctx,
                _PickChoice(ImageSource.gallery, isVideo: false),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.videocam,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Video - Camera',
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
              ),
              onTap: () => Navigator.pop(
                ctx,
                _PickChoice(ImageSource.camera, isVideo: true),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.video_library,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Video - Gallery',
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
              ),
              onTap: () => Navigator.pop(
                ctx,
                _PickChoice(ImageSource.gallery, isVideo: true),
              ),
            ),
          ],
        ),
      ),
    );

    if (choice == null) return;

    XFile? picked;
    if (choice.isVideo) {
      picked = await _picker.pickVideo(
        source: choice.source,
        maxDuration: const Duration(seconds: 60),
      );
    } else {
      picked = await _picker.pickImage(source: choice.source, imageQuality: 85);
    }

    if (picked == null) return;

    await _uploadStoryFile(File(picked.path));
  }

  Future<void> _uploadStoryFile(File file) async {
    setState(() => _uploading = true);

    try {
      final uri = Uri.parse(ApiConstants.uploadStory);
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_auth.authHeader);

      final ext = file.path.split('.').last.toLowerCase();
      MediaType? contentType;
      const imageExts = {
        'jpg': 'jpeg',
        'jpeg': 'jpeg',
        'png': 'png',
        'webp': 'webp',
      };
      const videoExts = {'mp4': 'mp4', 'mov': 'quicktime', 'mkv': 'x-matroska'};

      if (imageExts.containsKey(ext)) {
        contentType = MediaType('image', imageExts[ext]!);
      } else if (videoExts.containsKey(ext)) {
        contentType = MediaType('video', videoExts[ext]!);
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'media',
          file.path,
          contentType: contentType,
        ),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode != 201) {
        throw Exception(
          'Upload failed (${response.statusCode}): ${response.body}',
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Status uploaded!')));

      _fetchStories();
    } catch (e) {
      debugPrint('Story upload error: $e');
      if (!mounted) return;

      String errorMsg = e.toString();
      final msg = errorMsg.toLowerCase();
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('connection failed') ||
          msg.contains('unreachable')) {
        errorMsg = "Please check your internet connection";
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to upload. Please try again.: $errorMsg'),
        ),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: Stack(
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
                child: Container(color: Colors.black.withValues(alpha: 0.78)),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          'Status',
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        if (_isCreator)
                          GestureDetector(
                            onTap: _uploading ? null : _pickAndUploadStory,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: _uploading
                                  ? SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                    )
                                  : Icon(
                                      Icons.camera_alt_outlined,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: _loading
                          ? Center(
                              child: CircularProgressIndicator(
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            )
                          : _error != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.grey
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton(
                                    onPressed: _fetchStories,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _fetchStories,
                              child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: [
                                  if (_isCreator ||
                                      (_myGroup != null &&
                                          _myGroup!.stories.isNotEmpty))
                                    GestureDetector(
                                      onTap: () {
                                        if (_myGroup != null) {
                                          _openStoryGroup(_myGroup!);
                                        } else if (!_uploading && _isCreator) {
                                          _pickAndUploadStory();
                                        }
                                      },
                                      onLongPress: (_uploading || !_isCreator)
                                          ? null
                                          : _pickAndUploadStory,
                                      child: _myStatusTile(isDark),
                                    ),
                                  if (_isCreator ||
                                      (_myGroup != null &&
                                          _myGroup!.stories.isNotEmpty))
                                    const SizedBox(height: 22),
                                  if (_recentGroups.isNotEmpty) ...[
                                    Text(
                                      'Recent Updates',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.grey
                                            : Colors.grey.shade700,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    ..._recentGroups.map(
                                      (group) => GestureDetector(
                                        onTap: () => _openStoryGroup(group),
                                        child: _storyTile(
                                          group,
                                          viewed: false,
                                          isDark: isDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (_viewedGroups.isNotEmpty) ...[
                                    Text(
                                      'Viewed Updates',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.grey
                                            : Colors.grey.shade700,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    ..._viewedGroups.map(
                                      (group) => GestureDetector(
                                        onTap: () => _openStoryGroup(group),
                                        child: _storyTile(
                                          group,
                                          viewed: true,
                                          isDark: isDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (!_isCreator &&
                                      _recentGroups.isEmpty &&
                                      _viewedGroups.isEmpty &&
                                      _myGroup == null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 40),
                                      child: Center(
                                        child: Text(
                                          'No Status',
                                          style: TextStyle(
                                            color: isDark
                                                ? Colors.grey
                                                : Colors.grey.shade600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_isCreator && _myGroup == null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 30),
                                      child: Center(
                                        child: Text(
                                          'No stories uploaded yet. Tap above to add a story.',
                                          style: TextStyle(
                                            color: isDark
                                                ? Colors.grey
                                                : Colors.grey.shade600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _myStatusTile(bool isDark) {
    final hasMyStory = _myGroup != null && _myGroup!.stories.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: hasMyStory
                      ? const LinearGradient(
                          colors: [Color(0xff00F5A0), Color(0xffFFD700)],
                        )
                      : null,
                ),
                child: Obx(() {
                  final url = _auth.avatarUrl.value;
                  return CircleAvatar(
                    radius: 28,
                    backgroundColor: isDark
                        ? Colors.grey.shade900
                        : Colors.grey.shade300,
                    backgroundImage: url.isNotEmpty
                        ? CachedNetworkImageProvider(
                            url,
                            cacheManager: storyMediaCacheManager,
                          )
                        : null,
                    child: url.isEmpty
                        ? Icon(
                            Icons.person,
                            color: isDark
                                ? Colors.white54
                                : Colors.grey.shade700,
                            size: 30,
                          )
                        : null,
                  );
                }),
              ),
              if (_isCreator)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xff00F5A0),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? Colors.black : Colors.white,
                        width: 2,
                      ),
                    ),
                    child: const Icon(Icons.add, color: Colors.black, size: 14),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Status',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasMyStory
                      ? _timeAgo(_myGroup!.latestCreatedAt)
                      : 'Tap to add status update',
                  style: TextStyle(
                    color: isDark ? Colors.grey : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          if (hasMyStory && _isCreator)
            GestureDetector(
              onTap: _uploading ? null : _pickAndUploadStory,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.add,
                  color: isDark ? Colors.white : Colors.black87,
                  size: 18,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _storyTile(
    UserStoryGroup group, {
    required bool viewed,
    required bool isDark,
  }) {
    final count = group.stories.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (count > 1)
                  CustomPaint(
                    size: const Size(62, 62),
                    painter: StorySegmentRingPainter(
                      segmentCount: count,
                      color: viewed
                          ? Colors.grey.shade700
                          : const Color(0xff00F5A0),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: (viewed || count > 1)
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xff00F5A0), Color(0xffFFD700)],
                          ),
                    color: viewed
                        ? Colors.grey.shade700
                        : (count > 1 ? Colors.transparent : null),
                  ),
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: isDark
                        ? Colors.grey.shade900
                        : Colors.grey.shade300,
                    backgroundImage:
                        (group.avatarUrl != null && group.avatarUrl!.isNotEmpty)
                        ? CachedNetworkImageProvider(
                            group.avatarUrl!,
                            cacheManager: storyMediaCacheManager,
                          )
                        : null,
                    child: (group.avatarUrl == null || group.avatarUrl!.isEmpty)
                        ? Icon(
                            Icons.person,
                            color: isDark
                                ? Colors.white54
                                : Colors.grey.shade700,
                            size: 28,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.displayName,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _timeAgo(group.latestCreatedAt),
                  style: TextStyle(
                    color: isDark ? Colors.grey : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          if (!viewed)
            Container(
              height: 10,
              width: 10,
              decoration: const BoxDecoration(
                color: Color(0xff00F5A0),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _PickChoice {
  final ImageSource source;
  final bool isVideo;
  _PickChoice(this.source, {required this.isVideo});
}
