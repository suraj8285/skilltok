import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import '../../core/controllers/auth_controller.dart';
import '../../provider/video_provider.dart';
import '../mainapp/video_reel_screen.dart';

class FavoritesTab extends ConsumerStatefulWidget {
  final TabController tabController;
  const FavoritesTab({super.key, required this.tabController});

  @override
  ConsumerState<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends ConsumerState<FavoritesTab> {
  bool _postsLoading = false;
  List<Map<String, dynamic>> _userPosts = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchFavorites();
  }

  Future<void> _fetchFavorites({bool isPullToRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      if (!isPullToRefresh) {
        _postsLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final auth = Get.find<AuthController>();
      final service = ref.read(videoServiceProvider);
      final rawPosts = await service.getMyLikes(auth.token.value);
      if (mounted) {
        final List<Map<String, dynamic>> parsedList = [];
        for (var item in rawPosts) {
          if (item is Map) {
            if (item['video'] is Map) {
              parsedList.add(Map<String, dynamic>.from(item['video'] as Map));
            } else {
              parsedList.add(Map<String, dynamic>.from(item));
            }
          }
        }
        setState(() {
          _userPosts = parsedList;
          _postsLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching favorites: $e");
      if (mounted) {
        setState(() {
          final msg = e.toString().toLowerCase();
          if (msg.contains('socketexception') ||
              msg.contains('network') ||
              msg.contains('connection failed') ||
              msg.contains('unreachable')) {
            _errorMessage = "Please check your internet connection";
          } else {
            _errorMessage = e.toString();
          }
          _postsLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_postsLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: CircularProgressIndicator(color: Color(0xff00F5A0)),
        ),
      );
    }

    Widget content;
    if (_errorMessage != null) {
      content = SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Failed to load favorites",
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _fetchFavorites,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff00F5A0),
                      foregroundColor: Colors.black,
                    ),
                    child: const Text("Retry"),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (_userPosts.isEmpty) {
      content = const SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: 300,
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text(
                "No posts yet",
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            ),
          ),
        ),
      );
    } else {
      content = GridView.builder(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 120),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _userPosts.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 0.8,
        ),
        itemBuilder: (context, index) {
          final post = _userPosts[index];
          final img =
              (post['thumbnail_url'] ??
                      post['thumbnailUrl'] ??
                      post['thumbnail'] ??
                      post['cover_url'] ??
                      post['coverUrl'] ??
                      post['image'] ??
                      post['image_url'] ??
                      '')
                  .toString();

          final likesRaw =
              post['like_count'] ??
              post['likes_count'] ??
              post['likesCount'] ??
              post['likes'] ??
              0;
          final likes = likesRaw.toString();

          return GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      VideoReelScreen(videos: _userPosts, initialIndex: index),
                ),
              );
              if (mounted) {
                _fetchFavorites(isPullToRefresh: true);
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: img.isNotEmpty
                        ? Image.network(
                            img,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(color: Colors.white10),
                          )
                        : Container(color: Colors.white10),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.5),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.favorite,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          likes,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchFavorites(isPullToRefresh: true),
      color: const Color(0xff00F5A0),
      backgroundColor: const Color(0xff1E1E1E),
      child: content,
    );
  }
}
