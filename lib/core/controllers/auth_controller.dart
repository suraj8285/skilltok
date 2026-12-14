import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:get/get.dart' hide FormData, MultipartFile, Response;
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_Constant/api_Constant.dart';
import '../../routes/app_routes.dart';
import '../services/notification_service.dart';
import '../services/story_cache_service.dart';
import '../utils/curl_logger.dart';
import 'like_controller.dart';
import 'community_controller.dart';
import 'theme_controller.dart';

class AuthController extends GetxController with WidgetsBindingObserver {
  final isLoading = false.obs;
  final isSignupSuccess = false.obs;
  final token = ''.obs;
  final refreshToken = ''.obs;
  final userId = ''.obs;
  final username = ''.obs;
  final role = ''.obs;
  final name = ''.obs;
  final pronouns = ''.obs;
  final bio = ''.obs;
  final gender = ''.obs;
  final links = ''.obs;
  final isProfileLoading = false.obs;
  final isSavingProfile = false.obs;
  final isAuthLoaded = false.obs;
  final hasPaid = false.obs;

  // Username Suggestions & Availability State
  final usernameSuggestions = <String>[].obs;
  final isLoadingSuggestions = false.obs;
  final isCheckingUsername = false.obs;
  final isUsernameAvailable = RxnBool();
  final usernameFeedback = ''.obs;

