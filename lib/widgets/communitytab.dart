import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/controllers/community_controller.dart';
import '../core/controllers/auth_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../model/community_model.dart';
import '../screens/communities/community_detail_screen.dart';
import '../screens/communities/create_community_sheet.dart';
import 'full_screen_image_viewer.dart';

class Communitytab extends StatefulWidget {
  final double? fabBottom;
  final bool? isDark;
  const Communitytab({super.key, this.fabBottom, this.isDark});

  @override
  State<Communitytab> createState() => _CommunitytabState();
}

class _CommunitytabState extends State<Communitytab> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.find<CommunityController>().fetchCommunities();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openCreateSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreateCommunitySheet(),
    );
  }

  void _openDetail(CommunityModel community) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityDetailScreen(community: community),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : (widget.isDark ?? true);

      return GetBuilder<CommunityController>(
        init: Get.find<CommunityController>(),
        builder: (ctrl) {
          return Stack(
            children: [
              RefreshIndicator(
                color: const Color(0xff00F5A0),
                backgroundColor: isDark
                    ? const Color(0xff111111)
                    : Colors.white,
                onRefresh: ctrl.fetchCommunities,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // ── Search bar ─────────────────────────────────
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                        child: _searchBar(isDark),
                      ),
                    ),

                    // ── My Communities ─────────────────────────────
                    Obx(() {
                      final mine = ctrl.myCommunities;
                      if (mine.isEmpty)
                        return const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        );
                      return SliverToBoxAdapter(
                        child: _myCommunitiesSection(mine, ctrl, isDark),
                      );
                    }),

                    // ── Divider ─────────────────────────────────────
                    Obx(() {
                      final mine = ctrl.myCommunities;
                      if (mine.isEmpty)
                        return const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        );
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Divider(
                            color: isDark
                                ? Colors.white10
                                : Colors.grey.shade300,
                            height: 1,
                          ),
                        ),
                      );
                    }),

                    // ── Discover header ─────────────────────────────
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Row(
                          children: [
                            Text(
                              'Discover',
                              style: TextStyle(
                                color: isDark ? Colors.white : Colors.black87,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Obx(
                              () => ctrl.isLoading.value
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xff00F5A0),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Community list ──────────────────────────────
                    Obx(() {
                      if (ctrl.isLoading.value && ctrl.communities.isEmpty) {
                        return SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (_, __) => _shimmerCard(isDark),
                            childCount: 5,
                          ),
                        );
                      }

                      final filtered = ctrl.communities.where((c) {
                        if (_searchQuery.isEmpty) return true;
                        final q = _searchQuery.toLowerCase();
                        return c.name.toLowerCase().contains(q) ||
                            c.description.toLowerCase().contains(q) ||
                            c.category.toLowerCase().contains(q);
                      }).toList();

                      if (filtered.isEmpty) {
                        return SliverToBoxAdapter(child: _emptyState(isDark));
                      }

                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) =>
                              _communityCard(filtered[i], ctrl, isDark),
                          childCount: filtered.length,
                        ),
                      );
                    }),

                    const SliverToBoxAdapter(child: SizedBox(height: 155)),
                  ],
                ),
              ),

              // ── FAB — Create Community ──────────────────────────
              Positioned(
                bottom: widget.fabBottom ?? 100,
                right: 16,
                child: Obx(() {
                  final authCtrl = Get.find<AuthController>();
                  final isCreator =
                      authCtrl.role.value.toLowerCase().trim() == 'creator';
                  return isCreator
                      ? _createFab(isDark)
                      : const SizedBox.shrink();
                }),
              ),
            ],
          );
        },
      );
    });
  }

  // ── Search bar ─────────────────────────────────────────────────
  Widget _searchBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.grey.shade300,
        ),
      ),
      child: TextField(
        controller: _searchCtrl,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontSize: 15,
        ),
        onChanged: (v) => setState(() => _searchQuery = v.trim()),
        decoration: InputDecoration(
          hintText: 'Search communities...',
          hintStyle: TextStyle(
            color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: isDark ? Colors.grey : Colors.grey.shade600,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? GestureDetector(
                  onTap: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                  child: Icon(
                    Icons.clear_rounded,
                    color: isDark ? Colors.grey : Colors.grey.shade600,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 10,
          ),
        ),
      ),
    );
  }

  // ── My Communities horizontal section ──────────────────────────
  Widget _myCommunitiesSection(
    List<CommunityModel> mine,
    CommunityController ctrl,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Text(
            'My Communities',
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: mine.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (_, i) => _communityAvatar(mine[i], isDark),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _communityAvatar(CommunityModel c, bool isDark) {
    final url = c.avatar;
    final initial = c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C';

    return GestureDetector(
      onTap: () => _openDetail(c),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xff1A2A22) : Colors.grey.shade200,
              border: Border.all(color: const Color(0xff00F5A0), width: 2.5),
            ),
            child: url.isNotEmpty
                ? ClipOval(
                    child: Image.network(
                      url,
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      loadingBuilder: (_, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xff00F5A0),
                          ),
                        );
                      },
                    ),
                  )
                : Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 66,
            child: Text(
              c.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.grey.shade700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Community card ──────────────────────────────────────────────
  Widget _communityCard(
    CommunityModel c,
    CommunityController ctrl,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () => _openDetail(c),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.shade300,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Avatar ───────────────────────────────────────
              _cardAvatar(c, isDark),
              const SizedBox(width: 14),

              // ── Info ─────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.name,
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (ctrl.isOwner(c))
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xff00F5A0,
                              ).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Admin',
                              style: TextStyle(
                                color: Color(0xff00F5A0),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Description
                    if (c.description.isNotEmpty)
                      Text(
                        c.description,
                        style: TextStyle(
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                          fontSize: 12,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 8),

                    // Member count + category
                    Row(
                      children: [
                        Icon(
                          Icons.people_rounded,
                          color: isDark
                              ? Colors.grey.shade500
                              : Colors.grey.shade600,
                          size: 13,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_formatCount(c.memberCount)} members',
                          style: TextStyle(
                            color: isDark
                                ? Colors.grey.shade500
                                : Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                        if (c.category.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            '•',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _categoryChip(c.category),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // ── Join/Joined button ────────────────────────────
              Obx(() {
                final loading = ctrl.isActionLoading.value == c.id;
                return _joinButton(c, ctrl, loading, isDark);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardAvatar(CommunityModel c, bool isDark) {
    final url = c.avatar;
    final initial = c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C';
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.grey.shade300,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isNotEmpty
          ? GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullScreenImageViewer(
                      imageUrl: url,
                      tag: 'community-avatar-${c.id}',
                      title: c.name,
                    ),
                  ),
                );
              },
              child: Hero(
                tag: 'community-avatar-${c.id}',
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: _categoryColor(c.category).withValues(alpha: 0.2),
                    child: Center(
                      child: Text(
                        initial,
                        style: TextStyle(
                          color: _categoryColor(c.category),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  loadingBuilder: (_, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xff00F5A0),
                      ),
                    );
                  },
                ),
              ),
            )
          : Container(
              color: _categoryColor(c.category).withValues(alpha: 0.2),
              child: Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    color: _categoryColor(c.category),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _joinButton(
    CommunityModel c,
    CommunityController ctrl,
    bool loading,
    bool isDark,
  ) {
    if (ctrl.isOwner(c)) {
      return const SizedBox.shrink();
    }
    if (loading) {
      return const SizedBox(
        height: 30,
        width: 30,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Color(0xff00F5A0),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        if (c.isJoined) {
          ctrl.leaveCommunity(c.id);
        } else {
          ctrl.joinCommunity(c.id);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: c.isJoined
              ? (isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.grey.shade200)
              : const Color(0xff00F5A0),
          borderRadius: BorderRadius.circular(10),
          border: c.isJoined
              ? Border.all(
                  color: isDark ? Colors.white12 : Colors.grey.shade300,
                )
              : Border.all(color: Colors.transparent),
        ),
        child: Text(
          c.isJoined ? 'Joined' : 'Join',
          style: TextStyle(
            color: c.isJoined
                ? (isDark ? Colors.white70 : Colors.black87)
                : Colors.black,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ── Empty state ────────────────────────────────────────────────
  Widget _emptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xff00F5A0).withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.groups_rounded,
              color: Color(0xff00F5A0),
              size: 48,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _searchQuery.isEmpty
                ? 'No communities found.'
                : 'No results for "$_searchQuery"',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isEmpty
                ? 'Be the first to create a community or pull down to refresh.'
                : 'Try different keywords.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ── Create FAB ─────────────────────────────────────────────────
  Widget _createFab(bool isDark) {
    return GestureDetector(
      onTap: _openCreateSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff00F5A0), Color(0xff00C97D)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff00F5A0).withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, color: Colors.black, size: 20),
            SizedBox(width: 6),
            Text(
              'New Community',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Shimmer loading card ───────────────────────────────────────
  Widget _shimmerCard(bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          _shimmerBox(width: 54, height: 54, radius: 14, isDark: isDark),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _shimmerBox(height: 14, radius: 6, isDark: isDark),
                const SizedBox(height: 8),
                _shimmerBox(
                  height: 11,
                  radius: 6,
                  widthFactor: 0.7,
                  isDark: isDark,
                ),
                const SizedBox(height: 8),
                _shimmerBox(
                  height: 10,
                  radius: 6,
                  widthFactor: 0.45,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _shimmerBox(width: 58, height: 34, radius: 10, isDark: isDark),
        ],
      ),
    );
  }

  Widget _shimmerBox({
    double? width,
    required double height,
    required double radius,
    double widthFactor = 1.0,
    required bool isDark,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = width ?? constraints.maxWidth * widthFactor;
        return Container(
          width: w,
          height: height,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(radius),
          ),
        );
      },
    );
  }

  // ── Helpers ────────────────────────────────────────────────────
  Widget _categoryChip(String category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: _categoryColor(category).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        category,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: _categoryColor(category),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Color _categoryColor(String category) {
    const map = {
      'technology': Color(0xff4CFFCF),
      'tech': Color(0xff4CFFCF),
      'music': Color(0xffFF6AC2),
      'art': Color(0xffFFAA33),
      'design': Color(0xffFFAA33),
      'gaming': Color(0xff7C3AED),
      'fitness': Color(0xffFF4D6D),
      'education': Color(0xff3B82F6),
      'business': Color(0xffF59E0B),
      'food': Color(0xffEF4444),
      'travel': Color(0xff10B981),
      'sports': Color(0xffF97316),
      'science': Color(0xff6366F1),
      'entertainment': Color(0xffEC4899),
      'lifestyle': Color(0xff14B8A6),
    };
    final key = category.toLowerCase();
    for (final k in map.keys) {
      if (key.contains(k)) return map[k]!;
    }
    return const Color(0xff00F5A0);
  }

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }
}
