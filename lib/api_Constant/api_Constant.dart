class ApiConstants {
  ApiConstants._();


  // static const String baseUrl = 'http://10.108.61.218:5002/v2';
   static const String baseUrl = 'https://api.skilltok.social/v2';
   // static const String baseUrl = 'https://api.skilltok.social';

  // Auth
  static const String sendOtp       = '$baseUrl/api/auth/send-otp';
  static const String verifyOtp     = '$baseUrl/api/auth/verify-otp';
  static const String signup        = '$baseUrl/api/auth/signup';
  static const String login         = '$baseUrl/api/auth/login';
  static const String refreshToken  = '$baseUrl/api/auth/refresh';
  static const String logout        = '$baseUrl/api/auth/logout';
  static const String resetPassword = '$baseUrl/api/auth/reset-password';
  static const String becomeCreator = '$baseUrl/api/auth/become-creator';
  static String checkUsername(String username) => '$baseUrl/api/auth/check-username?username=${Uri.encodeComponent(username)}';
  static String suggestUsernames([String? base]) => '$baseUrl/api/auth/suggest-usernames${base != null && base.isNotEmpty ? '?base=${Uri.encodeComponent(base)}' : ''}';


  // Interests
  static const String interest        = '$baseUrl/api/interests';
  static const String searchInterests = '$baseUrl/api/interests/search';
  static String interestById(String id) => '$baseUrl/api/interests/$id';
  static String addUserInterests(String userId) => '$baseUrl/api/interests/user/$userId/add';
  static String userInterests(String userId) => '$baseUrl/api/interests/user/$userId';

  // Users
  static const String myProfile   = '$baseUrl/api/users/me';
  static const String updateAvatar = '$baseUrl/api/users/me/avatar';
  static const String updateFcmToken = '$baseUrl/api/users/me/fcm-token';
  static const String updatePushNotifications = '$baseUrl/api/users/me/push-notifications';
  static const String deactivateAccount = '$baseUrl/api/users/me/deactivate';
  static const String reactivateAccount = '$baseUrl/api/users/me/reactivate';
  static String userById(String id) => '$baseUrl/api/users/$id';
  static String getUserProfile(String id) => userById(id);

  // Creator
  static String creatorProfile(String userId) => '$baseUrl/api/creator/$userId';
  static String creatorVideos(String userId)  => '$baseUrl/api/creator/$userId/videos';
  static const String updateCreator = '$baseUrl/api/creator/me';

  // Videos
  static const String uploadVideo = '$baseUrl/api/videos';
  static const String videoFeed   = '$baseUrl/api/videos/feed';
  static const String myvideos   = '$baseUrl/api/videos/my-videos';
  static const String followingFeed = '$baseUrl/api/videos/following-feed';
  static String videoById(String id)   => '$baseUrl/api/videos/$id';
  static String recordView(String id)  => '$baseUrl/api/videos/$id/view';
  static String deleteVideo(String id) => '$baseUrl/api/videos/$id';

  // Stories
  static const String uploadStory = '$baseUrl/api/stories';
  static const String storyFeed   = '$baseUrl/api/stories/feed';
  static String storyById(String id)        => '$baseUrl/api/stories/$id';
  static String recordStoryView(String id)  => '$baseUrl/api/stories/$id/view';
  static String storyViewers(String id) => '$baseUrl/api/stories/$id/viewers';
  static String deleteStory(String id)      => '$baseUrl/api/stories/$id';

  // Likes
  static String toggleLike(String videoId)   => '$baseUrl/api/likes/$videoId';
  static String likeStatus(String videoId)   => '$baseUrl/api/likes/$videoId/status';
  static String likeCount(String videoId)    => '$baseUrl/api/likes/$videoId/count';
  static String myLikes()                    => '$baseUrl/api/likes/my-likes';

  // Comments
  static String addComment(String videoId)    => '$baseUrl/api/comments/$videoId';
  static String getComments(String videoId)   => '$baseUrl/api/comments/$videoId';
  static String deleteComment(String commentId) => '$baseUrl/api/comments/$commentId';
  static String toggleCommentLike(String commentId) => '$baseUrl/api/comments/like/$commentId';
  static String getCommentReplies(String commentId) => '$baseUrl/api/comments/replies/$commentId';


  // Follows
  static String follow(String creatorUserId)      => '$baseUrl/api/follows/$creatorUserId';
  static String followExplicit(String creatorUserId) => '$baseUrl/api/follows/$creatorUserId/follow';
  static String unfollow(String creatorUserId)    => '$baseUrl/api/follows/$creatorUserId/unfollow';  // UPDATED
  static String followers(String userId)          => '$baseUrl/api/follows/$userId/followers';
  static String following(String userId)          => '$baseUrl/api/follows/$userId/following';
  static String followStatus(String creatorUserId) => '$baseUrl/api/follows/$creatorUserId/status';
  static String followCount(String userId)        => '$baseUrl/api/follows/$userId/count';

  // Communities
  static const String createCommunity   = '$baseUrl/api/communities';  // POST: Create a new community (Authentication required)
  static const String listCommunities   = '$baseUrl/api/communities'; // GET: List all available communities (Authentication required)
  static String communityById(String id)      => '$baseUrl/api/communities/$id';    // GET: Get specific community details by ID
  static String joinCommunity(String id)      => '$baseUrl/api/communities/$id/join'; // POST: Join a community (Authentication required)
  static String leaveCommunity(String id)     => '$baseUrl/api/communities/$id/leave';    // POST: Leave a community (Authentication required)
  static String getCommunityMembers(String id) => '$baseUrl/api/communities/$id/members';    // GET: List all members of a community
  static String updateCommunity(String id)    => '$baseUrl/api/communities/$id'; // PATCH: Update community details (Owner only)
  static String communityMessages(String id)  => '$baseUrl/api/communities/$id/messages'; 
  static String reactToMessage(String communityId, String messageId) => '$baseUrl/api/communities/$communityId/messages/$messageId/react';
  static String communitySettings(String id)  => '$baseUrl/api/communities/$id/settings'; 
  static String updateMemberRole(String id, String userId) => '$baseUrl/api/communities/$id/members/$userId/role'; 
  static String deleteCommunity(String id)    => '$baseUrl/api/communities/$id'; // DELETE: Delete a community (Owner only)
  static const String uploadMedia = '$baseUrl/api/upload';
  // Explore
  static const String explore = '$baseUrl/api/explore';
  // Payment & Coupons
  static const String verifyIap = '$baseUrl/api/payment/verify-iap';
  static const String redeemCoupon = '$baseUrl/api/coupons/redeem';

  // Notifications
  static String getNotifications({int page = 1, int limit = 20}) => '$baseUrl/api/notifications?page=$page&limit=$limit';
  static String deleteNotification(String id) => '$baseUrl/api/notifications/$id';
  static const String clearAllNotifications = '$baseUrl/api/notifications/clear-all';
  static String markNotificationAsRead(String id) => '$baseUrl/api/notifications/$id/read';
  static const String markAllNotificationsAsRead = '$baseUrl/api/notifications/read-all';
  static const String unreadNotificationCount = '$baseUrl/api/notifications/unread-count';

  // App Version & Update
  static String appVersion([String platform = 'android']) => '$baseUrl/api/app/version?platform=$platform';

  // Deep Link Sharing URLs (Routed directly to Spring Boot backend)
  static String shareVideoUrl(String videoId) => '$baseUrl/video/$videoId';
  static String shareProfileUrl(String userId) => '$baseUrl/profile/$userId';

  // Free & Store-Compliant Music APIs (Creative Commons & Artist Audio)
  static const String audiusApiUrl = 'https://api.audius.co/v1';
  static const String audiusAppName = 'Skilltok';

  // Optional Jamendo Developer API
  static const String jamendoClientId = '56b30c92'; // Optional Jamendo Client ID
  static const String jamendoTracksUrl = 'https://api.jamendo.com/v3.0/tracks/';
}