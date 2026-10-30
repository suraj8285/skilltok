import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'package:get/get.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/services/auth_service.dart';
import '../../api_Constant/api_Constant.dart';
import '../afterlogin/following_tab.dart';
import 'edit_profile_screen.dart';
import 'video_reel_screen.dart';
const String _kSkilltokLogoAsset = 'assets/skilltoklogo.jpg';

class ProfileScreen extends StatefulWidget {
  final String userId;
  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen> {
  late Future<Map<String, dynamic>> _profileFuture;

  List<Map<String, dynamic>> _userPosts = [];
  bool _postsLoading = true;

  // 0 = All, 1 = Photo, 2 = Reel
  int _postsTab = 0;

  List<Map<String, dynamic>> _userInterests = [];
  bool _interestsLoading = true;

  List<Map<String, dynamic>> _userHighlights = [];

  String _resolvedUserId = '';
  String _userRole = '';
  bool _roleResolved = false;
  bool _isAccountDeactivated = false;

  int _followerCount = 0;
  int _followingCount = 0;
  bool _countLoading = true;

  bool _isFollowingUser = false;
  bool _followLoading = false;

  bool _hasNetworkError = false;
  late AuthService _authService;

  static const _accent = Color(0xff00F5A0);
  static const _accent2 = Color(0xff00D9F5);

  @override
  void initState() {
    super.initState();
    _setupHttpClient();
    _profileFuture = _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _refresh();
    }
  }

  void _setupHttpClient() {
    HttpOverrides.global = _MyHttpOverrides();
    _authService = AuthService();
  }

  bool get _isSelf {
    final myId = Get.isRegistered<AuthController>() ? Get.find<AuthController>().userId.value : '';
    final target = _resolvedUserId.isNotEmpty ? _resolvedUserId : widget.userId;
    return widget.userId.isEmpty || target == myId;
  }

  bool get _isCurrentViewerCreator {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>().role.value.toLowerCase() == 'creator';
    }
    return false;
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    _hasNetworkError = false;

