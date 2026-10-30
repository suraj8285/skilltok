import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/controllers/community_controller.dart';
import '../../model/community_model.dart';
import '../../widgets/full_screen_image_viewer.dart';
import 'community_chat_screen.dart';
import 'edit_community_sheet.dart';


class CommunityDetailScreen extends StatefulWidget {
  final CommunityModel community;

  const CommunityDetailScreen({super.key, required this.community});

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  late CommunityModel _community;
  List<Map<String, dynamic>> _members = [];
  bool _membersLoading = true;

  late final CommunityController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = Get.isRegistered<CommunityController>()
        ? Get.find<CommunityController>()
        : Get.put(CommunityController());
    _community = widget.community;
    _loadCommunityData();
  }

  Future<void> _loadCommunityData() async {
    final details = await _ctrl.fetchCommunityDetails(_community.id);
    if (details != null && mounted) {
      setState(() => _community = details);
    }
    await _loadMembers();
  }

  Future<void> _loadMembers() async {
    final members = await _ctrl.getCommunityMembers(_community.id);
    if (mounted) {
      setState(() {
        _members = members;
        _membersLoading = false;
      });
    }
  }

  Future<void> _toggleJoin() async {
    if (_community.isJoined) {
      await _ctrl.leaveCommunity(_community.id);
    } else {
      await _ctrl.joinCommunity(_community.id);
    }
    // Refresh local state from controller
    final updated = _ctrl.communities.firstWhereOrNull(
      (c) => c.id == _community.id,
    );
    if (updated != null && mounted) {
      setState(() => _community = updated);
    }
    // Refresh members list
    await _loadMembers();
  }

  Future<void> _openEditSheet() async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditCommunitySheet(community: _community),
    );

    if (updated == true && mounted) {
      // Refresh local state from controller
      final refreshed = _ctrl.communities.firstWhereOrNull(
        (c) => c.id == _community.id,
      );
      if (refreshed != null) {
        setState(() => _community = refreshed);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xff1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete Community?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'This action cannot be undone. Are you sure?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xffFF4C6A),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ok = await _ctrl.deleteCommunity(_community.id);
      if (ok && mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = _ctrl.isOwner(_community);
    debugPrint('👥 Community Details - isOwner: $isOwner (Community ownerId: "${_community.ownerId}", myUserId: "${_ctrl.myUserId}")');

    return Scaffold(
      backgroundColor: Colors.black,
      body: CustomScrollView(
        slivers: [
          // ── App Bar / Header ─────────────────────────────────
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: const Color(0xff111111),
            leading: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white, size: 18),
              ),
            ),
            actions: [
              if (isOwner)
                PopupMenuButton<String>(
                  color: const Color(0xff1A1A1A),
                  elevation: 10,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  onSelected: (v) {
                    if (v == 'delete') _confirmDelete();
                    if (v == 'edit') _openEditSheet();
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, color: Colors.white70),
                          SizedBox(width: 8),
                          Text('Edit Details',
                              style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, color: Color(0xffFF4C6A)),
                          SizedBox(width: 8),
                          Text('Delete Community',
                              style: TextStyle(color: Color(0xffFF4C6A))),
                        ],
                      ),
                    ),
                  ],
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.more_vert_rounded,
                        color: Colors.white, size: 20),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Background gradient
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xff003D2B), Color(0xff0D0D0D)],
                      ),
                    ),
                  ),
                  // Avatar + info overlay
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.85),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          _avatar(_community, radius: 40),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _community.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    if (_community.category.isNotEmpty) ...[
                                      _categoryChip(_community.category),
                                      const SizedBox(width: 8),
                                    ],
                                    Icon(Icons.people_rounded,
                                        color: Colors.grey.shade400, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${_community.memberCount} members',
                                      style: TextStyle(
                                          color: Colors.grey.shade400,
                                          fontSize: 13),
                                    ),
                                  ],
                                ),
                              ],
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

          // ── Body ─────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Chat Room & Join/Leave controls ──────────
                  Obx(() {
                    final loading = _ctrl.isActionLoading.value == _community.id;
                    final joinedOrOwner = _community.isJoined || isOwner;

                    return Column(
                      children: [
                        if (joinedOrOwner) ...[
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xff00F5A0),
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CommunityChatScreen(
                                      community: _community,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                              label: const Text(
                                'Open Chat Room',
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (!isOwner) ...[
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withOpacity(0.08),
                                foregroundColor: Colors.white70,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(color: Colors.white10),
                                ),
                                elevation: 0,
                              ),
                              onPressed: loading ? null : _toggleJoin,
                              icon: loading
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      _community.isJoined
                                          ? Icons.logout_rounded
                                          : Icons.group_add_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                _community.isJoined ? 'Leave Community' : 'Join Community',
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ],
                    );
                  }),

                  // ── Description ──────────────────────────────
                  if (_community.description.isNotEmpty) ...[
                    const Text(
                      'About',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _community.description,
                      style: TextStyle(
                        color: Colors.grey.shade300,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // ── Members ───────────────────────────────────
                  Row(
                    children: [
                      const Text(
                        'Members',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xff00F5A0).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _membersLoading
                              ? '...'
                              : _members.length.toString(),
                          style: const TextStyle(
                            color: Color(0xff00F5A0),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),

          // ── Members list ──────────────────────────────────────
          if (_membersLoading)
            const SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(color: Color(0xff00F5A0)),
                ),
              ),
            )
          else if (_members.isEmpty)
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No members found.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _memberTile(_members[i]),
                childCount: _members.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 60)),
        ],
      ),
    );
  }

  Widget _memberTile(Map<String, dynamic> member) {
    final avatarUrl = (member['avatar_url'] ??
            member['avatarUrl'] ??
            member['avatar'] ??
            '')
        .toString();
    final name = (member['name'] ?? member['username'] ?? 'User').toString();
    final username =
        (member['username'] ?? member['name'] ?? '').toString();
    final role = (member['membership_role'] ??
            member['membershipRole'] ??
            member['role'] ??
            '')
        .toString();
    final isOwnerM = role == 'owner' ||
        member['id']?.toString() == _community.ownerId;
    final memberId = (member['id'] ?? member['userId'] ?? member['user_id'] ?? '').toString();
    final isAdminM = role.toLowerCase() == 'admin';
    final isOwner = _ctrl.isOwner(_community);
    final canManageRole = isOwner && memberId != _ctrl.myUserId;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Colors.grey.shade800,
            backgroundImage:
                avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
            child: avatarUrl.isEmpty
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'U',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14),
                ),
                if (username.isNotEmpty && username != name)
                  Text(
                    '@$username',
                    style: TextStyle(
                        color: Colors.grey.shade500, fontSize: 12),
                  ),
              ],
            ),
          ),
          // Role Badges
          if (isOwnerM)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xff00F5A0).withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Owner',
                style: TextStyle(
                  color: Color(0xff00F5A0),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else if (isAdminM)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Admin',
                style: TextStyle(
                  color: Colors.blueAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

          // Role Management (Three Dots Popup Menu)
          if (canManageRole) ...[
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
              color: const Color(0xff1A1A1A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onSelected: (val) async {
                final success = await _ctrl.changeMemberRole(_community.id, memberId, val);
                if (success) {
                  _loadMembers();
                }
              },
              itemBuilder: (_) => [
                if (!isAdminM)
                  const PopupMenuItem(
                    value: 'admin',
                    child: Text('Make Admin', style: TextStyle(color: Colors.white)),
                  )
                else
                  const PopupMenuItem(
                    value: 'member',
                    child: Text('Dismiss as Admin', style: TextStyle(color: Colors.white)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _avatar(CommunityModel c, {double radius = 28}) {
    final url = c.avatar;
    final initial = c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C';
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xff00F5A0), width: 2),
      ),
      child: Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey.shade800,
        ),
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
                  child: ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: url,
                      width: radius * 2,
                      height: radius * 2,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xff00F5A0),
                        ),
                      ),
                      errorWidget: (context, url, error) => Center(
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: radius * 0.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: radius * 0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _categoryChip(String category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xff00F5A0).withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        category,
        style: const TextStyle(
          color: Color(0xff00F5A0),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
