import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_Constant/api_Constant.dart';
import '../../model/community_model.dart';
import '../controllers/community_controller.dart';
import '../../screens/communities/community_chat_screen.dart';
import '../../screens/communities/community_detail_screen.dart';
import '../../screens/mainapp/profile_screen.dart';
import '../../screens/mainapp/video_reel_screen.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint("🔔 [FCM Background Message]: ${message.messageId}");
  debugPrint("Title: ${message.notification?.title}");
  debugPrint("Body: ${message.notification?.body}");
  debugPrint("Data: ${message.data}");
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _flutterLocalNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'High Importance Notifications',
    description: 'This channel is used for important notifications.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  bool _isInitialized = false;
  final RxBool isPushEnabled = true.obs;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      isPushEnabled.value = prefs.getBool('push_notifications_enabled') ?? true;
    } catch (_) {}

    // 1. Create Notification Channel for Android First
    final androidImplementation = _flutterLocalNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(_channel);
      await androidImplementation.requestNotificationsPermission();
    }

    // 2. Request FCM Permissions & Set Foreground Presentation Options
    NotificationSettings settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    await _fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint(
      '🔔 FCM User Authorization status: ${settings.authorizationStatus}',
    );

    // 3. Set Background Handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 4. Setup Local Notifications for Foreground display
    const AndroidInitializationSettings androidInitSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosInitSettings =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidInitSettings,
      iOS: iosInitSettings,
    );

    await _flutterLocalNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('🔔 Local Notification Tapped: ${response.payload}');
        if (response.payload != null && response.payload!.isNotEmpty) {
          handleNotificationClick(response.payload);
        }
      },
    );

    // 5. Foreground Message Listener
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (!isPushEnabled.value) {
        debugPrint(
          '🔕 [FCM Foreground Message] Suppressed: user disabled push notifications.',
        );
        return;
      }
      debugPrint(
        '🔔 [FCM Foreground Message]: title=${message.notification?.title}, data=${message.data}',
      );

      final String title =
          message.notification?.title ?? message.data['title']?.toString() ?? 'SkillTok';
      final String body =
          message.notification?.body ?? message.data['body']?.toString() ?? '';

      // Guarantee non-negative 32-bit integer for flutter_local_notifications ID
      final int notifId = message.hashCode & 0x7FFFFFFF;

      if (!kIsWeb) {
        _flutterLocalNotifications.show(
          notifId,
          title,
          body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              _channel.id,
              _channel.name,
              channelDescription: _channel.description,
              icon: '@mipmap/ic_launcher',
              importance: Importance.max,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
              styleInformation: BigTextStyleInformation(body),
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          payload: jsonEncode(message.data),
        );
      }
    });

    // 6. App Opened from Notification Listener (Background Push Tap)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('🔔 [FCM App Opened from Notification]: ${message.data}');
      handleNotificationClick(message.data);
    });

    // Check if app was launched by tapping notification when terminated (Closed App Push Tap)
    RemoteMessage? initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      debugPrint(
        '🔔 [FCM Terminated App Launch Notification]: ${initialMessage.data}',
      );
      handleNotificationClick(initialMessage.data);
    }

    // 7. Token handling & listener
    _setupFcmToken();
  }

  static Future<void> handleNotificationClick(dynamic rawData) async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _executeNotificationClick(rawData);
    });
  }

  static Future<void> _executeNotificationClick(dynamic rawData) async {
    if (rawData == null) return;

    // Retry waiting for Get.context up to 10 attempts (3 seconds max) if context isn't ready
    int attempts = 0;
    while (Get.context == null && attempts < 10) {
      await Future.delayed(const Duration(milliseconds: 300));
      attempts++;
    }

    try {
      Map<String, dynamic> data = {};
      if (rawData is String) {
        try {
          data = Map<String, dynamic>.from(jsonDecode(rawData) as Map);
        } catch (e) {
          debugPrint('⚠️ Error decoding raw notification json string: $e');
        }
      } else if (rawData is Map) {
        data = Map<String, dynamic>.from(rawData);
      }

      debugPrint('👉 Executing Notification Click: $data');

      final String? type = data['type']?.toString();
      final String? communityId =
          data['communityId']?.toString() ?? data['community_id']?.toString();
      final String? communityName =
          data['communityName']?.toString() ??
          data['community_name']?.toString();
      final String? videoId =
          data['videoId']?.toString() ?? data['video_id']?.toString();
      final String? targetUserId =
          data['userId']?.toString() ??
          data['user_id']?.toString() ??
          data['followerId']?.toString() ??
          data['actorId']?.toString() ??
          data['actor_id']?.toString();

      // 1. COMMUNITY_CREATED & COMMUNITY_JOINED Notification -> Open Community Detail Screen
      final isCommunityDetailType =
          type == 'COMMUNITY_CREATED' || type == 'COMMUNITY_JOINED';

      if (isCommunityDetailType &&
          communityId != null &&
          communityId.isNotEmpty) {
        debugPrint(
          '👥 Navigating to CommunityDetailScreen for communityId: $communityId ($type)',
        );

        if (!Get.isRegistered<CommunityController>()) {
          Get.put(CommunityController());
        }

        final community = CommunityModel(
          id: communityId,
          name: (communityName != null && communityName.isNotEmpty)
              ? communityName
              : 'Community Details',
          description: '',
          category: '',
          avatar: '',
          memberCount: 1,
          isJoined: true,
          ownerId: '',
          createdAt: '',
        );

        Get.to(() => CommunityDetailScreen(community: community));
        return;
      }

      // 2. CHAT / COMMUNITY REACTION Notification -> Open Community Chat Screen
      final isCommunityChatType =
          type == 'CHAT' || type == 'COMMUNITY_REACTION';

      if (isCommunityChatType &&
          communityId != null &&
          communityId.isNotEmpty) {
        debugPrint(
          '💬 Navigating to CommunityChatScreen for communityId: $communityId ($type)',
        );

        if (!Get.isRegistered<CommunityController>()) {
          Get.put(CommunityController());
        }

        final community = CommunityModel(
          id: communityId,
          name: (communityName != null && communityName.isNotEmpty)
              ? communityName
              : 'Community Chat',
          description: '',
          category: '',
          avatar: '',
          memberCount: 1,
          isJoined: true,
          ownerId: '',
          createdAt: '',
        );

        Get.to(() => CommunityChatScreen(community: community));
        return;
      }

      // 3. LIKE / COMMENT / TAG Notification -> Fetch Video & Open VideoReelScreen
      final isVideoType = type == 'LIKE' || type == 'COMMENT' || type == 'TAG';
      if (isVideoType && videoId != null && videoId.isNotEmpty) {
        debugPrint('🎬 Navigating to VideoReelScreen for videoId: $videoId');
        try {
          final prefs = await SharedPreferences.getInstance();
          final token =
              prefs.getString('token') ?? prefs.getString('access_token') ?? '';

          final response = await http.get(
            Uri.parse(ApiConstants.videoById(videoId)),
            headers: {
              'Accept': 'application/json',
              if (token.isNotEmpty) 'Authorization': 'Bearer $token',
            },
          );

          if (response.statusCode == 200) {
            final resData = jsonDecode(response.body);
            final videoObj = (resData is Map && resData['video'] != null)
                ? resData['video']
                : (resData is Map ? resData : null);

            if (videoObj is Map<String, dynamic>) {
              Get.to(
                () => VideoReelScreen(videos: [videoObj], initialIndex: 0),
              );
              return;
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error fetching video details for reel playback: $e');
        }
      }

      // 4. FOLLOW / Fallback -> Open Profile Screen
      if (targetUserId != null && targetUserId.isNotEmpty) {
        debugPrint('👤 Navigating to ProfileScreen for user: $targetUserId');
        Get.to(() => ProfileScreen(userId: targetUserId));
      }
    } catch (e) {
      debugPrint('❌ Error handling notification click: $e');
    }
  }

  Future<void> _setupFcmToken() async {
    try {
      String? token = await _fcm.getToken();
      if (token != null) {
        debugPrint('🔑 FCM Device Token: $token');
        await sendTokenToBackend(token);
      }

      _fcm.onTokenRefresh.listen((newToken) async {
        debugPrint('🔑 FCM Token Refreshed: $newToken');
        await sendTokenToBackend(newToken);
      });
    } catch (e) {
      debugPrint('❌ Error fetching FCM Token: $e');
    }
  }

  Future<void> sendTokenToBackend(String fcmToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('token') ??
          prefs.getString('access_token') ??
          prefs.getString('auth_token');

      if (token == null || token.isEmpty) {
        debugPrint('⚠️ Token not sent to backend: User is not logged in yet.');
        return;
      }

      final response = await http.put(
        Uri.parse(ApiConstants.updateFcmToken),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'fcmToken': fcmToken}),
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        debugPrint('✅ FCM Token synced successfully with backend');
      } else {
        debugPrint(
          '⚠️ Failed to sync FCM token. Status: ${response.statusCode}, Body: ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending FCM token to backend: $e');
    }
  }

  /// Toggles device push notifications on/off.
  /// When off, device push banners are disabled on both device & backend,
  /// while in-app notifications continue to be saved.
  Future<bool> setPushNotificationsEnabled(bool enabled) async {
    try {
      isPushEnabled.value = enabled;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('push_notifications_enabled', enabled);

      final token =
          prefs.getString('token') ??
          prefs.getString('access_token') ??
          prefs.getString('auth_token');
      if (token != null && token.isNotEmpty) {
        final response = await http.put(
          Uri.parse(ApiConstants.updatePushNotifications),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'enabled': enabled}),
        );
        debugPrint(
          '🔔 Push notification setting synced to backend (enabled=$enabled): ${response.statusCode}',
        );
      }
      return true;
    } catch (e) {
      debugPrint('❌ Error syncing push notification setting: $e');
      return false;
    }
  }
}
