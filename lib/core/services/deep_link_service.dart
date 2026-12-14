import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_Constant/api_Constant.dart';
import '../controllers/auth_controller.dart';
import '../../screens/mainapp/video_reel_screen.dart';

// Global variable to hold deep link video until HomeScreen is ready
final Rx<Map<String, dynamic>?> pendingDeepLinkVideo =
    Rx<Map<String, dynamic>?>(null);

// Global variable to hold deep link profile user ID until HomeScreen is ready
final Rx<String?> pendingDeepLinkProfile = Rx<String?>(null);

class DeepLinkService extends GetxService {
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;
  String _lastHandledId = '';
  bool _isColdStart = true;

  String _lastPushedPath = '';
  DateTime? _lastPushedTime;

  bool _shouldBlockDuplicate(String path) {
    final now = DateTime.now();
    if (_lastPushedPath == path &&
        _lastPushedTime != null &&
        now.difference(_lastPushedTime!) < const Duration(seconds: 2)) {
      print(
        "DeepLinkService: Blocked duplicate navigation to $path within cooldown.",
      );
      return true;
    }
    _lastPushedPath = path;
    _lastPushedTime = now;
    return false;
  }

  Future<DeepLinkService> init() async {
    _appLinks = AppLinks();

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleDeepLink(initialUri);
      }
    } catch (e) {
      debugPrint("Failed to get initial app link: $e");
    }

    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });

    // Reset cold start flag after 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      _isColdStart = false;
    });

    return this;
  }

  void _handleDeepLink(Uri uri) async {
    print("DeepLinkService: _handleDeepLink called with uri: $uri");

    String type = '';
    String id = '';

    if (uri.scheme == 'skilltok') {
      // Handles skilltok://video/123 or skilltok://profile/123
      if (uri.host == 'video' || uri.host == 'profile') {
        type = uri.host;
        id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      } else if (uri.pathSegments.length >= 2) {
        type = uri.pathSegments[0];
        id = uri.pathSegments[1];
      }
    } else {
      final validHost =
          uri.host == 'api.skilltok.social' || uri.host == 'skilltok.social';
      if (!validHost || uri.pathSegments.isEmpty) {
        print("DeepLinkService: Invalid uri host/segments - skipped");
        return;
      }

      int startIndex = 0;
      if (uri.pathSegments.isNotEmpty &&
          uri.pathSegments.first.toLowerCase() == 'v2') {
        startIndex = 1;
      }

      if (uri.pathSegments.length < startIndex + 2) {
        print("DeepLinkService: Missing path segments - skipped");
        return;
      }

      type = uri.pathSegments[startIndex];
      id = uri.pathSegments[startIndex + 1];
    }

    if (type != 'video' && type != 'profile') {
      print("DeepLinkService: Unsupported path segment type: $type - skipped");
      return;
    }

    if (id.isEmpty) {
      print("DeepLinkService: Missing ID in deep link - skipped");
      return;
    }

    print("DeepLinkService: Parsed id: $id of type: $type");

    if (_lastHandledId == id) {
      print("DeepLinkService: id $id matches _lastHandledId - skipped");
      return;
    }

    _lastHandledId = id;
    Future.delayed(const Duration(seconds: 3), () {
      _lastHandledId = '';
    });

    if (type == 'video') {
      _openVideo(id);
    } else if (type == 'profile') {
      _openProfile(id);
    }
  }

  void _openProfile(String userId) {
    print("DeepLinkService: _openProfile started for userId: $userId");
    if (_shouldBlockDuplicate('/profile/$userId')) {
      return;
    }

    final auth = Get.find<AuthController>();
    final isLoggedIn = auth.isLoggedIn;
    final currentRoute = Get.currentRoute;

    final isCold =
        _isColdStart ||
        currentRoute == '/splash' ||
        currentRoute == '/' ||
        currentRoute == '' ||
        currentRoute == '/AuthGate' ||
        currentRoute.startsWith('/AuthGate') ||
        Get.context == null;

    if (!isLoggedIn || isCold) {
      print(
        "DeepLinkService: Deferring routing (isLoggedIn: $isLoggedIn, isCold: $isCold) by setting pendingDeepLinkProfile",
      );
      pendingDeepLinkProfile.value = userId;
    } else {
      print(
        "DeepLinkService: Warm start profile deep link detected. Letting GetX handle it natively.",
      );
      // Do nothing here! GetX's platform routing handles it natively on warm start.
    }
  }

  Future<void> _openVideo(String videoId) async {
    print("DeepLinkService: _openVideo started for videoId: $videoId");
    if (_shouldBlockDuplicate('/video/$videoId')) {
      return;
    }
    try {
      String token = '';
      if (Get.isRegistered<AuthController>()) {
        token = Get.find<AuthController>().token.value;
      } else {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('token') ?? '';
      }
      print("DeepLinkService: Token fetched (empty: ${token.isEmpty})");

      final res = await http.get(
        Uri.parse(ApiConstants.videoById(videoId)),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      print("DeepLinkService: API get response code: ${res.statusCode}");
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final videoMap = Map<String, dynamic>.from(
          (data['video'] ?? data) as Map,
        );

        final currentRoute = Get.currentRoute;
        print(
          "DeepLinkService: Successfully fetched video, currentRoute: $currentRoute, _isColdStart: $_isColdStart",
        );

        // Prevent duplicate pushes if already showing a VideoReelScreen
        if (currentRoute.contains('VideoReel') ||
            currentRoute.contains('video-reel')) {
          print(
            "DeepLinkService: Already on VideoReelScreen, skipping duplicate push",
          );
          return;
        }

        // If we are on Splash screen, starting up, or during a cold start, let the active screen handle it
        if (_isColdStart ||
            currentRoute == '/splash' ||
            currentRoute == '/' ||
            currentRoute == '' ||
            currentRoute == '/AuthGate' ||
            currentRoute.startsWith('/AuthGate') ||
            Get.context == null) {
          print(
            "DeepLinkService: Deferring routing by setting pendingDeepLinkVideo",
          );
          pendingDeepLinkVideo.value = videoMap;
        } else {
          print("DeepLinkService: Pushing VideoReelScreen immediately");
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Get.to(
              () => VideoReelScreen(videos: [videoMap], initialIndex: 0),
              preventDuplicates: false,
            );
          });
        }
      } else {
        debugPrint(
          "DeepLinkService: Video not found or unavailable. Status: ${res.statusCode}",
        );
        if (Get.currentRoute != '/splash' &&
            Get.currentRoute != '/notfound' &&
            Get.currentRoute != '' &&
            Get.context != null &&
            Get.overlayContext != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Get.snackbar(
              'Error',
              'Video not found or unavailable.',
              snackPosition: SnackPosition.BOTTOM,
              backgroundColor: Colors.redAccent,
              colorText: Colors.white,
            );
          });
        }
      }
    } catch (e) {
      debugPrint("DeepLinkService: Failed to load video: $e");
      if (Get.currentRoute != '/splash' &&
          Get.currentRoute != '/notfound' &&
          Get.currentRoute != '' &&
          Get.context != null &&
          Get.overlayContext != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.snackbar(
            'Error',
            'Failed to load video.',
            snackPosition: SnackPosition.BOTTOM,
          );
        });
      }
    }
  }

  @override
  void onClose() {
    _linkSubscription?.cancel();
    super.onClose();
  }
}
