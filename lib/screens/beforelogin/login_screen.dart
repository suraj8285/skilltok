import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/app_update_service.dart';
import '../../routes/app_routes.dart';
import '../../core/services/deep_link_service.dart';
import '../mainapp/video_reel_screen.dart';
import '../mainapp/profile_screen.dart';
import 'package:flutter/gestures.dart';
import '../../core/utils/helpers.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isTermsAccepted = false;

  bool obscurePassword = true;

  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final AuthController _authController = Get.find<AuthController>();
  Worker? _deepLinkWorker;
  Worker? _profileDeepLinkWorker;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _fadeController.forward();

    _emailFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));

    emailController.addListener(() => setState(() {}));
    passwordController.addListener(() => setState(() {}));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingDeepLink();
      _deepLinkWorker = ever(
        pendingDeepLinkVideo,
        (_) => _checkPendingDeepLink(),
      );
      _checkPendingProfileDeepLink();
      _profileDeepLinkWorker = ever(
        pendingDeepLinkProfile,
        (_) => _checkPendingProfileDeepLink(),
      );

      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted && Get.isRegistered<AppUpdateService>()) {
          AppUpdateService.to.checkForUpdate(isManual: false);
        }
      });
    });
  }

  void _checkPendingDeepLink() {
    print(
      "LoginScreen: _checkPendingDeepLink called, isLoggedIn: ${_authController.isLoggedIn}",
    );
    if (_authController.isLoggedIn) return;

    final videoMap = pendingDeepLinkVideo.value;
    final currentRoute = Get.currentRoute;
    print(
      "LoginScreen: pending video is null: ${videoMap == null}, currentRoute: $currentRoute",
    );
    if (videoMap != null) {
      if (currentRoute.contains('VideoReel') ||
          currentRoute.contains('video-reel')) {
        print(
          "LoginScreen: Already on VideoReelScreen, clearing pending link and skipping push",
        );
        pendingDeepLinkVideo.value = null;
        return;
      }
      pendingDeepLinkVideo.value = null; // Clear it to avoid duplicate triggers
      print(
        "LoginScreen: Cleared pendingDeepLinkVideo and scheduled push in 500ms",
      );

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          if (Get.currentRoute.contains('VideoReel') ||
              Get.currentRoute.contains('video-reel')) {
            print(
              "LoginScreen: Already on VideoReelScreen after delay, skipping push",
            );
            return;
          }
          print("LoginScreen: Pushing VideoReelScreen now via Get.to");
          Get.to(
            () => VideoReelScreen(videos: [videoMap], initialIndex: 0),
            preventDuplicates: false,
          );
        } else {
          print(
            "LoginScreen: Skipped pushing VideoReelScreen because LoginScreen is not mounted anymore",
          );
        }
      });
    }
  }

  void _checkPendingProfileDeepLink() {
    print(
      "LoginScreen: _checkPendingProfileDeepLink called, isLoggedIn: ${_authController.isLoggedIn}",
    );
    if (_authController.isLoggedIn) return;

    final userId = pendingDeepLinkProfile.value;
    final currentRoute = Get.currentRoute;
    print("LoginScreen: pending userId: $userId, currentRoute: $currentRoute");
    if (userId != null && userId.isNotEmpty) {
      pendingDeepLinkProfile.value =
          null; // Clear it to avoid duplicate triggers
      print(
        "LoginScreen: Cleared pendingDeepLinkProfile and scheduled push in 500ms",
      );

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          if (Get.currentRoute == '/profile/$userId' ||
              Get.currentRoute.contains(userId)) {
            print("LoginScreen: Already showing profile screen, skipping push");
            return;
          }
          print(
            "LoginScreen: Pushing ProfileScreen now via Get.to for userId: $userId",
          );
          Get.to(() => ProfileScreen(userId: userId), preventDuplicates: true);
        } else {
          print(
            "LoginScreen: Skipped pushing ProfileScreen because LoginScreen is not mounted",
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _deepLinkWorker?.dispose();
    _profileDeepLinkWorker?.dispose();
    _fadeController.dispose();
    emailController.dispose();
    passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool isValidEmail(String email) =>
      RegExp(r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$").hasMatch(email);

  bool get _isEmailValid {
    final email = emailController.text.trim().toLowerCase();
    return email.isNotEmpty && isValidEmail(email);
  }

  bool get _isPasswordValid {
    final password = passwordController.text.trim();
    return password.isNotEmpty;
  }

  String? get _combinedError {
    final emailTouched = emailController.text.trim().isNotEmpty;
    final passwordTouched = passwordController.text.trim().isNotEmpty;

    final emailBad = emailTouched && !_isEmailValid;
    final passwordBad = passwordTouched && !_isPasswordValid;

    if (emailBad && passwordBad) {
      return "Please enter valid email and password";
    } else if (emailBad) {
      return "Please enter a valid email";
    } else if (passwordBad) {
      return "Please enter a valid password";
    }
    return null;
  }

  bool get _canSubmit {
    return _isEmailValid && _isPasswordValid;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return Scaffold(
        backgroundColor: isDark ? AppColors.backgroundDark : Colors.transparent,
        body: Stack(
          children: [
            if (isDark) ...[
              Positioned(
                top: -100,
                right: -60,
                child: _GlowBlob(
                  color: AppColors.primaryPurple.withValues(alpha: 0.18),
                  size: 280,
                ),
              ),
              Positioned(
                bottom: -80,
                left: -60,
                child: _GlowBlob(
                  color: AppColors.accent.withValues(alpha: 0.13),
                  size: 260,
                ),
              ),
            ] else ...[
              Positioned.fill(
                child: Image.asset(
                  'assets/light_theme.jpeg',
                  fit: BoxFit.cover,
                ),
              ),
            ],
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Column(
                              children: [
                                _LogoBadge(isDark: isDark),
                                const SizedBox(height: 16),
                                Text(
                                  "Welcome back",
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white
                                        : Colors.black87,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "good to see you again 👋",
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.4)
                                        : Colors.black54,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 40),

                          _FieldLabel(label: "Email", isDark: isDark),
                          const SizedBox(height: 6),
                          _InputField(
                            controller: emailController,
                            focusNode: _emailFocus,
                            hint: "hello@example.com",
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            isDark: isDark,
                          ),

                          const SizedBox(height: 16),

                          _FieldLabel(label: "Password", isDark: isDark),
                          const SizedBox(height: 6),
                          _PasswordField(
                            controller: passwordController,
                            focusNode: _passwordFocus,
                            obscure: obscurePassword,
                            onToggle: () => setState(
                              () => obscurePassword = !obscurePassword,
                            ),
                            isDark: isDark,
                          ),

                          // ── Error message (email / password / both) ──
                          if (_combinedError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8, left: 4),
                              child: Text(
                                _combinedError!,
                                style: const TextStyle(
                                  color: Color(0xffFF6B6B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),

                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () =>
                                  Get.toNamed(AppRoutes.forgotPassword),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                "Forgot password?",
                                style: TextStyle(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.9,
                                  ),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          Obx(() {
                            final loading = _authController.isLoading.value;
                            return SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: loading
                                  ? const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          color: AppColors.accent,
                                          strokeWidth: 2.5,
                                        ),
                                      ),
                                    )
                                  : AnimatedOpacity(
                                      opacity: _canSubmit ? 1.0 : 0.45,
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppColors.accent,
                                              AppColors.accentDark,
                                            ],
                                          ),
                                          boxShadow: _canSubmit
                                              ? [
                                                  BoxShadow(
                                                    color: AppColors.accent
                                                        .withValues(alpha: 0.3),
                                                    blurRadius: 20,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                ]
                                              : [],
                                        ),
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.transparent,
                                            shadowColor: Colors.transparent,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                          onPressed: _canSubmit
                                              ? () => _authController.login(
                                                  email: emailController.text
                                                      .trim()
                                                      .toLowerCase(),
                                                  password: passwordController
                                                      .text
                                                      .trim(),
                                                )
                                              : null,
                                          child: const Text(
                                            "Log in",
                                            style: TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                              letterSpacing: 0.3,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                            );
                          }),

                          // const SizedBox(height: 24),
                          const SizedBox(height: 20),

                          Center(
                            child: RichText(
                              textAlign: TextAlign.center,
                              text: TextSpan(
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.45)
                                      : Colors.black54,
                                  fontSize: 12,
                                ),
                                children: [
                                  const TextSpan(
                                    text: "By continuing, you agree to our ",
                                  ),
                                  TextSpan(
                                    text: "Terms & Conditions",
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    recognizer: TapGestureRecognizer()
                                      ..onTap = () {
                                        Helpers.openUrl(
                                          'https://skilltok.social/terms&conditions',
                                        );
                                      },
                                  ),
                                  const TextSpan(text: " & "),
                                  TextSpan(
                                    text: "Privacy Policy",
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    recognizer: TapGestureRecognizer()
                                      ..onTap = () {
                                        Helpers.openUrl(
                                          'https://skilltok.social/privacy&policy',
                                        );
                                      },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.grey.shade300,
                                  thickness: 1,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  "new here?",
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.3)
                                        : Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.grey.shade300,
                                  thickness: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.grey.shade300,
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => Get.toNamed(AppRoutes.signup),
                              child: Text(
                                "Create an account",
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.75)
                                      : Colors.black87,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ── Sub-widgets ──────────────────────────────────────────────

class _LogoBadge extends StatelessWidget {
  final bool isDark;
  const _LogoBadge({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accent.withValues(alpha: 0.08),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Center(
        child: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [AppColors.accent, AppColors.primaryPurple],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          child: const Icon(
            Icons.play_circle_fill_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool isDark;
  const _FieldLabel({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: isDark
            ? Colors.white.withValues(alpha: 0.6)
            : Colors.grey.shade700,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData icon;
  final TextInputType keyboardType;
  final bool isDark;

  const _InputField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    required this.keyboardType,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isDark ? const Color(0xff141420) : Colors.grey.shade100,
        border: Border.all(
          color: isFocused
              ? AppColors.accent.withValues(alpha: 0.6)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.grey.shade300),
          width: 1.5,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.08),
                  blurRadius: 12,
                ),
              ]
            : [],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.none,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: isDark
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.grey.shade400,
            fontSize: 15,
          ),
          prefixIcon: Icon(
            icon,
            color: isFocused
                ? AppColors.accent
                : (isDark
                      ? Colors.white.withValues(alpha: 0.3)
                      : Colors.grey.shade600),
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool obscure;
  final VoidCallback onToggle;
  final bool isDark;

  const _PasswordField({
    required this.controller,
    required this.focusNode,
    required this.obscure,
    required this.onToggle,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isDark ? const Color(0xff141420) : Colors.grey.shade100,
        border: Border.all(
          color: isFocused
              ? AppColors.accent.withValues(alpha: 0.6)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.grey.shade300),
          width: 1.5,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.08),
                  blurRadius: 12,
                ),
              ]
            : [],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black87,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          hintText: "your password",
          hintStyle: TextStyle(
            color: isDark
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.grey.shade400,
            fontSize: 15,
          ),
          prefixIcon: Icon(
            Icons.lock_outline_rounded,
            color: isFocused
                ? AppColors.accent
                : (isDark
                      ? Colors.white.withValues(alpha: 0.3)
                      : Colors.grey.shade600),
            size: 20,
          ),
          suffixIcon: IconButton(
            onPressed: onToggle,
            icon: Icon(
              obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.3)
                  : Colors.grey.shade600,
              size: 20,
            ),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowBlob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color, blurRadius: size * 0.8, spreadRadius: 0),
        ],
      ),
    );
  }
}
