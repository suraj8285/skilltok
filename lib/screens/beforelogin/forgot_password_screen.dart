import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../routes/app_routes.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final emailController = TextEditingController();
  final otpController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final FocusNode _emailFocus = FocusNode();
  final FocusNode _otpFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmPasswordFocus = FocusNode();

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool isOtpSent = false;

  int _resendTimer = 30;
  bool _canResend = false;
  Timer? _timer;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final AuthController _authController = Get.find<AuthController>();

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
    _otpFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));
    _confirmPasswordFocus.addListener(() => setState(() {}));

    emailController.addListener(() => setState(() {}));
    otpController.addListener(() => setState(() {}));
    passwordController.addListener(() => setState(() {}));
    confirmPasswordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fadeController.dispose();
    emailController.dispose();
    otpController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    _emailFocus.dispose();
    _otpFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _timer?.cancel();
    setState(() {
      _resendTimer = 30;
      _canResend = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendTimer > 1) {
        setState(() => _resendTimer--);
      } else {
        setState(() => _canResend = true);
        timer.cancel();
      }
    });
  }

  bool isValidEmail(String email) =>
      RegExp(r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$").hasMatch(email);

  bool get _isEmailValid {
    final email = emailController.text.trim().toLowerCase();
    return email.isNotEmpty && isValidEmail(email);
  }

  bool get _canSendOtp => _isEmailValid;

  bool get _hasResetInputs {
    final otp = otpController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();
    return otp.isNotEmpty && password.isNotEmpty && confirmPassword.isNotEmpty;
  }

  Future<void> _handleSendOtp() async {
    if (!_canSendOtp) return;
    final email = emailController.text.trim().toLowerCase();
    final sent = await _authController.sendOtp(email: email, purpose: 'reset');
    if (sent) {
      setState(() {
        isOtpSent = true;
      });
      _startResendTimer();
      _otpFocus.requestFocus();
    }
  }

  Future<void> _handleResetPassword() async {
    final email = emailController.text.trim().toLowerCase();
    final otp = otpController.text.trim();
    final password = passwordController.text.trim();
    final confirmPassword = confirmPasswordController.text.trim();

    if (otp.length < 4) {
      Get.snackbar(
        'Invalid OTP',
        'Please enter a valid OTP code',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xffFF4D4D),
        colorText: Colors.white,
        borderRadius: 12,
        margin: const EdgeInsets.all(16),
      );
      return;
    }

    if (password.length < 6) {
      Get.snackbar(
        'Weak Password',
        'Password must be at least 6 characters long',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xffFF4D4D),
        colorText: Colors.white,
        borderRadius: 12,
        margin: const EdgeInsets.all(16),
      );
      return;
    }

    if (password != confirmPassword) {
      Get.snackbar(
        'Password Mismatch',
        'Passwords do not match',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xffFF4D4D),
        colorText: Colors.white,
        borderRadius: 12,
        margin: const EdgeInsets.all(16),
      );
      return;
    }

    final success = await _authController.resetPassword(
      email: email,
      otp: otp,
      newPassword: password,
    );

    if (success) {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  Widget _buildSendOtpButton() {
    return Obx(() {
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
                opacity: _canSendOtp ? 1.0 : 0.45,
                duration: const Duration(milliseconds: 200),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      colors: [AppColors.accent, AppColors.accentDark],
                    ),
                    boxShadow: _canSendOtp
                        ? [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.3),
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
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _canSendOtp ? _handleSendOtp : null,
                    child: const Text(
                      "Send OTP Code",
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
    });
  }

  Widget _buildResetPasswordButton() {
    return Obx(() {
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
                opacity: _hasResetInputs ? 1.0 : 0.45,
                duration: const Duration(milliseconds: 200),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      colors: [AppColors.accent, AppColors.accentDark],
                    ),
                    boxShadow: _hasResetInputs
                        ? [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.3),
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
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _hasResetInputs ? _handleResetPassword : null,
                    child: const Text(
                      "Reset Password",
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
    });
  }

  List<Widget> _buildResetStepFields(bool isDark) {
    return [
      const SizedBox(height: 16),
      _FieldLabel(label: "OTP Code", isDark: isDark),
      const SizedBox(height: 6),
      _InputField(
        controller: otpController,
        focusNode: _otpFocus,
        hint: "Enter 6-digit OTP",
        icon: Icons.pin_outlined,
        keyboardType: TextInputType.number,
        isDark: isDark,
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _canResend
                ? "Didn't receive code?"
                : "Resend code in ${_resendTimer}s",
            style: TextStyle(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.5)
                  : Colors.black54,
              fontSize: 12,
            ),
          ),
          if (_canResend)
            GestureDetector(
              onTap: () async {
                _startResendTimer();
                await _authController.sendOtp(
                  email: emailController.text.trim().toLowerCase(),
                  purpose: 'reset',
                );
              },
              child: const Text(
                "Resend OTP",
                style: TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _FieldLabel(label: "New Password", isDark: isDark),
      const SizedBox(height: 6),
      _PasswordField(
        controller: passwordController,
        focusNode: _passwordFocus,
        obscure: obscurePassword,
        hint: "enter new password",
        onToggle: () => setState(() => obscurePassword = !obscurePassword),
        isDark: isDark,
      ),
      const SizedBox(height: 16),
      _FieldLabel(label: "Confirm New Password", isDark: isDark),
      const SizedBox(height: 6),
      _PasswordField(
        controller: confirmPasswordController,
        focusNode: _confirmPasswordFocus,
        obscure: obscureConfirmPassword,
        hint: "re-enter new password",
        onToggle: () =>
            setState(() => obscureConfirmPassword = !obscureConfirmPassword),
        isDark: isDark,
      ),
      if (confirmPasswordController.text.isNotEmpty &&
          confirmPasswordController.text != passwordController.text) ...[
        const Padding(
          padding: EdgeInsets.only(top: 4, left: 4),
          child: Text(
            "Passwords do not match",
            style: TextStyle(
              color: Color(0xffFF6B6B),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
      const SizedBox(height: 28),
      _buildResetPasswordButton(),
    ];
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
              Positioned.fill(
                child: Image.asset(
                  'assets/background_skilltok.png',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: -100,
                left: -60,
                child: _GlowBlob(
                  color: AppColors.primaryPurple.withValues(alpha: 0.18),
                  size: 280,
                ),
              ),
              Positioned(
                bottom: -80,
                right: -60,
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
                          // Back Button
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              onPressed: () => Get.back(),
                              icon: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: isDark ? Colors.white : Colors.black87,
                                size: 20,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ),
                          const SizedBox(height: 20),

                          Center(
                            child: Column(
                              children: [
                                _LogoBadge(isDark: isDark),
                                const SizedBox(height: 16),
                                Text(
                                  "Forgot Password",
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white
                                        : Colors.black87,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isOtpSent
                                      ? "Enter the OTP code sent to your email"
                                      : "Enter your registered email to receive an OTP",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.45)
                                        : Colors.black54,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 36),

                          // Email Field
                          _FieldLabel(label: "Email", isDark: isDark),
                          const SizedBox(height: 6),
                          _InputField(
                            controller: emailController,
                            focusNode: _emailFocus,
                            hint: "hello@example.com",
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            readOnly: isOtpSent,
                            isDark: isDark,
                            suffixIcon: isOtpSent
                                ? TextButton(
                                    onPressed: () {
                                      setState(() {
                                        isOtpSent = false;
                                      });
                                    },
                                    child: const Text(
                                      "Change",
                                      style: TextStyle(
                                        color: AppColors.accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                : null,
                          ),

                          if (!isOtpSent) ...[
                            const SizedBox(height: 28),
                            _buildSendOtpButton(),
                          ] else ...[
                            ..._buildResetStepFields(isDark),
                          ],

                          const SizedBox(height: 24),

                          Center(
                            child: GestureDetector(
                              onTap: () => Get.back(),
                              child: Text(
                                "Back to Login",
                                style: TextStyle(
                                  color: isDark
                                      ? AppColors.accent
                                      : Colors.black87,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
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
        color: AppColors.accent.withValues(alpha: isDark ? 0.08 : 0.12),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: isDark ? 0.35 : 0.5),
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
            Icons.lock_reset_rounded,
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
  final bool readOnly;
  final Widget? suffixIcon;
  final bool isDark;

  const _InputField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    required this.keyboardType,
    required this.isDark,
    this.readOnly = false,
    this.suffixIcon,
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
        readOnly: readOnly,
        textCapitalization: TextCapitalization.none,
        style: TextStyle(
          color: readOnly
              ? (isDark ? Colors.white70 : Colors.black54)
              : (isDark ? Colors.white : Colors.black87),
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
          suffixIcon: suffixIcon,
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
  final String hint;
  final VoidCallback onToggle;
  final bool isDark;

  const _PasswordField({
    required this.controller,
    required this.focusNode,
    required this.obscure,
    required this.hint,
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
          hintText: hint,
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
