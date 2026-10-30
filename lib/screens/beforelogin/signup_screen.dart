import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/utils/helpers.dart';
import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../routes/app_routes.dart';
import 'package:flutter/gestures.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen>
    with SingleTickerProviderStateMixin {
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool obscurePassword = true;
  bool isAgree = false;

  String _selectedRole = 'user';

  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final AuthController _authController = Get.find<AuthController>();

  Timer? _usernameDebounce;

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
    _usernameFocus.addListener(() => setState(() {}));
    _emailFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authController.fetchUsernameSuggestions();
    });
  }

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    _fadeController.dispose();

    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();

    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();

    super.dispose();
  }

  bool isValidEmail(String email) {
    return RegExp(r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$").hasMatch(email);
  }

  bool isValidPassword(String password) {
    return password.length >= 8 &&
        RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password) &&
        RegExp(r'[!@#$%^&*(),.?":{}|<>_\-\\/\[\]+=`~;]').hasMatch(password);
  }

  void _onUsernameChanged(String val) {
    setState(() {});
    _usernameDebounce?.cancel();

    final clean = val.trim();
    if (clean.length < 3) {
      _authController.isUsernameAvailable.value = null;
      _authController.usernameFeedback.value = '';
      return;
    }

    _usernameDebounce = Timer(const Duration(milliseconds: 400), () {
      _authController.checkUsernameAvailability(clean);
    });
  }

  void _onEmailChanged(String val) {
    setState(() {});
    if (usernameController.text.trim().isEmpty && val.contains('@')) {
      final base = val
          .split('@')
          .first
          .replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
      if (base.length >= 2) {
        _authController.fetchUsernameSuggestions(base);
      }
    }
  }

  bool get _canSubmit {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text.trim();
    final username = usernameController.text.trim();

    final isUsernameOk = _authController.isUsernameAvailable.value != false;

    return email.isNotEmpty &&
        password.isNotEmpty &&
        username.isNotEmpty &&
        isUsernameOk &&
        isValidEmail(email) &&
        isValidPassword(password) &&
        isAgree;
  }

  // ----------------------------------------------------------
  // SIGNUP + OTP VERIFICATION FLOW
  // ----------------------------------------------------------

  Future<void> _createAccount() async {
    if (!_canSubmit) return;

    final email = emailController.text.trim().toLowerCase();

    // Step 1: Send OTP code
    final sent = await _authController.sendOtp(email: email);
    if (!sent) return;

    if (!mounted) return;

    // Step 2: Show OTP modal bottom sheet
    _showOtpModal(context, email);
  }

  void _showOtpModal(BuildContext context, String email) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _OtpVerificationSheet(
        email: email,
        onVerify: (otp) async {
          final verified = await _authController.verifyOtp(
            email: email,
            otp: otp,
          );
          if (!verified) return;

          await _authController.signup(
            usernameVal: usernameController.text.trim(),
            email: email,
            password: passwordController.text.trim(),
            role: _selectedRole,
            otp: otp,
          );

          if (!mounted) return;

          if (_authController.isSignupSuccess.value) {
            if (Navigator.canPop(ctx)) {
              Navigator.of(ctx).pop();
            }

            if (_selectedRole == 'creator') {
              Get.offAllNamed(AppRoutes.interestSelection);
            } else {
              Get.offAllNamed(AppRoutes.payment);
            }
          }
        },
        onResend: () async {
          await _authController.sendOtp(email: email);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: -60,
            child: _GlowBlob(
              color: AppColors.accent.withOpacity(0.18),
              size: 260,
            ),
          ),

          Positioned(
            bottom: -100,
            right: -80,
            child: _GlowBlob(
              color: AppColors.primaryPurple.withOpacity(0.14),
              size: 300,
            ),
          ),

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
                        // ------------------------------------------------
                        // LOGO
                        // ------------------------------------------------
                        Center(
                          child: Column(
                            children: [
                              _LogoBadge(),

                              const SizedBox(height: 16),

                              const Text(
                                "SkillTok",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),

                              const SizedBox(height: 4),

                              Text(
                                "Create your account",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.45),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 36),

                        _FieldLabel(label: "Username"),

                        const SizedBox(height: 6),

                        _InputField(
                          controller: usernameController,
                          focusNode: _usernameFocus,
                          hint: "your_handle",
                          icon: Icons.alternate_email_rounded,
                          keyboardType: TextInputType.text,
                          onChanged: _onUsernameChanged,
                          suffixIcon: Obx(() {
                            if (_authController.isCheckingUsername.value) {
                              return const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.accent,
                                  ),
                                ),
                              );
                            }
                            if (_authController.isUsernameAvailable.value ==
                                true) {
                              return const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.accent,
                                size: 20,
                              );
                            }
                            if (_authController.isUsernameAvailable.value ==
                                false) {
                              return const Icon(
                                Icons.cancel_rounded,
                                color: Color(0xffFF4C6A),
                                size: 20,
                              );
                            }
                            return const SizedBox.shrink();
                          }),
                        ),

                        // Live Feedback text
                        Obx(() {
                          if (_authController
                              .usernameFeedback
                              .value
                              .isNotEmpty) {
                            final isAvail =
                                _authController.isUsernameAvailable.value ==
                                true;
                            return Padding(
                              padding: const EdgeInsets.only(top: 4, left: 4),
                              child: Text(
                                _authController.usernameFeedback.value,
                                style: TextStyle(
                                  color: isAvail
                                      ? AppColors.accent
                                      : const Color(0xffFF4C6A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        }),

                        const SizedBox(height: 10),

                        // Username Suggestions Chips
                        Obx(() {
                          final suggestions =
                              _authController.usernameSuggestions;
                          final loading =
                              _authController.isLoadingSuggestions.value;

                          if (loading) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                      color: Colors.white38,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Generating username suggestions...",
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.4),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          if (suggestions.isEmpty)
                            return const SizedBox.shrink();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 13,
                                    color: AppColors.accent.withOpacity(0.9),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    "Suggested handles:",
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.55),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  InkWell(
                                    onTap: () {
                                      final emailVal = emailController.text
                                          .trim();
                                      final base = emailVal.contains('@')
                                          ? emailVal.split('@').first
                                          : null;
                                      _authController.fetchUsernameSuggestions(
                                        base,
                                      );
                                    },
                                    child: Text(
                                      "Refresh",
                                      style: TextStyle(
                                        color: AppColors.accent.withOpacity(
                                          0.85,
                                        ),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: suggestions.map((sug) {
                                  final isSelected =
                                      usernameController.text.trim() == sug;
                                  return GestureDetector(
                                    onTap: () {
                                      usernameController.text = sug;
                                      _authController
                                              .isUsernameAvailable
                                              .value =
                                          true;
                                      _authController.usernameFeedback.value =
                                          'Username is available';
                                      setState(() {});
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.accent.withOpacity(0.2)
                                            : const Color(0xff181826),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.accent
                                              : Colors.white.withOpacity(0.12),
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        "@$sug",
                                        style: TextStyle(
                                          color: isSelected
                                              ? AppColors.accent
                                              : Colors.white.withOpacity(0.85),
                                          fontSize: 12,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                            ],
                          );
                        }),

                        const SizedBox(height: 12),

                        _FieldLabel(label: "Email"),

                        const SizedBox(height: 6),

                        _InputField(
                          controller: emailController,
                          focusNode: _emailFocus,
                          hint: "hello@example.com",
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: _onEmailChanged,
                        ),

                        const SizedBox(height: 16),

                        _FieldLabel(label: "Password"),

                        const SizedBox(height: 6),

                        _PasswordField(
                          controller: passwordController,
                          focusNode: _passwordFocus,
                          obscure: obscurePassword,
                          onToggle: () {
                            setState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),

                        Text(
                          "Password must contain 8+ characters, a letter, a number, and a special character.",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.4),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ------------------------------------------------
                        // ROLE
                        // ------------------------------------------------
                        _FieldLabel(label: "Join As"),

                        const SizedBox(height: 6),

                        _RoleDropdown(
                          value: _selectedRole,
                          onChanged: (val) {
                            if (val == null) return;

                            setState(() {
                              _selectedRole = val;
                            });
                          },
                        ),

                        const SizedBox(height: 20),

                        // ------------------------------------------------
                        // TERMS
                        // ------------------------------------------------
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              isAgree = !isAgree;
                            });
                          },
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  color: isAgree
                                      ? AppColors.accent
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: isAgree
                                        ? AppColors.accent
                                        : Colors.white.withOpacity(0.25),
                                    width: 1.5,
                                  ),
                                ),
                                child: isAgree
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 14,
                                        color: Colors.black,
                                      )
                                    : null,
                              ),

                              const SizedBox(width: 10),

                              Expanded(
                                child: RichText(
                                  text: TextSpan(
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.5),
                                      fontSize: 13,
                                    ),
                                    children: [
                                      const TextSpan(text: "I agree to the "),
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
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ------------------------------------------------
                        // CREATE ACCOUNT BUTTON
                        // ------------------------------------------------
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
                                    duration: const Duration(milliseconds: 200),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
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
                                                      .withOpacity(0.3),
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
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                        ),
                                        onPressed: _canSubmit
                                            ? _createAccount
                                            : null,
                                        child: const Text(
                                          "Create Account",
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

                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Already have an account? ",
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.45),
                                fontSize: 13,
                              ),
                            ),

                            GestureDetector(
                              onTap: () => Get.back(),
                              child: const Text(
                                "Log in",
                                style: TextStyle(
                                  color: AppColors.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// LOGO
// ============================================================================

class _LogoBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accent.withOpacity(0.08),
        border: Border.all(
          color: AppColors.accent.withOpacity(0.35),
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

// ============================================================================
// FIELD LABEL
// ============================================================================

class _FieldLabel extends StatelessWidget {
  final String label;

  const _FieldLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: Colors.white.withOpacity(0.6),
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    );
  }
}

// ============================================================================
// INPUT FIELD
// ============================================================================

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData icon;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;
  final Widget? suffixIcon;

  const _InputField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.icon,
    required this.keyboardType,
    this.onChanged,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xff141420),
        border: Border.all(
          color: isFocused
              ? AppColors.accent.withOpacity(0.6)
              : Colors.white.withOpacity(0.08),
          width: 1.5,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: AppColors.accent.withOpacity(0.08),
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
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(0.25),
            fontSize: 15,
          ),
          prefixIcon: Icon(
            icon,
            color: isFocused ? AppColors.accent : Colors.white.withOpacity(0.3),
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

// ============================================================================
// PASSWORD FIELD
// ============================================================================

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool obscure;
  final VoidCallback onToggle;
  final ValueChanged<String>? onChanged;

  const _PasswordField({
    required this.controller,
    required this.focusNode,
    required this.obscure,
    required this.onToggle,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xff141420),
        border: Border.all(
          color: isFocused
              ? AppColors.accent.withOpacity(0.6)
              : Colors.white.withOpacity(0.08),
          width: 1.5,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: AppColors.accent.withOpacity(0.08),
                  blurRadius: 12,
                ),
              ]
            : [],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        decoration: InputDecoration(
          hintText: "your password",
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(0.25),
            fontSize: 15,
          ),
          prefixIcon: Icon(
            Icons.lock_outline_rounded,
            color: isFocused ? AppColors.accent : Colors.white.withOpacity(0.3),
            size: 20,
          ),
          suffixIcon: IconButton(
            onPressed: onToggle,
            icon: Icon(
              obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: Colors.white.withOpacity(0.3),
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

// ============================================================================
// ROLE DROPDOWN
// ============================================================================

class _RoleDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String?> onChanged;

  const _RoleDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xff141420),
        border: Border.all(color: Colors.white.withOpacity(0.08), width: 1.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          dropdownColor: const Color(0xff1A1A2E),
          iconEnabledColor: Colors.white.withOpacity(0.4),
          style: const TextStyle(color: Colors.white, fontSize: 15),
          items: const [
            DropdownMenuItem(
              value: 'user',
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.accent,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Text("User"),
                ],
              ),
            ),
            DropdownMenuItem(
              value: 'creator',
              child: Row(
                children: [
                  Icon(
                    Icons.video_camera_front_outlined,
                    color: AppColors.primaryPurple,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Text("Creator"),
                ],
              ),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// ============================================================================
// GLOW
// ============================================================================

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
        boxShadow: [BoxShadow(color: color, blurRadius: size * 0.8)],
      ),
    );
  }
}

// ============================================================================
// OTP VERIFICATION SHEET
// ============================================================================

class _OtpVerificationSheet extends StatefulWidget {
  final String email;
  final Future<void> Function(String otp) onVerify;
  final Future<void> Function() onResend;

  const _OtpVerificationSheet({
    required this.email,
    required this.onVerify,
    required this.onResend,
  });

  @override
  State<_OtpVerificationSheet> createState() => _OtpVerificationSheetState();
}

class _OtpVerificationSheetState extends State<_OtpVerificationSheet> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  int _resendTimer = 30;
  bool _canResend = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _focusNode.requestFocus();
  }

  void _startTimer() {
    setState(() {
      _resendTimer = 30;
      _canResend = false;
    });
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      if (_resendTimer > 1) {
        setState(() => _resendTimer--);
        return true;
      } else {
        setState(() => _canResend = true);
        return false;
      }
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(24, 24, 24, bottomInset + 24),
      decoration: const BoxDecoration(
        color: Color(0xff12121e),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            "Verify Email",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Enter the OTP code sent to ${widget.email}",
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xff1A1A2E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.accent.withOpacity(0.6),
                width: 1.5,
              ),
            ),
            child: TextField(
              controller: _otpController,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 10,
              ),
              decoration: const InputDecoration(
                counterText: "",
                hintText: "••••••",
                hintStyle: TextStyle(
                  color: Colors.white24,
                  fontSize: 22,
                  letterSpacing: 10,
                ),
                border: InputBorder.none,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _canResend
                    ? "Didn't receive code?"
                    : "Resend code in ${_resendTimer}s",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 12,
                ),
              ),
              if (_canResend)
                GestureDetector(
                  onTap: () async {
                    _startTimer();
                    await widget.onResend();
                  },
                  child: const Text(
                    "Resend OTP",
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed:
                  (_otpController.text.trim().length >= 4 && !_isSubmitting)
                  ? () async {
                      setState(() => _isSubmitting = true);
                      await widget.onVerify(_otpController.text.trim());
                      if (mounted) setState(() => _isSubmitting = false);
                    }
                  : null,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.black,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      "Verify & Create Account",
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