    try {
      final myUserId = Get.isRegistered<AuthController>()
          ? Get.find<AuthController>().userId.value
          : (prefs.getString('userId') ?? '');

      final isSelf = widget.userId.isEmpty || widget.userId == myUserId;

      Map<String, dynamic> result;
      if (isSelf) {
        if (token.isEmpty) {
          return _handleNetworkFailure(prefs);
        }
        result = await _authService.getMyProfile(token);
      } else {
        result = await _authService.getUserProfile(widget.userId, token);
      }

      if (result['expired'] == true) {
        await prefs.clear();
        if (mounted) Navigator.of(context).pushReplacementNamed('/login');
        throw Exception('Session expired. Please login again.');
      }

      if (result['success'] != true) {
        final msg = (result['data']?['message'] ?? 'Failed to load profile').toString();
        if (_looksLikeNetworkIssue(msg)) {
          return _handleNetworkFailure(prefs);
        }
        throw Exception(msg);
      }

      final data = result['data'];
      Map<String, dynamic> user;
      if (data is Map<String, dynamic> && data['user'] is Map<String, dynamic>) {
        user = data['user'] as Map<String, dynamic>;
      } else if (data is Map<String, dynamic> && data['creator'] is Map<String, dynamic>) {
        user = data['creator'] as Map<String, dynamic>;
      } else if (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>) {
        user = data['data'] as Map<String, dynamic>;
      } else {
        user = Map<String, dynamic>.from(data as Map);
      }

      _isAccountDeactivated = user['is_deactivated'] == true ||
          user['isDeactivated'] == true ||
          user['deactivated'] == true ||
          user['is_active'] == false ||
          user['isActive'] == false ||
          user['status'] == 'deactivated' ||
          user['status'] == 'inactive';

      _resolvedUserId = (user['_id'] ?? user['id'] ?? user['userId'] ?? widget.userId).toString();

      if (isSelf) {
        await prefs.setString('userId', _resolvedUserId);
        if (Get.isRegistered<AuthController>() && _resolvedUserId.isNotEmpty) {
          Get.find<AuthController>().userId.value = _resolvedUserId;
        }
        await prefs.setString('cachedProfile', jsonEncode(user));
        _userRole = _resolveRole(user, prefs);
        await prefs.setString('userRole', _userRole);
      } else {
        _userRole = (user['role'] ?? 'user').toString().toLowerCase();
        _isFollowingUser = user['is_following'] == true || user['isFollowing'] == true;
        _checkFollowStatus(_resolvedUserId, token);
      }
      _roleResolved = true;

      _loadFollowCount(_resolvedUserId);
      _userHighlights = _parseHighlights(user['highlights'] ?? user['storyHighlights'] ?? []);

      _loadUserPosts();
      _loadUserInterestsById(_resolvedUserId);

      return user;
    } on SocketException catch (_) {
      return _handleNetworkFailure(prefs);
    } catch (e) {
      if (_looksLikeNetworkIssue(e.toString())) {
        return _handleNetworkFailure(prefs);
      }
      rethrow;
    }
  }

  Future<void> _checkFollowStatus(String creatorId, String token) async {
    if (creatorId.isEmpty || token.isEmpty) return;
    try {
      final res = await http.get(
        Uri.parse(ApiConstants.followStatus(creatorId)),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (!mounted) return;
        setState(() {
          _isFollowingUser = data['following'] == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleFollowUser() async {
    if (_resolvedUserId.isEmpty || _followLoading) return;
    setState(() => _followLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    if (token.isEmpty) {
      if (mounted) setState(() => _followLoading = false);
      return;
    }

    final willFollow = !_isFollowingUser;
    setState(() {
      _isFollowingUser = willFollow;
      if (willFollow) {
        _followerCount++;
      } else {
        if (_followerCount > 0) _followerCount--;
      }
    });

    try {
      final endpoint = willFollow
          ? ApiConstants.follow(_resolvedUserId)
          : ApiConstants.unfollow(_resolvedUserId);
      final res = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode != 200 && res.statusCode != 201) {
        if (mounted) {
          setState(() {
            _isFollowingUser = !willFollow;
            if (willFollow) {
              if (_followerCount > 0) _followerCount--;
            } else {
              _followerCount++;
            }
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isFollowingUser = !willFollow;
          if (willFollow) {
            if (_followerCount > 0) _followerCount--;
          } else {
            _followerCount++;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  Future<void> _loadUserInterestsById(String userId) async {
    if (userId.isEmpty) {
      if (mounted) setState(() => _interestsLoading = false);
      return;
    }
    if (mounted) setState(() => _interestsLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final res = await http.get(
        Uri.parse(ApiConstants.userInterests(userId)),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        List rawList = [];
        if (decoded is Map && decoded['data'] is List) {
          rawList = decoded['data'] as List;
        } else if (decoded is List) {
          rawList = decoded;
        }

        final parsed = rawList.map<Map<String, dynamic>>((e) {
          final m = Map<String, dynamic>.from(e as Map);
          return {
            'id': (m['id'] ?? m['_id'] ?? '').toString(),
            'name': (m['name'] ?? m['title'] ?? 'Interest').toString(),
          };
        }).toList();

        if (!mounted) return;
        setState(() {
          _userInterests = parsed;
          _interestsLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() => _interestsLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _interestsLoading = false);
    }
  }

  bool _looksLikeNetworkIssue(String message) {
    final msg = message.toLowerCase();
    return msg.contains('socket') || msg.contains('network') || msg.contains('failed host lookup') || msg.contains('connection') || msg.contains('timeout') || msg.contains('unreachable');
  }

  Future<Map<String, dynamic>> _handleNetworkFailure(SharedPreferences prefs) async {
    _hasNetworkError = true;
    _postsLoading = false;
    _interestsLoading = false;
    _countLoading = false;

    _userRole = prefs.getString('userRole') ?? 'user';
    _roleResolved = true;
    _resolvedUserId = prefs.getString('userId') ?? widget.userId;

    final cachedJson = prefs.getString('cachedProfile');
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        return Map<String, dynamic>.from(jsonDecode(cachedJson) as Map);
      } catch (_) {}
    }
    return <String, dynamic>{};
  }

  String _resolveRole(Map<String, dynamic> user, SharedPreferences prefs) {
    final raw = (user['role'] ?? user['userType'] ?? user['user_type'] ?? user['accountType'] ?? user['account_type'] ?? prefs.getString('userRole') ?? 'user').toString().toLowerCase().trim();
    return raw == 'creator' ? 'creator' : 'user';
  }

  List<Map<String, dynamic>> _parseHighlights(dynamic raw) {
    if (raw is! List) return [];
    return raw.map<Map<String, dynamic>>((e) {
      if (e is Map) {
        final m = Map<String, dynamic>.from(e);
        return {
          'id': (m['id'] ?? m['_id'] ?? '').toString(),
          'title': (m['title'] ?? m['name'] ?? 'Highlight').toString(),
          'cover': (m['cover'] ?? m['coverUrl'] ?? m['cover_url'] ?? m['image'] ?? '').toString(),
        };
      }
      return {'id': e.toString(), 'title': e.toString(), 'cover': ''};
    }).toList();
  }

  Future<void> _loadFollowCount(String userId) async {
    if (userId.isEmpty) return;
    if (!mounted) return;
    setState(() => _countLoading = true);
    try {
      final res = await http.get(Uri.parse(ApiConstants.followCount(userId)));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (!mounted) return;
        setState(() {
          _followerCount = (data['follower_count'] ?? 0) as int;
          _followingCount = (data['following_count'] ?? 0) as int;
          _countLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() => _countLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _countLoading = false);
    }
  }

  Future<void> _loadUserPosts() async {
    if (_isAccountDeactivated) {
      if (mounted) {
        setState(() {
          _userPosts = [];
          _postsLoading = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _postsLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final targetId = _resolvedUserId.isNotEmpty ? _resolvedUserId : widget.userId;
      final myUserId = Get.isRegistered<AuthController>()
          ? Get.find<AuthController>().userId.value
          : (prefs.getString('userId') ?? '');
      final isSelf = targetId.isEmpty || targetId == myUserId;

      Map<String, dynamic> result;
      if (!isSelf && targetId.isNotEmpty) {
        result = await _authService.getUserVideos(targetId, token);
      } else {
        result = await _authService.getMyVideos(token);
      }

      if (result['success'] == true) {
        final data = result['data'];
        List rawList = [];
        if (data is Map && data['videos'] is List) {
          rawList = data['videos'] as List;
        } else if (data is Map && data['data'] is List) {
          rawList = data['data'] as List;
        } else if (data is List) {
          rawList = data;
        }

        final parsedVideos = rawList.map((v) => Map<String, dynamic>.from(v as Map)).toList();

        if (parsedVideos.isNotEmpty || !isSelf) {
          if (!mounted) return;
          setState(() {
            _userPosts = parsedVideos;
            _postsLoading = false;
          });
          return;
        }
      }

      final feedResult = await _authService.getMyVideos(token);
      if (feedResult['success'] == true) {
        final rawVideos = (feedResult['data']?['videos'] as List? ?? feedResult['data']?['data'] as List? ?? []);
        final filtered = rawVideos.map((v) => Map<String, dynamic>.from(v as Map)).where((v) {
          final videoUserId = v['user_id']?.toString() ?? '';
          final creatorId = v['creator_id']?.toString() ?? '';
          final authorId = v['author_id']?.toString() ?? '';
          final uid = v['uid']?.toString() ?? '';
          final userField = v['user'] is Map ? (v['user']['_id'] ?? v['user']['id'] ?? '').toString() : '';
          return videoUserId == targetId || creatorId == targetId || authorId == targetId || uid == targetId || userField == targetId;
        }).toList();

        if (!mounted) return;
        setState(() {
          _userPosts = filtered;
          _postsLoading = false;
        });
      } else {
        if (!mounted) return;
        setState(() => _postsLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _postsLoading = false);
    }
  }

  Future<void> _refresh() async {
    _resolvedUserId = '';
    setState(() {
      _profileFuture = _loadProfile();
      _postsLoading = true;
      _countLoading = true;
      _interestsLoading = true;
      _hasNetworkError = false;
    });
    await _profileFuture;
    if (mounted) setState(() {});
  }
  Future<void> refreshProfile() async => _refresh();

  void _showFollowingSheet({bool isFollowers = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FollowingListSheet(
        userId: _resolvedUserId,
        isFollowers: isFollowers,
      ),
    );
  }
  Widget _netImage(String url, {required double? width, required double? height, BoxFit fit = BoxFit.cover, BorderRadius? radius}) {
    Widget fallback = Image.asset(
      _kSkilltokLogoAsset,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: Colors.white10,
        alignment: Alignment.center,
        child: const Icon(Icons.image_not_supported_outlined, color: Colors.white24),
      ),
    );

    if (_hasNetworkError || url.isEmpty) {
      return radius != null ? ClipRRect(borderRadius: radius, child: fallback) : fallback;
    }

    final child = Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      // Optimization: cacheWidth/Height use karne se image decode size kam ho jata hai aur scroll smooth rehta hai
      cacheWidth: (width != null && width > 0 && width.isFinite) ? (width * 2).toInt() : null,
      errorBuilder: (_, __, ___) => fallback,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: width,
          height: height,
          child: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: _accent)),
        );
      },
    );
    return radius != null ? ClipRRect(borderRadius: radius, child: child) : child;
  }

  Widget _glass({required Widget child, EdgeInsetsGeometry? padding, BorderRadius? radius, Color? borderColor}) {
    final br = radius ?? BorderRadius.circular(20);
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.07),
                Colors.white.withValues(alpha: 0.03),
              ],
            ),
            borderRadius: br,
            border: Border.all(color: borderColor ?? Colors.white.withValues(alpha: 0.09)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 12)),
            ],
          ),
          child: Stack(
            children: [
              // soft sheen highlight along the top edge
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Colors.white.withValues(alpha: 0.35), Colors.transparent],
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff0A0A0A),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/background_skilltok.png',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: Container(color: Colors.black.withValues(alpha: 0.82)),
          ),
          Positioned(
            top: -60,
            left: -40,
            child: _glowBlob(_accent, 180),
          ),
          Positioned(
            top: 120,
            right: -60,
            child: _glowBlob(_accent2, 160),
          ),
          SafeArea(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _profileFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _loadingSplash();
                }
                if (snapshot.hasError) {
                  final isNetwork = _looksLikeNetworkIssue(snapshot.error.toString());
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: _glass(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isNetwork)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.asset(
                                  _kSkilltokLogoAsset,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.wifi_off_rounded, color: Colors.white70, size: 48),
                                ),
                              )
                            else
                              const Icon(Icons.error_outline, color: Colors.white70, size: 48),
                            const SizedBox(height: 14),
                            Text(
                              isNetwork ? "You're offline" : '${snapshot.error}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 14.5),
                            ),
                            const SizedBox(height: 18),
                            _profileButton(title: "Retry", icon: Icons.refresh_rounded, primary: true, onTap: _refresh),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final profile = snapshot.data ?? {};
                // Fade + slight upward slide as the profile settles in
                return _FadeSlideIn(child: _buildLayout(context, profile));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _glowBlob(Color color, double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: 0.18), Colors.transparent]),
        ),
      ),
    );
  }

  Widget _loadingSplash() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PulseLogo(accent: _accent, accent2: _accent2),
          const SizedBox(height: 18),
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: _accent)),
        ],
      ),
    );
  }

  Widget _buildLayout(BuildContext context, Map<String, dynamic> profile) {
    if (_isAccountDeactivated) {
      return _buildDeactivatedLayout(context, profile);
    }
    final isCreator = _userRole == 'creator';
    return isCreator ? _buildCreatorLayout(context, profile) : _buildUserLayout(context, profile);
  }

  Widget _buildDeactivatedLayout(BuildContext context, Map<String, dynamic> profile) {
    final username = (profile['username'] ?? '').toString();
    final displayName = username.isNotEmpty ? "@$username" : "Skilltok User";

    return RefreshIndicator(
      onRefresh: _refresh,
      color: _accent,
      backgroundColor: Colors.black,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              child: Column(
                children: [
                  _topHandle(),
                  const SizedBox(height: 16),
                  _buildBackButton(context),
                  _glass(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        // Instagram-style default grey profile picture
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.06),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1.5),
                          ),
                          child: Icon(
                            Icons.person_rounded,
                            size: 48,
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          displayName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Skilltok User",
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Stats Row (0 Posts | 0 Followers | 0 Following)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _statColumn("0", "Posts"),
                            _statDivider(),
                            _statColumn("0", "Followers"),
                            _statDivider(),
                            _statColumn("0", "Following"),
                          ],
                        ),
                        const SizedBox(height: 20),
                        // Disabled Action Button (Instagram-style "User Not Found")
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          ),
                          child: Center(
                            child: Text(
                              "User Not Found",
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 48),
                  // Instagram-style Empty Posts Section
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
                        ),
                        child: Icon(
                          Icons.camera_alt_outlined,
                          color: Colors.white.withValues(alpha: 0.4),
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "No Posts Yet",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          "When this user posts, you'll see their photos and videos here.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 13,
                            height: 1.4,
                          ),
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
    );
  }

  Widget _statColumn(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.5),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _statDivider() {
    return Container(
      height: 24,
      width: 1,
      color: Colors.white.withValues(alpha: 0.1),
    );
  }

  String _fullNameOf(Map<String, dynamic> profile) {
    final username = (profile['username'] ?? '').toString();
    return (profile['fullName'] ?? profile['full_name'] ?? profile['name'] ?? (username.isNotEmpty ? username : 'User')).toString();
  }

  String _avatarOf(Map<String, dynamic> profile) {
    return (profile['avatar'] ?? profile['avatarUrl'] ?? profile['avatar_url'] ?? profile['profileImage'] ?? profile['profile_image'] ?? '').toString();
  }

  Widget _topHandle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [_accent, _accent2]), borderRadius: BorderRadius.circular(4)),
        ),
      ],
    );
  }

  Widget _roleBadge(bool isCreator) {
    final color = isCreator ? _accent2 : _accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 10, spreadRadius: 0.5)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isCreator ? Icons.verified_rounded : Icons.person_rounded, size: 12, color: color),
          const SizedBox(width: 4),
          Text(isCreator ? "Creator" : "User", style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
        ],
      ),
    );
  }

  Widget _avatarCircle(String avatar, double diameter, {bool showBadge = false}) {
    final heroTag = 'profile_avatar_${_resolvedUserId.isNotEmpty ? _resolvedUserId : widget.userId}';

    final avatarCore = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [_accent, _accent2]),
        boxShadow: [
          BoxShadow(color: _accent.withValues(alpha: 0.4), blurRadius: 26, spreadRadius: 2),
          BoxShadow(color: _accent2.withValues(alpha: 0.18), blurRadius: 40, spreadRadius: 4),
          BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 8)),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xff0A0A0A)),
        child: CircleAvatar(
          radius: diameter / 2,
          backgroundColor: Colors.black,
          child: ClipOval(
            child: _netImage(avatar, width: diameter, height: diameter),
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: avatar.isNotEmpty ? () => _openProfileImageViewer(avatar, heroTag) : null,
          child: Hero(
            tag: heroTag,
            // Linear/straight flight instead of Flutter's default arc -> no bounce feel
            createRectTween: (begin, end) => RectTween(begin: begin, end: end),
            flightShuttleBuilder: (flightContext, animation, direction, fromContext, toContext) {
              final destination = direction == HeroFlightDirection.push ? toContext : fromContext;
              return FadeTransition(
                opacity: Tween<double>(begin: 1, end: 1).animate(animation),
                child: destination.widget,
              );
            },
            child: avatarCore,
          ),
        ),
        if (showBadge)
          Positioned(
            bottom: 2,
            right: 2,
            child: Container(
              padding: const EdgeInsets.all(3.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [_accent2, _accent]),
                border: Border.all(color: const Color(0xff0A0A0A), width: 2.5),
                boxShadow: [BoxShadow(color: _accent.withValues(alpha: 0.5), blurRadius: 8, spreadRadius: 0.5)],
              ),
              child: const Icon(Icons.verified_rounded, size: 13, color: Colors.black),
            ),
          ),
      ],
    );
  }


  void _openProfileImageViewer(String avatarUrl, String heroTag) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) => FadeTransition(
          opacity: animation,
          child: _ProfileAvatarViewer(
            avatarUrl: avatarUrl,
            heroTag: heroTag,
            hasNetworkError: _hasNetworkError,
          ),
        ),
      ),
    );
  }
  Widget _actionButtonsRow(BuildContext context) {
    if (_isSelf) {
      return Row(
        children: [
          Expanded(
            child: _profileButton(
              title: "Edit Profile",
              icon: Icons.edit_outlined,
              primary: true,
              onTap: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const EditProfileScreen()));
                _refresh();
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _profileButton(
              title: "Share",
              icon: Icons.ios_share_rounded,
              primary: false,
              onTap: () {
                final url = 'https://api.skilltok.social/profile/$_resolvedUserId';
                Share.share('Check out this profile on Skilltok! 🚀\n$url');
              },
            ),
          ),
        ],
      );
    }

    if (_isAccountDeactivated) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_outlined, color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text(
              "Account Deactivated",
              style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: _profileButton(
            title: _isFollowingUser ? "Following" : "Follow",
            icon: _isFollowingUser
                ? Icons.check_circle_outline_rounded
                : Icons.person_add_alt_1_rounded,
            primary: !_isFollowingUser,
            onTap: _toggleFollowUser,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _profileButton(
            title: "Share",
            icon: Icons.ios_share_rounded,
            primary: false,
            onTap: () {
              final url = 'https://api.skilltok.social/profile/$_resolvedUserId';
              Share.share('Check out this profile on Skilltok! 🚀\n$url');
            },
          ),
        ),
      ],
    );
  }

  Widget _divider() {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Colors.transparent, Colors.white.withValues(alpha: 0.15), Colors.transparent]),
      ),
    );
  }


  Widget _buildBackButton(BuildContext context) {
    if (!Navigator.canPop(context)) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70, size: 15),
              const SizedBox(width: 8),
              Text(
                "Back",
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildUserLayout(BuildContext context, Map<String, dynamic> profile) {
    final username = (profile['username'] ?? '').toString();
    final fullName = _fullNameOf(profile);
    final rawBio = (profile['bio'] ?? '').toString().trim();
    final avatar = _avatarOf(profile);

    return RefreshIndicator(
      onRefresh: _refresh,
      color: _accent,
      backgroundColor: Colors.black,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Header Card
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              child: Column(
                children: [

                  _topHandle(),
                  const SizedBox(height: 16),
                  _buildBackButton(context),

                  _glass(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                _avatarCircle(avatar, 72),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 21,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.2,
                                          shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                                        ),
                                      ),
                                      if (username.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          "@$username",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.55),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (_roleResolved)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: _roleBadge(false),
                              ),
                          ],
                        ),
                        if (rawBio.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              rawBio,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        // Followers + Following stat row
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showFollowingSheet(isFollowers: true),
                                child: _statPill(
                                  icon: Icons.groups_rounded,
                                  value: _countLoading ? null : _followerCount,
                                  label: "Followers",
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showFollowingSheet(isFollowers: false),
                                child: _statPill(
                                  icon: Icons.people_alt_rounded,
                                  value: _countLoading ? null : _followingCount,
                                  label: "Following",
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _actionButtonsRow(context),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _divider(),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 120),
            sliver: SliverToBoxAdapter(child: _buildInterestsSection()),
          ),
        ],
      ),
    );
  }

  Widget _statPill({required IconData icon, required int? value, required String label}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_accent.withValues(alpha: 0.14), _accent2.withValues(alpha: 0.06)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: _accent, size: 16),
              ),
              const SizedBox(width: 10),
              value == null
                  ? _shimmerBox(width: 32, height: 20)
                  : _AnimatedCount(value: value, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.visible,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.1),
          ),
        ],
      ),
    );
  }

  Widget _buildCreatorLayout(BuildContext context, Map<String, dynamic> profile) {
    final username = (profile['username'] ?? '').toString();
    final fullName = _fullNameOf(profile);
    final rawBio = (profile['bio'] ?? '').toString().trim();
    final avatar = _avatarOf(profile);
    const double bannerHeight = 132;

    return RefreshIndicator(
      onRefresh: _refresh,
      color: _accent,
      backgroundColor: Colors.black,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Column(
                children: [
                  _topHandle(),
                  const SizedBox(height: 16),
                  _buildBackButton(context),
                  // Creator card
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      color: Colors.white.withValues(alpha: 0.03),
                      boxShadow: [
                        BoxShadow(
                          color: _accent.withValues(alpha: 0.08),
                          blurRadius: 30,
                          spreadRadius: -4,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Banner
                        SizedBox(
                          height: bannerHeight,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _netImage(avatar, width: double.infinity, height: bannerHeight),
                              ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                                child: Container(color: Colors.black.withValues(alpha: 0.35)),
                              ),
                              Positioned.fill(child: CustomPaint(painter: _DotGridPainter())),
                              if (_roleResolved)
                                Positioned(
                                  top: 12,
                                  right: 14,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.4),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: _accent2.withValues(alpha: 0.3)),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified_rounded, size: 12, color: _accent2),
                                        SizedBox(width: 4),
                                        Text(
                                          "Creator",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 14,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _avatarCircle(avatar, 66, showBadge: true),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.2,
                                            shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Black area
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (username.isNotEmpty)
                                Text(
                                  "@$username",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.55),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (rawBio.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  rawBio,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontSize: 13.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  _statCompact(_postsLoading ? null : _userPosts.length, "Posts"),
                                  const SizedBox(width: 16),
                                  GestureDetector(
                                    onTap: () => _showFollowingSheet(isFollowers: true),
                                    child: _statCompact(_countLoading ? null : _followerCount, "Followers"),
                                  ),
                                  const SizedBox(width: 16),
                                  GestureDetector(
                                    onTap: () => _showFollowingSheet(isFollowers: false),
                                    child: _statCompact(_countLoading ? null : _followingCount, "Following"),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _actionButtonsRow(context),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_userHighlights.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildHighlightsSection(),
                  ],
                  const SizedBox(height: 18),
                  _divider(),
                ],
              ),
            ),
          ),
          // Scrollable Posts Section
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            sliver: SliverToBoxAdapter(child: _buildPostsHeader()),
          ),
          // Grid itself goes edge-to-edge, full width — matches Instagram's profile grid exactly
          _buildPostsGridSliver(),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      ),
    );
  }

  Widget _statCompact(int? value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        value == null
            ? _shimmerBox(width: 20, height: 14)
            : _AnimatedCount(
          value: value,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.55),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildHighlightsSection() {
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _userHighlights.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final h = _userHighlights[index];
          final cover = (h['cover'] ?? '').toString();
          final title = (h['title'] ?? '').toString();
          return SizedBox(
            width: 64,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [_accent, _accent2]),
                  ),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white10,
                    child: ClipOval(
                      child: cover.isNotEmpty
                          ? _netImage(cover, width: 56, height: 56)
                          : const Icon(Icons.star_rounded, color: Colors.white54, size: 22),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon, {String? trailing}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: _accent, size: 16),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              trailing,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInterestsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("Interests", Icons.interests_outlined,
            trailing: !_interestsLoading && _userInterests.isNotEmpty ? "${_userInterests.length}" : null),
        const SizedBox(height: 16),
        if (_interestsLoading)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(6, (_) => _shimmerBox(width: 84, height: 36, radius: 30)),
          )
        else if (_userInterests.isEmpty)
          _emptyState(text: _hasNetworkError ? "No network connection" : "No interests selected yet")
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _userInterests.map((interest) {
              final name = interest['name'].toString();
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_accent.withValues(alpha: 0.14), _accent2.withValues(alpha: 0.06)],
                  ),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: _accent.withValues(alpha: 0.3), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tag_rounded, color: _accent, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  bool _isVideoPost(Map<String, dynamic> post) {
    final mediaType = (post['media_type'] ?? post['mediaType'] ?? 'video').toString().toLowerCase();
    return mediaType == 'video';
  }

  List<Map<String, dynamic>> get _filteredPosts {
    if (_postsTab == 1) {
      return _userPosts.where((p) => !_isVideoPost(p)).toList();
    } else if (_postsTab == 2) {
      return _userPosts.where((p) => _isVideoPost(p)).toList();
    }
    return _userPosts;
  }

  Widget _postsTabItem({required String label, required IconData icon, required bool selected, required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: selected ? const LinearGradient(colors: [_accent, _accent2]) : null,
            boxShadow: selected
                ? [
              BoxShadow(
                color: _accent.withValues(alpha: 0.35),
                blurRadius: 14,
                spreadRadius: 0.5,
                offset: const Offset(0, 4),
              ),
            ]
                : null,
          ),
          child: AnimatedScale(
            scale: selected ? 1.0 : 0.97,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: selected ? Colors.black : Colors.white.withValues(alpha: 0.7), size: 17),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.black : Colors.white.withValues(alpha: 0.7),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPostsHeader() {
    final filtered = _filteredPosts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader("Posts", Icons.grid_view_rounded,
            trailing: !_postsLoading && filtered.isNotEmpty ? "${filtered.length}" : null),
        const SizedBox(height: 14),
        Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _postsTabItem(
                label: 'All',
                icon: Icons.grid_on_rounded,
                selected: _postsTab == 0,
                onTap: () => setState(() => _postsTab = 0),
              ),
              _postsTabItem(
                label: 'Photo',
                icon: Icons.photo_outlined,
                selected: _postsTab == 1,
                onTap: () => setState(() => _postsTab = 1),
              ),
              _postsTabItem(
                label: 'Reel',
                icon: Icons.play_circle_outline_rounded,
                selected: _postsTab == 2,
                onTap: () => setState(() => _postsTab = 2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPostsGridSliver() {
    if (!_isSelf && _isCurrentViewerCreator) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        sliver: SliverToBoxAdapter(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_outline_rounded, color: Colors.white54, size: 36),
              ),
              const SizedBox(height: 14),
              const Text(
                "Creator Access Restricted",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              const Text(
                "Creator accounts cannot view other creators' posts and videos.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredPosts;
    final emptyText = _hasNetworkError
        ? "No network connection"
        : (_postsTab == 1
        ? "No photos yet"
        : _postsTab == 2
        ? "No reels yet"
        : "No posts yet");

    if (_postsLoading) {
      return SliverPadding(
        padding: EdgeInsets.zero,
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2.0, // Increased gap
            mainAxisSpacing: 2.0,  // Increased gap
            childAspectRatio: 0.7,
          ),
          delegate: SliverChildBuilderDelegate(
                (context, index) => _shimmerBox(width: double.infinity, height: double.infinity, radius: 0),
            childCount: 6,
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        sliver: SliverToBoxAdapter(child: _emptyState(text: emptyText)),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.zero,
      sliver: SliverGrid(
        key: ValueKey(_postsTab),
        // Modern portrait grid: 2px gutters, taller ratio like Instagram Reels
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2.0, // Increased gap
          mainAxisSpacing: 2.0,  // Increased gap
          childAspectRatio: 0.7,
        ),
        delegate: SliverChildBuilderDelegate(
              (context, index) {
            final post = filtered[index];
            final img = (post['thumbnail_url'] ?? post['thumbnailUrl'] ?? post['thumbnail'] ??
                post['cover_url'] ?? post['coverUrl'] ?? post['image'] ??
                post['image_url'] ?? '').toString();

            final isVideoPost = _isVideoPost(post);

            return _StaggeredGridTile(
              index: index,
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => VideoReelScreen(videos: filtered, initialIndex: index)),
                ),
                // No rounded corners, no border, no dark overlay — plain square tile like Instagram's grid
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _netImage(img, width: double.infinity, height: double.infinity),
                    // Small plain icon, top-right — play triangle for reels/videos,
                    // stacked-squares for photo posts, exactly like Instagram's profile grid
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Icon(
                        isVideoPost ? Icons.play_arrow_rounded : Icons.photo_library_rounded,
                        color: Colors.white,
                        size: isVideoPost ? 20 : 16,
                        shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          childCount: filtered.length,
        ),
      ),
    );
  }

  Widget _emptyState({required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              _kSkilltokLogoAsset,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.wifi_off_rounded, color: Colors.white38, size: 40),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: const TextStyle(color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _shimmerBox({required double width, required double height, double radius = 6}) {
    return Container(
      width: width == double.infinity ? null : width,
      height: height == double.infinity ? null : height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  Widget _profileButton({required String title, required IconData icon, VoidCallback? onTap, bool primary = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          gradient: primary ? const LinearGradient(colors: [_accent, _accent2]) : null,
          color: primary ? null : _accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: primary ? null : Border.all(color: _accent.withValues(alpha: 0.35), width: 1.2),
          boxShadow: primary ? [BoxShadow(color: _accent.withValues(alpha: 0.25), blurRadius: 14, spreadRadius: 0.5, offset: const Offset(0, 4))] : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: primary ? Colors.black : _accent, size: 17),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: primary ? Colors.black : _accent,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FadeSlideIn extends StatefulWidget {
  final Widget child;
  const _FadeSlideIn({required this.child});

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class _PulseLogo extends StatefulWidget {
  final Color accent;
  final Color accent2;
  const _PulseLogo({required this.accent, required this.accent2});

  @override
  State<_PulseLogo> createState() => _PulseLogoState();
}

class _PulseLogoState extends State<_PulseLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = 1.0 + (_controller.value * 0.08);
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [widget.accent, widget.accent2])),
        child: CircleAvatar(radius: 26, backgroundColor: Colors.black, child: Icon(Icons.bolt_rounded, color: widget.accent, size: 26)),
      ),
    );
  }
}

class _AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle style;
  const _AnimatedCount({required this.value, required this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, val, child) => Text(val.toString(), style: style),
    );
  }
}

class _StaggeredGridTile extends StatelessWidget {
  final int index;
  final Widget child;
  const _StaggeredGridTile({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final delay = (index % 9) * 40;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, val, c) {
        return Opacity(
          opacity: val,
          child: Transform.translate(offset: Offset(0, (1 - val) * 14), child: c),
        );
      },
      child: child,
    );
  }
}
class _ProfileAvatarViewer extends StatefulWidget {
  final String avatarUrl;
  final String heroTag;
  final bool hasNetworkError;
  const _ProfileAvatarViewer({
    required this.avatarUrl,
    required this.heroTag,
    required this.hasNetworkError,
  });

  @override
  State<_ProfileAvatarViewer> createState() => _ProfileAvatarViewerState();
}

class _ProfileAvatarViewerState extends State<_ProfileAvatarViewer> {
  double _dragOffset = 0;
  double _dragOpacity = 1;

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size.width * 0.78;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onTap: _close,
        onVerticalDragUpdate: (details) {
          setState(() {
            _dragOffset += details.delta.dy;
            _dragOpacity = (1 - (_dragOffset.abs() / 300)).clamp(0.3, 1.0);
          });
        },
        onVerticalDragEnd: (details) {
          if (_dragOffset.abs() > 120) {
            _close();
          } else {
            setState(() {
              _dragOffset = 0;
              _dragOpacity = 1;
            });
          }
        },
        child: Container(
          color: Colors.black.withValues(alpha: 0.9 * _dragOpacity),
          child: Stack(
            children: [
              Positioned(
                top: 44,
                right: 16,
                child: SafeArea(
                  child: GestureDetector(
                    onTap: _close,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ),
              Center(
                child: AnimatedOpacity(
                  opacity: _dragOpacity,
                  duration: Duration.zero,
                  child: Transform.translate(
                    offset: Offset(0, _dragOffset),
                    child: GestureDetector(
                      onTap: () {},
                      child: Hero(
                        tag: widget.heroTag,
                        child: ClipOval(
                          child: InteractiveViewer(
                            minScale: 1,
                            maxScale: 4,
                            child: widget.avatarUrl.isEmpty || widget.hasNetworkError
                                ? Image.asset(_kSkilltokLogoAsset, width: size, height: size, fit: BoxFit.cover)
                                : Image.network(
                              widget.avatarUrl,
                              width: size,
                              height: size,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Image.asset(_kSkilltokLogoAsset, width: size, height: size, fit: BoxFit.cover),
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return SizedBox(
                                  width: size,
                                  height: size,
                                  child: const Center(
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.08);
    const spacing = 16.0;
    for (double y = 6; y < size.height; y += spacing) {
      for (double x = 6; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}