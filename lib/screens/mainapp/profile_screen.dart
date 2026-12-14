import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'package:get/get.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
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
  Worker? _authWorker;

  static const _accent = Color(0xff00F5A0);
  static const _accent2 = Color(0xff00D9F5);

  @override
  void initState() {
    super.initState();
    _setupHttpClient();
    _profileFuture = _loadProfile();

    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      _authWorker = ever(auth.username, (_) {
        if (mounted && _isSelf) {
          _refresh();
        }
      });
    }
  }

  @override
  void dispose() {
    _authWorker?.dispose();
    super.dispose();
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
    final myId = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>().userId.value
        : '';
    final target = _resolvedUserId.isNotEmpty ? _resolvedUserId : widget.userId;
    return widget.userId.isEmpty || target == myId;
  }

  bool get _isCurrentViewerCreator {
    if (Get.isRegistered<AuthController>()) {
      return Get.find<AuthController>().role.value.toLowerCase() == 'creator';
    }
    return false;
  }

  bool get _isDark {
    return Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;
  }

  Color get _textColor => _isDark ? Colors.white : Colors.black;
  Color get _subTextColor =>
      _isDark ? Colors.white.withValues(alpha: 0.85) : Colors.grey.shade800;
  Color get _cardBgColor =>
      _isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white;
  Color get _borderColor =>
      _isDark ? Colors.white.withValues(alpha: 0.08) : Colors.grey.shade300;

  Future<Map<String, dynamic>> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final authTok = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>().token.value
        : '';
    final token = authTok.isNotEmpty
        ? authTok
        : (prefs.getString('token') ?? '');

    _hasNetworkError = false;

    try {
      final myUserId = Get.isRegistered<AuthController>()
          ? Get.find<AuthController>().userId.value
          : (prefs.getString('userId') ?? '');

      final targetId = widget.userId.isEmpty ? myUserId : widget.userId;
      _resolvedUserId = targetId;

      if (targetId.isNotEmpty) {
        final res = await http.get(
          Uri.parse(ApiConstants.getUserProfile(targetId)),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
        );

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          Map<String, dynamic> userMap = {};
          if (decoded is Map) {
            if (decoded['user'] is Map) {
              userMap = Map<String, dynamic>.from(decoded['user'] as Map);
            } else if (decoded['data'] is Map) {
              userMap = Map<String, dynamic>.from(decoded['data'] as Map);
            } else {
              userMap = Map<String, dynamic>.from(decoded as Map);
            }
          }

          if (userMap.isNotEmpty) {
            final status = (userMap['status'] ?? userMap['accountStatus'] ?? '')
                .toString()
                .toLowerCase();
            _isAccountDeactivated =
                status == 'deactivated' ||
                status == 'suspended' ||
                status == 'banned' ||
                userMap['isDeactivated'] == true;
            _userRole = _resolveRole(userMap, prefs);
            _roleResolved = true;

            final uid = (userMap['id'] ?? userMap['_id'] ?? '').toString();
            if (uid.isNotEmpty) _resolvedUserId = uid;

            // Initialize follow status from the profile response
            final dynamic followVal =
                userMap['is_following'] ??
                userMap['isFollowing'] ??
                userMap['following'] ??
                (decoded is Map
                    ? (decoded['is_following'] ??
                          decoded['isFollowing'] ??
                          decoded['following'])
                    : null);
            if (followVal != null && mounted) {
              setState(() {
                _isFollowingUser = followVal == true;
              });
            }

            _userHighlights = _parseHighlights(
              userMap['highlights'] ?? userMap['stories_highlights'],
            );
            if (_isSelf && uid.isNotEmpty) {
              prefs.setString('userId', uid);
              prefs.setString('userRole', _userRole);
            }

            if (_isSelf && Get.isRegistered<AuthController>()) {
              final auth = Get.find<AuthController>();
              if (userMap['avatar'] != null)
                auth.avatarUrl.value = userMap['avatar'].toString();
              if (userMap['username'] != null)
                auth.username.value = userMap['username'].toString();
            }

            if (_resolvedUserId.isNotEmpty) {
              _loadFollowCount(_resolvedUserId);
              if (!_isSelf) {
                _loadFollowStatus(_resolvedUserId);
              }
              _loadUserInterestsById(_resolvedUserId);
            }
            _loadUserPosts();

            if (_isSelf) {
              prefs.setString('cachedProfile', jsonEncode(userMap));
            }
            return userMap;
          }
        } else if (res.statusCode == 404 || res.statusCode == 410) {
          _isAccountDeactivated = true;
          _roleResolved = true;
          _userRole = 'user';
          _userPosts = [];
          _interestsLoading = false;
          _countLoading = false;
          return <String, dynamic>{'username': widget.userId};
        } else if (res.statusCode >= 500) {
          throw Exception(
            'Server error (${res.statusCode}). Please try again later.',
          );
        }
      }

      throw Exception('Failed to load user profile.');
    } catch (e) {
      if (_looksLikeNetworkIssue(e.toString())) {
        return await _handleNetworkFailure(prefs);
      }
      if (_isAccountDeactivated) {
        return <String, dynamic>{'username': widget.userId};
      }
      rethrow;
    }
  }

  Future<void> _toggleFollowUser() async {
    if (_resolvedUserId.isEmpty || _followLoading) return;
    setState(() => _followLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final authTok = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>().token.value
        : '';
    final token = authTok.isNotEmpty
        ? authTok
        : (prefs.getString('token') ?? '');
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
          ? ApiConstants.followExplicit(_resolvedUserId)
          : ApiConstants.unfollow(_resolvedUserId);
      final res = await http.post(
        Uri.parse(endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = jsonDecode(res.body);
        if (data is Map && data['following'] != null && mounted) {
          setState(() {
            _isFollowingUser = data['following'] == true;
          });
        }
      } else {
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
    return msg.contains('socket') ||
        msg.contains('network') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection') ||
        msg.contains('timeout') ||
        msg.contains('unreachable');
  }

  Future<Map<String, dynamic>> _handleNetworkFailure(
    SharedPreferences prefs,
  ) async {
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
    final raw =
        (user['role'] ??
                user['userType'] ??
                user['user_type'] ??
                user['accountType'] ??
                user['account_type'] ??
                prefs.getString('userRole') ??
                'user')
            .toString()
            .toLowerCase()
            .trim();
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
          'cover':
              (m['cover'] ??
                      m['coverUrl'] ??
                      m['cover_url'] ??
                      m['image'] ??
                      '')
                  .toString(),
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
        final decoded = jsonDecode(res.body);
        final Map data = (decoded is Map && decoded['data'] is Map)
            ? decoded['data'] as Map
            : (decoded is Map ? decoded : {});

        final rawFollowers =
            data['follower_count'] ??
            data['followers_count'] ??
            data['followersCount'] ??
            data['followerCount'] ??
            data['followers'];
        final rawFollowing =
            data['following_count'] ??
            data['followingCount'] ??
            data['following'];

        final int parsedFollowers = (rawFollowers is int)
            ? rawFollowers
            : (rawFollowers is List
                  ? rawFollowers.length
                  : int.tryParse(rawFollowers?.toString() ?? '0') ??
                        _followerCount);

        final int parsedFollowing = (rawFollowing is int)
            ? rawFollowing
            : (rawFollowing is List
                  ? rawFollowing.length
                  : int.tryParse(rawFollowing?.toString() ?? '0') ??
                        _followingCount);

        if (!mounted) return;
        setState(() {
          _followerCount = parsedFollowers;
          _followingCount = parsedFollowing;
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

  Future<void> _loadFollowStatus(String userId) async {
    if (userId.isEmpty || _isSelf) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final authTok = Get.isRegistered<AuthController>()
          ? Get.find<AuthController>().token.value
          : '';
      final token = authTok.isNotEmpty
          ? authTok
          : (prefs.getString('token') ?? '');
      if (token.isEmpty) return;

      final res = await http.get(
        Uri.parse(ApiConstants.followStatus(userId)),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map && mounted) {
          final isFollowing =
              data['following'] == true ||
              data['is_following'] == true ||
              data['isFollowing'] == true;
          setState(() {
            _isFollowingUser = isFollowing;
          });
        }
      }
    } catch (e) {
      debugPrint('_loadFollowStatus error: $e');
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

      final targetId = _resolvedUserId.isNotEmpty
          ? _resolvedUserId
          : widget.userId;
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

        final parsedVideos = rawList
            .map((v) => Map<String, dynamic>.from(v as Map))
            .toList();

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
        final rawVideos =
            (feedResult['data']?['videos'] as List? ??
            feedResult['data']?['data'] as List? ??
            []);
        final filtered = rawVideos
            .map((v) => Map<String, dynamic>.from(v as Map))
            .where((v) {
              final videoUserId = v['user_id']?.toString() ?? '';
              final creatorId = v['creator_id']?.toString() ?? '';
              final authorId = v['author_id']?.toString() ?? '';
              final uid = v['uid']?.toString() ?? '';
              final userField = v['user'] is Map
                  ? (v['user']['_id'] ?? v['user']['id'] ?? '').toString()
                  : '';
              return videoUserId == targetId ||
                  creatorId == targetId ||
                  authorId == targetId ||
                  uid == targetId ||
                  userField == targetId;
            })
            .toList();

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
      builder: (context) =>
          FollowingListSheet(userId: _resolvedUserId, isFollowers: isFollowers),
    ).then((_) {
      if (mounted) {
        _refresh();
      }
    });
  }

  Widget _netImage(
    String url, {
    required double? width,
    required double? height,
    BoxFit fit = BoxFit.cover,
    BorderRadius? radius,
  }) {
    Widget fallback = Image.asset(
      _kSkilltokLogoAsset,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: _isDark ? Colors.white10 : Colors.grey.shade300,
        alignment: Alignment.center,
        child: Icon(Icons.image_not_supported_outlined, color: _subTextColor),
      ),
    );

    if (_hasNetworkError || url.isEmpty) {
      return radius != null
          ? ClipRRect(borderRadius: radius, child: fallback)
          : fallback;
    }

    final child = Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: (width != null && width > 0 && width.isFinite)
          ? (width * 2).toInt()
          : null,
      errorBuilder: (_, __, ___) => fallback,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: width,
          height: height,
          child: const Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
          ),
        );
      },
    );
    return radius != null
        ? ClipRRect(borderRadius: radius, child: child)
        : child;
  }

  Widget _glass({
    required Widget child,
    EdgeInsetsGeometry? padding,
    BorderRadius? radius,
    Color? borderColor,
  }) {
    final br = radius ?? BorderRadius.circular(20);
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _isDark ? null : Colors.white,
            gradient: _isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.07),
                      Colors.white.withValues(alpha: 0.03),
                    ],
                  )
                : null,
            borderRadius: br,
            border: Border.all(color: borderColor ?? _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isDark ? 0.25 : 0.05),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              if (_isDark)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.white.withValues(alpha: 0.35),
                          Colors.transparent,
                        ],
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
    return Obx(() {
      final isDark = _isDark;
      return Scaffold(
        extendBody: true,
        backgroundColor: isDark ? const Color(0xff0A0A0A) : Colors.white,
        body: Stack(
          children: [
            if (isDark) ...[
              Positioned.fill(
                child: Image.asset(
                  'assets/background_skilltok.png',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned.fill(
                child: Container(color: Colors.black.withValues(alpha: 0.82)),
              ),
              Positioned(top: -60, left: -40, child: _glowBlob(_accent, 180)),
              Positioned(top: 120, right: -60, child: _glowBlob(_accent2, 160)),
            ] else ...[
              Positioned.fill(
                child: Image.asset(
                  'assets/light_theme.jpeg',
                  fit: BoxFit.cover,
                ),
              ),
            ],
            SafeArea(
              bottom: false,
              child: FutureBuilder<Map<String, dynamic>>(
                future: _profileFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _loadingSplash();
                  }
                  if (snapshot.hasError) {
                    final isNetwork = _looksLikeNetworkIssue(
                      snapshot.error.toString(),
                    );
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
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.wifi_off_rounded,
                                      color: _subTextColor,
                                      size: 48,
                                    ),
                                  ),
                                )
                              else
                                Icon(
                                  Icons.error_outline,
                                  color: _subTextColor,
                                  size: 48,
                                ),
                              const SizedBox(height: 14),
                              Text(
                                isNetwork
                                    ? "You're offline"
                                    : '${snapshot.error}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _subTextColor,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 18),
                              _profileButton(
                                title: "Retry",
                                icon: Icons.refresh_rounded,
                                primary: true,
                                onTap: _refresh,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  final profile = snapshot.data ?? {};
                  return _FadeSlideIn(child: _buildLayout(context, profile));
                },
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _glowBlob(Color color, double size) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.18), Colors.transparent],
          ),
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
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: _accent),
          ),
        ],
      ),
    );
  }

  Widget _buildLayout(BuildContext context, Map<String, dynamic> profile) {
    if (_isAccountDeactivated) {
      return _buildDeactivatedLayout(context, profile);
    }
    final isCreator = _userRole == 'creator';
    return isCreator
        ? _buildCreatorLayout(context, profile)
        : _buildUserLayout(context, profile);
  }

  Widget _buildDeactivatedLayout(
    BuildContext context,
    Map<String, dynamic> profile,
  ) {
    final username = (profile['username'] ?? '').toString();
    final displayName = username.isNotEmpty ? "@$username" : "Skilltok User";

    return RefreshIndicator(
      onRefresh: _refresh,
      color: _accent,
      backgroundColor: _isDark ? Colors.black : Colors.white,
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
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.grey.shade200,
                            border: Border.all(
                              color: _isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.grey.shade300,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.person_rounded,
                            size: 48,
                            color: _subTextColor,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          displayName,
                          style: TextStyle(
                            color: _textColor,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Skilltok User",
                          style: TextStyle(color: _subTextColor, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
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
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Center(
                            child: Text(
                              "User Not Found",
                              style: TextStyle(
                                color: _subTextColor,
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
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _isDark
                                ? Colors.white.withValues(alpha: 0.2)
                                : Colors.grey.shade400,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.camera_alt_outlined,
                          color: _subTextColor,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "No Posts Yet",
                        style: TextStyle(
                          color: _textColor,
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
                            color: _subTextColor,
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
          style: TextStyle(
            color: _textColor,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: _subTextColor, fontSize: 12)),
      ],
    );
  }

  Widget _statDivider() {
    return Container(height: 24, width: 1, color: _borderColor);
  }

  String _fullNameOf(Map<String, dynamic> profile) {
    final username = (profile['username'] ?? '').toString();
    return (profile['fullName'] ??
            profile['full_name'] ??
            profile['name'] ??
            (username.isNotEmpty ? username : 'User'))
        .toString();
  }

  String _avatarOf(Map<String, dynamic> profile) {
    return (profile['avatar'] ??
            profile['avatarUrl'] ??
            profile['avatar_url'] ??
            profile['profileImage'] ??
            profile['profile_image'] ??
            '')
        .toString();
  }

  Widget _topHandle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_accent, _accent2]),
            borderRadius: BorderRadius.circular(4),
          ),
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
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.25),
            blurRadius: 10,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCreator ? Icons.verified_rounded : Icons.person_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            isCreator ? "Creator" : "User",
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarCircle(
    String avatar,
    double diameter, {
    bool showBadge = false,
  }) {
    final heroTag =
        'profile_avatar_${_resolvedUserId.isNotEmpty ? _resolvedUserId : widget.userId}';

    final avatarCore = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [_accent, _accent2]),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: 0.4),
            blurRadius: 26,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: _accent2.withValues(alpha: 0.18),
            blurRadius: 40,
            spreadRadius: 4,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _isDark ? const Color(0xff0A0A0A) : Colors.white,
        ),
        child: CircleAvatar(
          radius: diameter / 2,
          backgroundColor: _isDark ? Colors.black : Colors.grey.shade200,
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
          onTap: avatar.isNotEmpty
              ? () => _openProfileImageViewer(avatar, heroTag)
              : null,
          child: Hero(
            tag: heroTag,
            createRectTween: (begin, end) => RectTween(begin: begin, end: end),
            flightShuttleBuilder:
                (flightContext, animation, direction, fromContext, toContext) {
                  final destination = direction == HeroFlightDirection.push
                      ? toContext
                      : fromContext;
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
                border: Border.all(
                  color: _isDark ? const Color(0xff0A0A0A) : Colors.white,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _accent.withValues(alpha: 0.5),
                    blurRadius: 8,
                    spreadRadius: 0.5,
                  ),
                ],
              ),
              child: const Icon(
                Icons.verified_rounded,
                size: 13,
                color: Colors.black,
              ),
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
                    builder: (context) => const EditProfileScreen(),
                  ),
                );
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
                final url = ApiConstants.shareProfileUrl(_resolvedUserId);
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
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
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
              final url = ApiConstants.shareProfileUrl(_resolvedUserId);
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
        gradient: LinearGradient(
          colors: [Colors.transparent, _borderColor, Colors.transparent],
        ),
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
              Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _subTextColor,
                size: 15,
              ),
              const SizedBox(width: 8),
              Text(
                "Back",
                style: TextStyle(
                  color: _textColor,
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
      backgroundColor: _isDark ? Colors.black : Colors.white,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: _textColor,
                                          fontSize: 21,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                      if (username.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          "@$username",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: _subTextColor,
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
                                color: _textColor,
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () =>
                                    _showFollowingSheet(isFollowers: true),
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
                                onTap: () =>
                                    _showFollowingSheet(isFollowers: false),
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

  Widget _statPill({
    required IconData icon,
    required int? value,
    required String label,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: _isDark ? null : Colors.white,
        gradient: _isDark
            ? LinearGradient(
                colors: [
                  _accent.withValues(alpha: 0.14),
                  _accent2.withValues(alpha: 0.06),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _isDark
              ? _accent.withValues(alpha: 0.22)
              : Colors.grey.shade300,
        ),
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
                  : _AnimatedCount(
                      value: value,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.visible,
            style: TextStyle(
              color: _subTextColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreatorLayout(
    BuildContext context,
    Map<String, dynamic> profile,
  ) {
    final username = (profile['username'] ?? '').toString();
    final fullName = _fullNameOf(profile);
    final rawBio = (profile['bio'] ?? '').toString().trim();
    final avatar = _avatarOf(profile);
    const double bannerHeight = 132;

    return RefreshIndicator(
      onRefresh: _refresh,
      color: _accent,
      backgroundColor: _isDark ? Colors.black : Colors.white,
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
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: _borderColor),
                      color: _cardBgColor,
                      boxShadow: [
                        BoxShadow(
                          color: _accent.withValues(
                            alpha: _isDark ? 0.08 : 0.02,
                          ),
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
                        SizedBox(
                          height: bannerHeight,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _netImage(
                                avatar,
                                width: double.infinity,
                                height: bannerHeight,
                              ),
                              ImageFiltered(
                                imageFilter: ImageFilter.blur(
                                  sigmaX: 22,
                                  sigmaY: 22,
                                ),
                                child: Container(
                                  color: Colors.black.withValues(alpha: 0.35),
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(painter: _DotGridPainter()),
                              ),
                              if (_roleResolved)
                                Positioned(
                                  top: 12,
                                  right: 14,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.4,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: _accent2.withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 12,
                                          color: _accent2,
                                        ),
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
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Text(
                                          fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.2,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black54,
                                                blurRadius: 8,
                                              ),
                                            ],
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
                                    color: _subTextColor,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (rawBio.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  rawBio,
                                  style: TextStyle(
                                    color: _textColor,
                                    fontSize: 13.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  _statCompact(
                                    _postsLoading ? null : _userPosts.length,
                                    "Posts",
                                  ),
                                  const SizedBox(width: 16),
                                  GestureDetector(
                                    onTap: () =>
                                        _showFollowingSheet(isFollowers: true),
                                    child: _statCompact(
                                      _countLoading ? null : _followerCount,
                                      "Followers",
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  GestureDetector(
                                    onTap: () =>
                                        _showFollowingSheet(isFollowers: false),
                                    child: _statCompact(
                                      _countLoading ? null : _followingCount,
                                      "Following",
                                    ),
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
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            sliver: SliverToBoxAdapter(child: _buildPostsHeader()),
          ),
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
                style: TextStyle(
                  color: _textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: _subTextColor,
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
                    backgroundColor: _isDark
                        ? Colors.white10
                        : Colors.grey.shade300,
                    child: ClipOval(
                      child: cover.isNotEmpty
                          ? _netImage(cover, width: 56, height: 56)
                          : Icon(
                              Icons.star_rounded,
                              color: _subTextColor,
                              size: 22,
                            ),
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
                    color: _subTextColor,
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
          style: TextStyle(
            color: _textColor,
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
              color: _isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              trailing,
              style: TextStyle(
                color: _subTextColor,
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
        _sectionHeader(
          "Interests",
          Icons.interests_outlined,
          trailing: !_interestsLoading && _userInterests.isNotEmpty
              ? "${_userInterests.length}"
              : null,
        ),
        const SizedBox(height: 16),
        if (_interestsLoading)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(
              6,
              (_) => _shimmerBox(width: 84, height: 36, radius: 30),
            ),
          )
        else if (_userInterests.isEmpty)
          _emptyState(
            text: _hasNetworkError
                ? "No network connection"
                : "No interests selected yet",
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _userInterests.map((interest) {
              final name = interest['name'].toString();
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: _isDark
                      ? LinearGradient(
                          colors: [
                            _accent.withValues(alpha: 0.14),
                            _accent2.withValues(alpha: 0.06),
                          ],
                        )
                      : null,
                  color: _isDark ? null : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: _accent.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tag_rounded, color: _accent, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: TextStyle(
                        color: _textColor,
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
    final mediaType = (post['media_type'] ?? post['mediaType'] ?? 'video')
        .toString()
        .toLowerCase();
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

  Widget _postsTabItem({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: selected
                ? const LinearGradient(colors: [_accent, _accent2])
                : null,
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
                Icon(
                  icon,
                  color: selected ? Colors.black : _subTextColor,
                  size: 17,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.black : _subTextColor,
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
        _sectionHeader(
          "Posts",
          Icons.grid_view_rounded,
          trailing: !_postsLoading && filtered.isNotEmpty
              ? "${filtered.length}"
              : null,
        ),
        const SizedBox(height: 14),
        Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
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
                  color: _isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.grey.shade200,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: _subTextColor,
                  size: 36,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                "Creator Access Restricted",
                style: TextStyle(
                  color: _textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Creator accounts cannot view other creators' posts and videos.",
                textAlign: TextAlign.center,
                style: TextStyle(color: _subTextColor, fontSize: 13),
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
            crossAxisSpacing: 2.0,
            mainAxisSpacing: 2.0,
            childAspectRatio: 0.7,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => _shimmerBox(
              width: double.infinity,
              height: double.infinity,
              radius: 0,
            ),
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
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 2.0,
          mainAxisSpacing: 2.0,
          childAspectRatio: 0.7,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final post = filtered[index];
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

          final isVideoPost = _isVideoPost(post);

          return _StaggeredGridTile(
            index: index,
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      VideoReelScreen(videos: filtered, initialIndex: index),
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _netImage(
                    img,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(
                      isVideoPost
                          ? Icons.play_arrow_rounded
                          : Icons.photo_library_rounded,
                      color: Colors.white,
                      size: isVideoPost ? 20 : 16,
                      shadows: const [
                        Shadow(color: Colors.black54, blurRadius: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }, childCount: filtered.length),
      ),
    );
  }

  Widget _emptyState({required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32),
      decoration: BoxDecoration(
        color: _isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor),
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
              errorBuilder: (_, __, ___) =>
                  Icon(Icons.wifi_off_rounded, color: _subTextColor, size: 40),
            ),
          ),
          const SizedBox(height: 10),
          Text(text, style: TextStyle(color: _subTextColor)),
        ],
      ),
    );
  }

  Widget _shimmerBox({
    required double width,
    required double height,
    double radius = 6,
  }) {
    return Container(
      width: width == double.infinity ? null : width,
      height: height == double.infinity ? null : height,
      decoration: BoxDecoration(
        color: _isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  Widget _profileButton({
    required String title,
    required IconData icon,
    VoidCallback? onTap,
    bool primary = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          gradient: primary
              ? const LinearGradient(colors: [_accent, _accent2])
              : null,
          color: primary ? null : _accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: primary
              ? null
              : Border.all(color: _accent.withValues(alpha: 0.35), width: 1.2),
          boxShadow: primary
              ? [
                  BoxShadow(
                    color: _accent.withValues(alpha: 0.25),
                    blurRadius: 14,
                    spreadRadius: 0.5,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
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

class _FadeSlideInState extends State<_FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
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

class _PulseLogoState extends State<_PulseLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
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
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: [widget.accent, widget.accent2]),
        ),
        child: CircleAvatar(
          radius: 26,
          backgroundColor: Colors.black,
          child: Icon(Icons.bolt_rounded, color: widget.accent, size: 26),
        ),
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
          child: Transform.translate(
            offset: Offset(0, (1 - val) * 14),
            child: c,
          ),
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
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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
                            child:
                                widget.avatarUrl.isEmpty ||
                                    widget.hasNetworkError
                                ? Image.asset(
                                    _kSkilltokLogoAsset,
                                    width: size,
                                    height: size,
                                    fit: BoxFit.cover,
                                  )
                                : Image.network(
                                    widget.avatarUrl,
                                    width: size,
                                    height: size,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Image.asset(
                                      _kSkilltokLogoAsset,
                                      width: size,
                                      height: size,
                                      fit: BoxFit.cover,
                                    ),
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return SizedBox(
                                        width: size,
                                        height: size,
                                        child: const Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white70,
                                          ),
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
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    const spacing = 20.0;
    for (double x = 12; x < size.width; x += spacing) {
      for (double y = 12; y < size.height; y += spacing) {
        canvas.drawPoints(PointMode.points, [Offset(x, y)], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}
