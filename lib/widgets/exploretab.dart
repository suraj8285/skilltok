import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import '../provider/explore_provider.dart';
import '../model/explore_models.dart';
import 'package:get/get.dart';
import '../core/controllers/like_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../screens/mainapp/video_reel_screen.dart';
import '../screens/mainapp/profile_screen.dart';

class ExploreTab extends ConsumerStatefulWidget {
  const ExploreTab({super.key});

  @override
  ConsumerState<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends ConsumerState<ExploreTab> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final state = ref.read(exploreProvider);
      if (state.isSearching) {
        ref
            .read(exploreProvider.notifier)
            .search(_searchController.text, isLoadMore: true);
      } else {
        ref.read(exploreProvider.notifier).fetchExploreFeed();
      }
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      ref.read(exploreProvider.notifier).search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreProvider);
    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    return Column(
      children: [
        // 🔍 Search Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Container(
            height: 45,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: isDark ? null : Border.all(color: Colors.grey.shade300),
            ),
            child: TextField(
              controller: _searchController,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 16,
              ),
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: "Search creators or videos",
                hintStyle: TextStyle(
                  color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
                  fontSize: 16,
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
                  size: 22,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear,
                          color: isDark ? Colors.grey : Colors.grey.shade700,
                          size: 20,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(exploreProvider.notifier).search('');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ),

        // 🏷️ Horizontal Interests Row
        if (state.interests.isNotEmpty)
          Container(
            height: 40,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: state.interests.length,
              itemBuilder: (context, index) {
                final interest = state.interests[index];
                final isSelected = _searchController.text == interest.name;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _searchController.text = interest.name;
                    });
                    ref.read(exploreProvider.notifier).search(interest.name);
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? Colors.white : Colors.black87)
                          : (isDark
                                ? Colors.grey.shade900
                                : Colors.grey.shade100),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? Colors.white24 : Colors.grey.shade300,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        interest.name,
                        style: TextStyle(
                          color: isSelected
                              ? (isDark ? Colors.black : Colors.white)
                              : (isDark ? Colors.white : Colors.black87),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

        Expanded(
          child: RefreshIndicator(
            onRefresh: () async {
              if (state.isSearching) {
                await ref
                    .read(exploreProvider.notifier)
                    .search(_searchController.text);
              } else {
                await ref
                    .read(exploreProvider.notifier)
                    .fetchExploreFeed(isRefresh: true);
              }
            },
            child: state.isSearching
                ? _buildSearchResults(state, isDark)
                : _buildGeneralFeed(state),
          ),
        ),
      ],
    );
  }

  Widget _buildGeneralFeed(ExploreState state) {
    if (state.exploreVideos.isEmpty && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(1),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
        childAspectRatio: 9 / 16,
      ),
      itemCount: state.exploreVideos.length + (state.hasMoreExplore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == state.exploreVideos.length) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final video = state.exploreVideos[index];
        return _VideoGridItem(
          video: video,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => VideoReelScreen(
                  videos: state.exploreVideos.map((v) => v.toMap()).toList(),
                  initialIndex: index,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSearchResults(ExploreState state, bool isDark) {
    if (state.searchVideos.isEmpty &&
        state.searchCreators.isEmpty &&
        state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.searchVideos.isEmpty &&
        state.searchCreators.isEmpty &&
        !state.isLoading) {
      return Center(
        child: Text(
          "No results found",
          style: TextStyle(
            color: isDark ? Colors.white70 : Colors.grey.shade600,
          ),
        ),
      );
    }

    return ListView(
      controller: _scrollController,
      children: [
        if (state.searchCreators.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              "Creators",
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(
            height: 150,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: state.searchCreators.length,
              itemBuilder: (context, index) {
                final creator = state.searchCreators[index];
                return _CreatorItem(creator: creator, isDark: isDark);
              },
            ),
          ),
        ],
        if (state.searchVideos.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              "Videos",
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(1),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
              childAspectRatio: 9 / 16,
            ),
            itemCount: state.searchVideos.length,
            itemBuilder: (context, index) {
              final video = state.searchVideos[index];
              return _VideoGridItem(
                video: video,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => VideoReelScreen(
                        videos: state.searchVideos
                            .map((v) => v.toMap())
                            .toList(),
                        initialIndex: index,
                      ),
                    ),
                  );
                },
              );
            },
          ),
          if (state.hasMoreSearch)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ],
    );
  }
}

class _VideoGridItem extends StatelessWidget {
  final ExploreVideo video;
  final VoidCallback onTap;
  const _VideoGridItem({required this.video, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasValidUrl =
        video.thumbnailUrl.startsWith('http://') ||
        video.thumbnailUrl.startsWith('https://');
    final likeCtrl = Get.find<LikeController>();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          image: hasValidUrl
              ? DecorationImage(
                  image: NetworkImage(video.thumbnailUrl),
                  fit: BoxFit.cover,
                )
              : null,
        ),
        child: Stack(
          children: [
            Positioned(
              bottom: 4,
              left: 4,
              child: Row(
                children: [
                  Obx(() {
                    final isLiked =
                        likeCtrl.likedStatus[video.id] ??
                        (video.isLiked == true);
                    return Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      color: Colors.white,
                      size: 14,
                    );
                  }),
                  const SizedBox(width: 4),
                  Obx(() {
                    final currentLikes =
                        likeCtrl.likeCounts[video.id] ?? video.likeCount;
                    return Text(
                      _formatCount(currentLikes),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}

class _CreatorItem extends StatelessWidget {
  final ExploreCreator creator;
  final bool isDark;
  const _CreatorItem({required this.creator, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProfileScreen(userId: creator.id)),
        );
      },
      child: Container(
        width: 100,
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundImage:
                  (creator.avatarUrl.startsWith('http://') ||
                      creator.avatarUrl.startsWith('https://'))
                  ? NetworkImage(creator.avatarUrl)
                  : null,
              backgroundColor: Colors.grey.shade800,
              child:
                  (creator.avatarUrl.startsWith('http://') ||
                      creator.avatarUrl.startsWith('https://'))
                  ? null
                  : Text(
                      creator.username.isNotEmpty
                          ? creator.username[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              creator.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