  late final Dio _dio;
  Dio get dio => _dio;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _initDio();
    _loadSavedToken();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && isLoggedIn) {
      print('App resumed: re-checking profile & payment status from server');
      fetchMyProfile();
    }
  }

  void _initDio() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    final adapter = IOHttpClientAdapter();
    adapter.onHttpClientCreate = (HttpClient client) {
      client.badCertificateCallback =
          (X509Certificate cert, String host, int port) {
            print('SSL bypass for: $host:$port');
            return true;
          };
      return client;
    };
    _dio.httpClientAdapter = adapter;

    CurlLogger.attach(_dio);
  }

  Future<void> _loadSavedToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString('token') ?? '';
      final savedRefreshToken = prefs.getString('refreshToken') ?? '';
      final savedUserId = prefs.getString('userId') ?? '';
      final savedUsername = prefs.getString('username') ?? '';
      final savedRole = prefs.getString('userRole') ?? '';
      final savedHasPaid = prefs.getBool('skilltok_payment_completed') ?? false;

      if (savedToken.isNotEmpty) {
        token.value = savedToken;
        refreshToken.value = savedRefreshToken;
        userId.value = savedUserId;
        username.value = savedUsername;
        role.value = savedRole;
        hasPaid.value = savedHasPaid;

        await fetchMyProfile();
      }
    } catch (e) {
      print('_loadSavedToken error: $e');
    } finally {
      isAuthLoaded.value = true;
    }
  }

  Future<bool> sendOtp({
    required String email,
    String purpose = 'signup',
  }) async {
    isLoading.value = true;
    try {
      print('sendOtp attempt: $email with purpose: $purpose');
      final response = await _dio.post(
        ApiConstants.sendOtp,
        data: {'email': email, 'purpose': purpose, 'type': purpose},
      );

      print('sendOtp status: ${response.statusCode}');
      print('sendOtp data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        Get.snackbar(
          'OTP Sent',
          'Verification code sent to $email',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xff4CFFCF).withValues(alpha: 0.9),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
        return true;
      } else {
        _showError(_extractError(response.data, 'Failed to send OTP'));
        return false;
      }
    } on DioException catch (e) {
      print('sendOtp error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to send OTP'));
      return false;
    } catch (e) {
      print('sendOtp unknown: $e');
      _showError('Something went wrong. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> verifyOtp({
    required String email,
    required String otp,
    String purpose = 'signup',
  }) async {
    isLoading.value = true;
    try {
      print('verifyOtp attempt: $email');
      final response = await _dio.post(
        ApiConstants.verifyOtp,
        data: {
          'email': email,
          'otp': otp,
          'code': otp,
          'purpose': purpose,
          'type': purpose,
        },
      );

      print('verifyOtp status: ${response.statusCode}');
      print('verifyOtp data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else if (response.statusCode == 404) {
        print(
          'verifyOtp: 404 Route not found on backend. Falling back directly to signup.',
        );
        return true;
      } else {
        _showError(_extractError(response.data, 'Invalid OTP code'));
        return false;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        print(
          'verifyOtp DioException 404: Route not found on backend. Falling back directly to signup.',
        );
        return true;
      }
      print('verifyOtp error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Invalid OTP code'));
      return false;
    } catch (e) {
      print('verifyOtp unknown: $e');
      _showError('Failed to verify OTP. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    isLoading.value = true;
    try {
      print('resetPassword attempt: $email');
      final response = await _dio.post(
        ApiConstants.resetPassword,
        data: {
          'email': email,
          'otp': otp,
          'code': otp,
          'newPassword': newPassword,
          'password': newPassword,
        },
      );

      print('resetPassword status: ${response.statusCode}');
      print('resetPassword data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        Get.snackbar(
          'Success',
          'Password reset successfully. Please log in with your new password.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xff4CFFCF).withValues(alpha: 0.9),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
        return true;
      } else {
        _showError(_extractError(response.data, 'Failed to reset password'));
        return false;
      }
    } on DioException catch (e) {
      print('resetPassword error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to reset password'));
      return false;
    } catch (e) {
      print('resetPassword unknown: $e');
      _showError('Something went wrong. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> signup({
    required String usernameVal,
    required String email,
    required String password,
    required String role,
    String? otp,
  }) async {
    isLoading.value = true;
    isSignupSuccess.value = false;

    try {
      print('Signup attempt: $email');

      final body = <String, dynamic>{
        'username': usernameVal,
        'email': email,
        'password': password,
        'role': role,
      };
      if (otp != null && otp.isNotEmpty) {
        body['otp'] = otp;
        body['code'] = otp;
      }

      final response = await _dio.post(ApiConstants.signup, data: body);

      print('Signup status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        await _saveSession(data);
        isSignupSuccess.value = true;

        Get.snackbar(
          'Welcome!',
          'Account has been created ${data['user']['username']}',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xff4CFFCF).withValues(alpha: 0.9),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
      } else {
        isSignupSuccess.value = false;
        final errorMsg = _extractError(response.data, 'Signup failed');
        if (errorMsg.toLowerCase().contains('username')) {
          isUsernameAvailable.value = false;
          usernameFeedback.value = errorMsg;
        }
        _showError(errorMsg);
      }
    } on DioException catch (e) {
      print('Signup error: ${e.type} | ${e.message}');
      isSignupSuccess.value = false;
      final errorMsg = _parseDioError(e, 'Signup failed');
      if (errorMsg.toLowerCase().contains('username')) {
        isUsernameAvailable.value = false;
        usernameFeedback.value = errorMsg;
      }
      _showError(errorMsg);
    } catch (e) {
      print('Signup unknown: $e');
      isSignupSuccess.value = false;
      _showError('Something went wrong. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  String _lastLoginEmail = '';
  String _lastLoginPassword = '';

  Future<void> login({required String email, required String password}) async {
    isLoading.value = true;
    _lastLoginEmail = email;
    _lastLoginPassword = password;

    try {
      print('Login attempt: $email');

      final response = await _dio.post(
        ApiConstants.login,
        data: {'email': email, 'password': password},
      );

      print('Login status: ${response.statusCode}');
      print('Login response: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        final userMap = (data['user'] is Map)
            ? (data['user'] as Map<String, dynamic>)
            : <String, dynamic>{};

        final bool isReactivated =
            data['account_reactivated'] == true ||
            data['accountReactivated'] == true ||
            data['is_reactivated'] == true ||
            data['reactivated'] == true ||
            userMap['account_reactivated'] == true ||
            userMap['accountReactivated'] == true ||
            userMap['is_reactivated'] == true;

        final bool userIsDeactivated =
            (userMap['is_deactivated'] == true ||
                userMap['isDeactivated'] == true ||
                userMap['deactivated'] == true ||
                userMap['is_active'] == false ||
                userMap['isActive'] == false ||
                userMap['status'] == 'deactivated') &&
            !isReactivated;

        if (userIsDeactivated) {
          await _saveSession(data);
          _showReactivateDialog(email, password);
          return;
        }

        await _saveSession(data);
        await fetchMyProfile();

        if (isReactivated) {
          Get.snackbar(
            'Welcome back!',
            'Your account has been reactivated.',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: const Color(0xff00F5A0).withValues(alpha: 0.9),
            colorText: Colors.black,
            borderRadius: 12,
            margin: const EdgeInsets.all(16),
          );
        }

        // On login, returning users go directly to home (or payment if unpaid)
        if (role.value == 'user' && !hasPaid.value) {
          Get.offAllNamed(AppRoutes.payment);
        } else {
          Get.offAllNamed(AppRoutes.home);
        }
      } else {
        final errText = _extractError(response.data, 'Login failed');
        if (errText.toLowerCase().contains('deactivat')) {
          _showReactivateDialog(email, password);
          return;
        }
        _showError(errText);
      }
    } on DioException catch (e) {
      print('Login error: ${e.type}');
      print('Login status: ${e.response?.statusCode}');
      print('Login response: ${e.response?.data}');

      final responseData = e.response?.data;
      String rawMsg = '';
      if (responseData is Map) {
        rawMsg =
            '${responseData['message']} ${responseData['error']} ${responseData['msg']}';
      } else if (responseData != null) {
        rawMsg = responseData.toString();
      }
      if (e.message != null) {
        rawMsg += ' ${e.message}';
      }

      final lowerMsg = rawMsg.toLowerCase();
      final bool isDeactivated =
          lowerMsg.contains('deactivat') ||
          lowerMsg.contains('de-activat') ||
          (responseData is Map &&
              (responseData['is_deactivated'] == true ||
                  responseData['isDeactivated'] == true ||
                  responseData['account_deactivated'] == true ||
                  responseData['deactivated'] == true));

      if (isDeactivated) {
        _showReactivateDialog(email, password);
        return;
      }

      final statusCode = e.response?.statusCode;

      // Email not registered / does not exist
      if (statusCode == 404) {
        _showError(_extractError(e.response?.data, 'Email is not exist'));
      }
      // Wrong password
      else if (statusCode == 401) {
        _showError(_extractError(e.response?.data, 'Password is incorrect'));
      }
      // Other API errors
      else {
        _showError(_parseDioError(e, 'Login failed'));
      }
    } catch (e) {
      print('Login unknown: $e');
      _showError('Something went wrong. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    final savedRefreshToken = prefs.getString('refreshToken');

    if (savedRefreshToken != null && savedRefreshToken.isNotEmpty) {
      try {
        final logoutDio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 5),
            headers: {'Content-Type': 'application/json'},
          ),
        );
        await logoutDio.post(
          ApiConstants.logout,
          data: {'refresh_token': savedRefreshToken},
          options: Options(headers: authHeader),
        );
      } catch (_) {}
    }

    final isDarkTheme = prefs.getBool(ThemeController.themeKey) ?? true;
    await prefs.clear();
    await prefs.setBool(ThemeController.themeKey, isDarkTheme);
    if (Get.isRegistered<ThemeController>()) {
      Get.find<ThemeController>().isDarkMode.value = isDarkTheme;
    }

    try {
      await storyMediaCacheManager.emptyCache();
      await CacheManager(Config('reels_cache')).emptyCache();
    } catch (_) {}

    token.value = '';
    refreshToken.value = '';
    userId.value = '';
    username.value = '';
    role.value = '';
    name.value = '';
    pronouns.value = '';
    bio.value = '';
    gender.value = '';
    links.value = '';
    userInterests.clear();
    hasPaid.value = false;
    isSignupSuccess.value = false;

    // Reset LikeController & CommunityController data if registered
    if (Get.isRegistered<LikeController>()) {
      Get.find<LikeController>().clearData();
    }
    if (Get.isRegistered<CommunityController>()) {
      Get.find<CommunityController>().clearData();
    }

    Get.offAllNamed(AppRoutes.login);
  }

  Future<bool> deactivateAccount({required String password}) async {
    isLoading.value = true;
    try {
      final response = await _dio.post(
        ApiConstants.deactivateAccount,
        data: {'password': password},
        options: Options(headers: authHeader),
      );

      print('deactivateAccount status: ${response.statusCode}');
      print('deactivateAccount data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        Get.snackbar(
          'Account Deactivated',
          'Your account has been deactivated successfully.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xffFF9800),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
        await logout();
        return true;
      } else {
        _showError(
          _extractError(response.data, 'Failed to deactivate account'),
        );
        return false;
      }
    } on DioException catch (e) {
      print('deactivateAccount error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to deactivate account'));
      return false;
    } catch (e) {
      print('deactivateAccount unknown: $e');
      _showError('Something went wrong. Please try again.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  bool _isReactivating = false;

  Future<bool> reactivateAccount({
    required String email,
    required String password,
  }) async {
    isLoading.value = true;
    _isReactivating = true;

    try {
      print(
        'Calling ApiConstants.login (${ApiConstants.login}) for reactivation...',
      );
      final response = await _dio.post(
        ApiConstants.login,
        data: {
          'email': email,
          'password': password,
          'reactivate': true,
          'is_deactivated': false,
        },
      );

      print('Reactivate login status: ${response.statusCode}');
      print('Reactivate login response: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        await _saveSession(data);
        await fetchMyProfile();

        Get.snackbar(
          'Welcome back!',
          'Your account has been reactivated.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xff00F5A0).withValues(alpha: 0.9),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
        return true;
      } else {
        _showError(
          _extractError(
            response.data,
            'Failed to reactivate account. Please try again.',
          ),
        );
        return false;
      }
    } on DioException catch (e) {
      print('reactivateAccount dio error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to reactivate account'));
      return false;
    } catch (e) {
      print('reactivateAccount unknown error: $e');
      _showError('Failed to reactivate account');
      return false;
    } finally {
      isLoading.value = false;
      _isReactivating = false;
    }
  }

  void _showReactivateDialog([String? email, String? password]) {
    final targetEmail = (email != null && email.isNotEmpty)
        ? email
        : _lastLoginEmail;
    final targetPassword = (password != null && password.isNotEmpty)
        ? password
        : _lastLoginPassword;

    Get.dialog(
      AlertDialog(
        backgroundColor: const Color(0xff141414),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: const Color(0xff00F5A0).withValues(alpha: 0.3),
          ),
        ),
        title: const Row(
          children: [
            Icon(Icons.restart_alt_rounded, color: Color(0xff00F5A0), size: 28),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Reactivate Account?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This account is currently deactivated.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Would you like to reactivate your account and sign in as ${targetEmail.isNotEmpty ? targetEmail : "this user"}?',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Get.back();
              final success = await reactivateAccount(
                email: targetEmail,
                password: targetPassword,
              );
              if (success) {
                if (role.value == 'user' && !hasPaid.value) {
                  Get.offAllNamed(AppRoutes.payment);
                } else {
                  Get.offAllNamed(AppRoutes.home);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff00F5A0),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Reactivate & Sign In',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }

  Future<void> _saveSession(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final user = data['user'] as Map<String, dynamic>;

    final userRole = (user['role'] ?? 'user').toString();
    final accessTok =
        data['access_token']?.toString() ?? data['token']?.toString() ?? '';
    final refreshTok = data['refresh_token']?.toString() ?? '';

    await prefs.setString('token', accessTok);
    if (refreshTok.isNotEmpty) {
      await prefs.setString('refreshToken', refreshTok);
    }
    await prefs.setString('userId', user['id']?.toString() ?? '');
    await prefs.setString('username', user['username']?.toString() ?? '');
    await prefs.setString('userRole', userRole);

    token.value = accessTok;
    refreshToken.value = refreshTok;
    userId.value = user['id']?.toString() ?? '';
    username.value = user['username']?.toString() ?? '';
    name.value =
        user['username']?.toString() ??
        ''; // default name to username initially
    role.value = userRole;

    // Trigger FCM Token sync with backend upon login/signup
    try {
      NotificationService().initialize();
    } catch (e) {
      print('FCM Token sync error on login: $e');
    }
  }

  String _extractError(dynamic data, String fallback) {
    if (data == null) return fallback;
    if (data is Map) {
      return data['error']?.toString() ??
          data['message']?.toString() ??
          fallback;
    }
    return fallback;
  }

  String _parseDioError(DioException e, String fallback) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Unable to connect to the server. Please check your internet connection.';
      case DioExceptionType.connectionError:
        return 'Network error — Please check your internet connection.';
      case DioExceptionType.unknown:
        return 'SSL ya network issue — Please connect to the admin';
      default:
        return _extractError(e.response?.data, fallback);
    }
  }

  void _showError(String msg) {
    if (!_isReactivating && msg.toLowerCase().contains('deactivat')) {
      _showReactivateDialog(_lastLoginEmail, _lastLoginPassword);
      return;
    }
    Get.snackbar(
      'Error',
      msg,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xffFF4C6A).withValues(alpha: 0.9),
      colorText: Colors.white,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
    );
  }

  bool get isLoggedIn => token.value.isNotEmpty;

  Map<String, String> get authHeader => {
    "Authorization": "Bearer ${token.value}",
  };

  final interests = <Map<String, dynamic>>[].obs;
  final selectedInterestId = ''.obs;
  final isLoadingInterests = false.obs;

  // NEW: User's selected interests - accessible globally throughout the app (populated after login)
  final userInterests = <Map<String, dynamic>>[].obs;
  final isUserInterestsLoading = false.obs;

  Future<void> fetchInterests() async {
    isLoadingInterests.value = true;
    try {
      final response = await _dio.get(
        ApiConstants.interest,
        options: Options(headers: authHeader),
      );

      print('Interests status: ${response.statusCode}');
      print('Interests data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        List<dynamic> list;
        if (data is List) {
          list = data as List<dynamic>;
        } else if (data is Map && data['interests'] is List) {
          list = data['interests'] as List<dynamic>;
        } else if (data is Map && data['data'] is List) {
          list = data['data'] as List<dynamic>;
        } else {
          list = [];
        }
        interests.value = list
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } else {
        _showError(
          _extractError(
            response.data,
            'Failed to load interests. Please try again.',
          ),
        );
      }
    } on DioException catch (e) {
      _showError(
        _parseDioError(e, 'Failed to load interests. Please try again.'),
      );
    } catch (e) {
      print('Interests unknown: $e');
    } finally {
      isLoadingInterests.value = false;
    }
  }

  final avatarUrl = ''.obs;

  Future<void> fetchMyProfile() async {
    isProfileLoading.value = true;
    try {
      final response = await _dio.get(
        ApiConstants.myProfile,
        options: Options(headers: authHeader),
      );

      print('fetchMyProfile status: ${response.statusCode}');
      print('fetchMyProfile data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        final user = (data is Map && data['user'] != null)
            ? Map<String, dynamic>.from(data['user'] as Map)
            : Map<String, dynamic>.from(data as Map);

        avatarUrl.value =
            (user['avatar_url'] ??
                    user['avatarUrl'] ??
                    user['avatar'] ??
                    user['image'] ??
                    '')
                .toString();
        final parsedName =
            (user['name'] ?? user['fullName'] ?? user['full_name'] ?? '')
                .toString();
        username.value = (user['username'] ?? username.value).toString();
        name.value = parsedName.isNotEmpty ? parsedName : username.value;
        pronouns.value = (user['pronouns'] ?? '').toString();
        bio.value = (user['bio'] ?? '').toString();
        gender.value = (user['gender'] ?? 'Prefer not to say').toString();
        links.value = (user['links'] ?? user['link'] ?? '').toString();

        final rawRole =
            (user['role'] ??
                    user['userType'] ??
                    user['user_type'] ??
                    user['accountType'] ??
                    user['account_type'] ??
                    'user')
                .toString()
                .toLowerCase()
                .trim();
        role.value = rawRole;

        final isPaidFromBackend =
            (user['isPaid'] ??
                user['hasPaid'] ??
                user['is_paid'] ??
                user['payment_completed'] ??
                user['paymentCompleted'] ??
                false) ==
            true;
        hasPaid.value = isPaidFromBackend;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userRole', rawRole);
        await prefs.setBool('skilltok_payment_completed', isPaidFromBackend);

        if (user.containsKey('push_notifications_enabled') ||
            user.containsKey('pushNotificationsEnabled')) {
          final pushEnabled =
              (user['push_notifications_enabled'] ??
                  user['pushNotificationsEnabled'] ??
                  true) ==
              true;
          await prefs.setBool('push_notifications_enabled', pushEnabled);
          NotificationService().isPushEnabled.value = pushEnabled;
        }

        // NEW: Parse interests from backend response
        final rawInterests =
            user['interests'] ??
            user['interest'] ??
            user['selectedInterests'] ??
            user['interestIds'] ??
            user['interest_ids'] ??
            [];

        print('Raw interests from backend: $rawInterests');

        await _loadUserInterests(rawInterests);
      }
    } on DioException catch (e) {
      print('fetchMyProfile error: ${e.message}');
    } catch (e) {
      print('fetchMyProfile unknown: $e');
    } finally {
      isProfileLoading.value = false;
    }
  }

  Future<void> _loadUserInterests(dynamic raw) async {
    isUserInterestsLoading.value = true;
    try {
      if (raw is! List || raw.isEmpty) {
        userInterests.clear();
        return;
      }

      final first = raw.first;
      final hasNames =
          first is Map && (first['name'] != null || first['title'] != null);

      if (hasNames) {
        userInterests.value = raw.map<Map<String, dynamic>>((e) {
          final m = Map<String, dynamic>.from(e as Map);
          return {
            'id': (m['id'] ?? m['_id'] ?? m['interest_id'] ?? '').toString(),
            'name': (m['name'] ?? m['title'] ?? 'Interest').toString(),
          };
        }).toList();
        return;
      }

      // Resolve names from full interest list if only IDs are provided
      if (interests.isEmpty) {
        await fetchInterests();
      }

      final ids = raw
          .map((e) => e is Map ? (e['id'] ?? e['_id'] ?? e) : e)
          .toList();
      userInterests.value = ids.map((id) {
        final found = interests.firstWhere(
          (e) => e['id']?.toString() == id.toString(),
          orElse: () => {},
        );
        final name = (found['name'] ?? found['title'] ?? 'Interest $id')
            .toString();
        return {'id': id.toString(), 'name': name};
      }).toList();
    } catch (e) {
      print('_loadUserInterests error: $e');
    } finally {
      isUserInterestsLoading.value = false;
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? username,
    String? pronouns,
    String? bio,
    String? gender,
    String? links,
    String? role,
  }) async {
    isSavingProfile.value = true;
    try {
      final body = <String, dynamic>{};
      if (name != null) body['full_name'] = name;
      if (username != null) body['username'] = username;
      if (pronouns != null) body['pronouns'] = pronouns;
      if (bio != null) body['bio'] = bio;
      if (gender != null) body['gender'] = gender;
      if (links != null) body['links'] = links;
      if (role != null) body['role'] = role;

      final response = await _dio.patch(
        ApiConstants.myProfile,
        data: body,
        options: Options(headers: authHeader),
      );

      print('updateProfile status: ${response.statusCode}');
      print('updateProfile data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        final user = (data is Map && data['user'] != null)
            ? Map<String, dynamic>.from(data['user'] as Map)
            : (data is Map
                  ? Map<String, dynamic>.from(data as Map)
                  : <String, dynamic>{});

        this.name.value =
            (user['name'] ?? user['full_name'] ?? name ?? this.name.value)
                .toString();
        this.username.value =
            (user['username'] ?? username ?? this.username.value).toString();
        this.pronouns.value =
            (user['pronouns'] ?? pronouns ?? this.pronouns.value).toString();
        this.bio.value = (user['bio'] ?? bio ?? this.bio.value).toString();
        this.gender.value = (user['gender'] ?? gender ?? this.gender.value)
            .toString();
        this.links.value = (user['links'] ?? links ?? this.links.value)
            .toString();
        if (role != null || user['role'] != null) {
          final updatedRole =
              (user['role'] ??
                      user['userType'] ??
                      user['accountType'] ??
                      role ??
                      this.role.value)
                  .toString()
                  .toLowerCase()
                  .trim();
          this.role.value = updatedRole;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('userRole', updatedRole);
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('username', this.username.value);

        return true;
      } else {
        _showError(
          _extractError(
            response.data,
            'Profile update failed. Please try again',
          ),
        );
        return false;
      }
    } on DioException catch (e) {
      print('  updateProfile error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Profile update failed. Please try again'));
      return false;
    } catch (e) {
      print('updateProfile unknown: $e');
      _showError('Something went wrong. Please try again');
      return false;
    } finally {
      isSavingProfile.value = false;
    }
  }

  Future<bool> toggleCreatorStatus(bool isCreator) async {
    try {
      final targetRole = isCreator ? 'creator' : 'user';
      final response = await _dio.post(
        ApiConstants.becomeCreator,
        data: {'role': targetRole},
        options: Options(headers: authHeader),
      );
      print('toggleCreatorStatus status: ${response.statusCode}');
      if (response.statusCode == 200 || response.statusCode == 201) {
        role.value = targetRole;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('userRole', targetRole);
        return true;
      }
    } catch (e) {
      print('toggleCreatorStatus error: $e');
    }
    return false;
  }

  Future<bool> updateAvatar(File avatarFile) async {
    isLoading.value = true;
    try {
      final formData = FormData.fromMap({
        'avatar': await MultipartFile.fromFile(
          avatarFile.path,
          filename: avatarFile.path.split('/').last,
        ),
      });

      final response = await _dio.patch(
        ApiConstants.updateAvatar,
        data: formData,
        options: Options(headers: authHeader),
      );

      print('updateAvatar status: ${response.statusCode}');
      print('updateAvatar data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        avatarUrl.value =
            (data['avatar_url'] ?? data['avatarUrl'] ?? data['avatar'] ?? '')
                .toString();

        Get.snackbar(
          'Saved',
          'Your profile photo has been updated successfully.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xff4CFFCF).withValues(alpha: 0.9),
          colorText: Colors.black,
          borderRadius: 12,
          margin: const EdgeInsets.all(16),
        );
        return true;
      } else {
        _showError(_extractError(response.data, 'Failed to update photo.'));
        return false;
      }
    } on DioException catch (e) {
      print('updateAvatar error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to update photo'));
      return false;
    } catch (e) {
      print('updateAvatar unknown: $e');
      _showError('Something went wrong. Please try again');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<int>> getSavedInterestIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('selectedInterestIds') ?? '';
    if (raw.isEmpty) return [];
    return raw
        .split(',')
        .map((e) => int.tryParse(e) ?? 0)
        .where((e) => e != 0)
        .toList();
  }

  Future<bool> saveUserInterests(List<int> interestIds) async {
    isLoading.value = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selectedInterestIds', interestIds.join(','));
      final response = await _dio.post(
        ApiConstants.addUserInterests(userId.value),
        data: {"interestIds": interestIds},
        options: Options(headers: authHeader),
      );

      print('saveUserInterests status: ${response.statusCode}');
      print('saveUserInterests data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        final success = data is Map ? (data['success'] == true) : true;

        if (success) {
          if (data is Map &&
              data['data'] is List &&
              (data['data'] as List).isNotEmpty) {
            userInterests.value = (data['data'] as List)
                .map<Map<String, dynamic>>((e) {
                  final m = Map<String, dynamic>.from(e as Map);
                  return {
                    'id': (m['id'] ?? m['_id'] ?? '').toString(),
                    'name': (m['name'] ?? m['title'] ?? 'Interest').toString(),
                  };
                })
                .toList();
          } else {
            if (interests.isEmpty) {
              await fetchInterests();
            }

            userInterests.value = interestIds.map((id) {
              final found = interests.firstWhere(
                (e) => e['id']?.toString() == id.toString(),
                orElse: () => {},
              );
              final name = (found['name'] ?? found['title'] ?? 'Interest $id')
                  .toString();
              return {'id': id.toString(), 'name': name};
            }).toList();
          }

          userInterests.refresh();
          return true;
        } else {
          _showError(_extractError(data, 'Failed to save interests'));
          return false;
        }
      } else {
        _showError(_extractError(response.data, 'Failed to save interests'));
        return false;
      }
    } on DioException catch (e) {
      print('saveUserInterests error: ${e.type} | ${e.message}');
      _showError(_parseDioError(e, 'Failed to save interests'));
      return false;
    } catch (e) {
      print(' saveUserInterests unknown: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchUsernameSuggestions([String? base]) async {
    isLoadingSuggestions.value = true;
    try {
      final response = await _dio.get(ApiConstants.suggestUsernames(base));
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is Map && data['suggestions'] is List) {
          usernameSuggestions.value =
              List<String>.from((data['suggestions'] as List<dynamic>));
        }
      }
    } catch (e) {
      print('fetchUsernameSuggestions error: $e');
    } finally {
      isLoadingSuggestions.value = false;
    }
  }

  Future<void> checkUsernameAvailability(String query) async {
    final clean = query.trim().toLowerCase();
    if (clean.length < 3) {
      isUsernameAvailable.value = null;
      usernameFeedback.value = '';
      return;
    }

    isCheckingUsername.value = true;
    try {
      final response = await _dio.get(ApiConstants.checkUsername(clean));
      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        isUsernameAvailable.value = data['available'] == true;
        usernameFeedback.value = (data['message'] ?? '').toString();
      } else {
        isUsernameAvailable.value = false;
        usernameFeedback.value = 'Failed to check username';
      }
    } catch (e) {
      print('checkUsernameAvailability error: $e');
      isUsernameAvailable.value = null;
      usernameFeedback.value = '';
    } finally {
      isCheckingUsername.value = false;
    }
  }

  /// Redeem a promotional coupon code (e.g. 1 Month Free or Lifetime Free)
  Future<Map<String, dynamic>> redeemCoupon(String code) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      return {'success': false, 'message': 'Please enter a valid coupon code.'};
    }

    try {
      final response = await _dio.post(
        ApiConstants.redeemCoupon,
        data: {'code': cleanCode},
        options: Options(headers: authHeader),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        hasPaid.value = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('skilltok_payment_completed', true);

        // Refresh user profile in background to get latest subscription details
        await fetchMyProfile();

        final msg = response.data is Map && response.data['message'] != null
            ? response.data['message'].toString()
            : 'Coupon redeemed successfully!';

        return {'success': true, 'message': msg};
      } else {
        final err = _extractError(response.data, 'Failed to redeem coupon');
        return {'success': false, 'message': err};
      }
    } on DioException catch (e) {
      String msg = 'Invalid or expired coupon code';
      if (e.response?.data != null) {
        msg = _extractError(e.response?.data, msg);
      } else if (e.message != null && e.message!.isNotEmpty) {
        msg = e.message!;
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': 'Something went wrong: $e'};
    }
  }
}
