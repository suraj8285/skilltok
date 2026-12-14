// ignore_for_file: file_names
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConstants {
  ApiConstants._();

  static String get baseUrl =>
      dotenv.env['API_BASE_URL'] ?? 'https://api.skilltok.social/v2';

  // Auth
  static String get sendOtp => '$baseUrl/api/auth/send-otp';
  static String get verifyOtp => '$baseUrl/api/auth/verify-otp';
  static String get signup => '$baseUrl/api/auth/signup';
  static String get login => '$baseUrl/api/auth/login';
  static String get refreshToken => '$baseUrl/api/auth/refresh';
  static String get logout => '$baseUrl/api/auth/logout';
  static String get resetPassword => '$baseUrl/api/auth/reset-password';
  static String get becomeCreator => '$baseUrl/api/auth/become-creator';
  static String checkUsername(String username) =>
      '$baseUrl/api/auth/check-username?username=${Uri.encodeComponent(username)}';
  static String suggestUsernames([String? base]) =>
      '$baseUrl/api/auth/suggest-usernames${base != null && base.isNotEmpty ? '?base=${Uri.encodeComponent(base)}' : ''}';

  // Interests
  static String get interest => '$baseUrl/api/interests';
  static String get searchInterests => '$baseUrl/api/interests/search';
  static String interestById(String id) => '$baseUrl/api/interests/$id';
  static String addUserInterests(String userId) =>
      '$baseUrl/api/interests/user/$userId/add';
  static String userInterests(String userId) =>
      '$baseUrl/api/interests/user/$userId';

  // Users
  static String get myProfile => '$baseUrl/api/users/me';
  static String get updateAvatar => '$baseUrl/api/users/me/avatar';
  static String get updateFcmToken => '$baseUrl/api/users/me/fcm-token';
  static String get updatePushNotifications =>
      '$baseUrl/api/users/me/push-notifications';
  static String get deactivateAccount => '$baseUrl/api/users/me/deactivate';
  static String get reactivateAccount => '$baseUrl/api/users/me/reactivate';
  static String userById(String id) => '$baseUrl/api/users/$id';
  static String getUserProfile(String id) => userById(id);

  // Creator
  static String creatorProfile(String userId) => '$baseUrl/api/creator/$userId';
  static String creatorVideos(String userId) =>
      '$baseUrl/api/creator/$userId/videos';
  static String get updateCreator => '$baseUrl/api/creator/me';

  // Videos
  static String get uploadVideo => '$baseUrl/api/videos';
  static String get videoFeed => '$baseUrl/api/videos/feed';
  static String get myvideos => '$baseUrl/api/videos/my-videos';
  static String get followingFeed => '$baseUrl/api/videos/following-feed';
  static String videoById(String id) => '$baseUrl/api/videos/$id';
  static String recordView(String id) => '$baseUrl/api/videos/$id/view';
  static String deleteVideo(String id) => '$baseUrl/api/videos/$id';

  // Stories
  static String get uploadStory => '$baseUrl/api/stories';
  static String get storyFeed => '$baseUrl/api/stories/feed';
  static String storyById(String id) => '$baseUrl/api/stories/$id';
  static String recordStoryView(String id) => '$baseUrl/api/stories/$id/view';
  static String storyViewers(String id) => '$baseUrl/api/stories/$id/viewers';
  static String deleteStory(String id) => '$baseUrl/api/stories/$id';

  // Likes
  static String toggleLike(String videoId) => '$baseUrl/api/likes/$videoId';
  static String likeStatus(String videoId) =>
      '$baseUrl/api/likes/$videoId/status';
  static String likeCount(String videoId) =>
      '$baseUrl/api/likes/$videoId/count';
  static String myLikes() => '$baseUrl/api/likes/my-likes';

  // Comments
  static String addComment(String videoId) => '$baseUrl/api/comments/$videoId';
  static String getComments(String videoId) => '$baseUrl/api/comments/$videoId';
  static String deleteComment(String commentId) =>
      '$baseUrl/api/comments/$commentId';
  static String toggleCommentLike(String commentId) =>
      '$baseUrl/api/comments/like/$commentId';
  static String getCommentReplies(String commentId) =>
      '$baseUrl/api/comments/replies/$commentId';

  // Follows
  static String follow(String creatorUserId) =>
      '$baseUrl/api/follows/$creatorUserId';
  static String followExplicit(String creatorUserId) =>
      '$baseUrl/api/follows/$creatorUserId/follow';
  static String unfollow(String creatorUserId) =>
      '$baseUrl/api/follows/$creatorUserId/unfollow';
  static String followers(String userId) =>
      '$baseUrl/api/follows/$userId/followers';
  static String following(String userId) =>
      '$baseUrl/api/follows/$userId/following';
  static String followStatus(String creatorUserId) =>
      '$baseUrl/api/follows/$creatorUserId/status';
  static String followCount(String userId) =>
      '$baseUrl/api/follows/$userId/count';

  // Communities
  static String get createCommunity => '$baseUrl/api/communities';
  static String get listCommunities => '$baseUrl/api/communities';
  static String communityById(String id) => '$baseUrl/api/communities/$id';
  static String joinCommunity(String id) => '$baseUrl/api/communities/$id/join';
  static String leaveCommunity(String id) =>
      '$baseUrl/api/communities/$id/leave';
  static String getCommunityMembers(String id) =>
      '$baseUrl/api/communities/$id/members';
  static String updateCommunity(String id) => '$baseUrl/api/communities/$id';
  static String communityMessages(String id) =>
      '$baseUrl/api/communities/$id/messages';
  static String reactToMessage(String communityId, String messageId) =>
      '$baseUrl/api/communities/$communityId/messages/$messageId/react';
  static String communitySettings(String id) =>
      '$baseUrl/api/communities/$id/settings';
  static String updateMemberRole(String id, String userId) =>
      '$baseUrl/api/communities/$id/members/$userId/role';
  static String deleteCommunity(String id) => '$baseUrl/api/communities/$id';
  static String get uploadMedia => '$baseUrl/api/upload';

  // Explore
  static String get explore => '$baseUrl/api/explore';

  // Payment & Coupons
  static String get verifyIap => '$baseUrl/api/payment/verify-iap';
  static String get redeemCoupon => '$baseUrl/api/coupons/redeem';

  // Notifications
  static String getNotifications({int page = 1, int limit = 20}) =>
      '$baseUrl/api/notifications?page=$page&limit=$limit';
  static String deleteNotification(String id) =>
      '$baseUrl/api/notifications/$id';
  static String get clearAllNotifications =>
      '$baseUrl/api/notifications/clear-all';
  static String markNotificationAsRead(String id) =>
      '$baseUrl/api/notifications/$id/read';
  static String get markAllNotificationsAsRead =>
      '$baseUrl/api/notifications/read-all';
  static String get unreadNotificationCount =>
      '$baseUrl/api/notifications/unread-count';

  // App Version & Update
  static String appVersion([String platform = 'android']) =>
      '$baseUrl/api/app/version?platform=$platform';

  // Deep Link Sharing URLs
  static String shareVideoUrl(String videoId) => '$baseUrl/video/$videoId';
  static String shareProfileUrl(String userId) => '$baseUrl/profile/$userId';

  // Free & Store-Compliant Music APIs
  static const String audiusApiUrl = 'https://api.audius.co/v1';
  static const String audiusAppName = 'Skilltok';

  // Optional Jamendo Developer API
  static String get jamendoClientId =>
      dotenv.env['JAMENDO_CLIENT_ID'] ?? '56b30c92';
  static const String jamendoTracksUrl = 'https://api.jamendo.com/v3.0/tracks/';
}
