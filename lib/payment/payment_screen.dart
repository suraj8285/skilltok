import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skilltok/payment/payment_service.dart';

import '../../core/constants/app_colors.dart';
import '../../core/controllers/theme_controller.dart';
import '../../routes/app_routes.dart';
import '../core/controllers/auth_controller.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}


class _PaymentScreenState extends State<PaymentScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final PaymentService _paymentService = PaymentService();

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );

    _animationController.forward();

    _initializePayment();
  }

  Future<void> _initializePayment() async {
    await _paymentService.initialize(
      onSuccess: _onPaymentSuccess,
      onError: _onPaymentError,
    );

    if (!mounted) return;

    setState(() {});
  }

  Future<void> _onPaymentSuccess() async {
    if (!mounted) return;

    try {
      final authController = Get.find<AuthController>();
      authController.hasPaid.value = true;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('skilltok_payment_completed', true);

      // Re-fetch profile to load latest is_paid and existing user interests from backend
      await authController.fetchMyProfile();

      Get.snackbar(
        'Payment Successful',
        'Your SkillTok account has been unlocked.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.accent.withOpacity(0.9),
        colorText: Colors.black,
        borderRadius: 12,
        margin: const EdgeInsets.all(16),
      );

      // If user already selected interests during signup, go directly to Home
      if (authController.userInterests.isNotEmpty) {
        Get.offAllNamed(AppRoutes.home);
      } else {
        Get.offAllNamed(AppRoutes.interestSelection);
      }
    } catch (e) {
      debugPrint('_onPaymentSuccess error: $e');
      Get.offAllNamed(AppRoutes.home);
    }
  }

  void _onPaymentError([String? errorMsg]) {
    if (!mounted) return;

    setState(() {});

    Get.snackbar(
      'Payment Failed',
      errorMsg ?? 'Unable to complete the payment. Please try again.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xffFF4C6A).withOpacity(0.9),
      colorText: Colors.white,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
    );
  }

  Future<void> _payNow() async {
    await _paymentService.buyProduct();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _paymentService.dispose();
    super.dispose();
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
                right: -70,
                child: _GlowBlob(
                  color: AppColors.primaryPurple.withOpacity(0.18),
                  size: 280,
                ),
              ),
              Positioned(
                bottom: -100,
                left: -70,
                child: _GlowBlob(
                  color: AppColors.accent.withOpacity(0.13),
                  size: 280,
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
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.accent.withOpacity(isDark ? 0.08 : 0.12),
                              border: Border.all(
                                color: AppColors.accent.withOpacity(isDark ? 0.35 : 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: ShaderMask(
                                shaderCallback: (bounds) => const LinearGradient(
                                  colors: [
                                    AppColors.accent,
                                    AppColors.primaryPurple,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ).createShader(bounds),
                                child: const Icon(
                                  Icons.lock_open_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          Text(
                            'Unlock SkillTok',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'Monthly subscription to unlock your account',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white.withOpacity(0.45)
                                  : Colors.black54,
                              fontSize: 14,
                            ),
                          ),

                          const SizedBox(height: 32),

                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xff141420)
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.accent.withOpacity(isDark ? 0.22 : 0.4),
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'MONTHLY SUBSCRIPTION',
                                  style: TextStyle(
                                    color: AppColors.accent.withOpacity(0.9),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                  ),
                                ),

                                const SizedBox(height: 12),

                                Text(
                                  '₹49 / mo',
                                  style: TextStyle(
                                    color: isDark ? Colors.white : Colors.black87,
                                    fontSize: 42,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),

                                const SizedBox(height: 6),

                                Text(
                                  'Auto-renewing monthly • Cancel anytime',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white.withOpacity(0.4)
                                        : Colors.black54,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          _BenefitItem(
                            icon: Icons.play_circle_outline_rounded,
                            title: 'Access SkillTok',
                            subtitle: 'Explore learning content and reels',
                            isDark: isDark,
                          ),

                          const SizedBox(height: 12),

                          _BenefitItem(
                            icon: Icons.favorite_border_rounded,
                            title: 'Interact with content',
                            subtitle: 'Like, follow and engage with creators',
                            isDark: isDark,
                          ),

                          const SizedBox(height: 12),

                          _BenefitItem(
                            icon: Icons.autorenew_rounded,
                            title: 'Monthly Subscription',
                            subtitle: 'Renews monthly via Google Play',
                            isDark: isDark,
                          ),

                          const SizedBox(height: 32),

                          ValueListenableBuilder<bool>(
                            valueListenable: _paymentService.isLoading,
                            builder: (context, loading, child) {
                              return SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppColors.accent,
                                        AppColors.accentDark,
                                      ],
                                    ),
                                  ),
                                  child: ElevatedButton(
                                    onPressed: loading ? null : _payNow,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      disabledBackgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: loading
                                        ? const SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              color: Colors.black,
                                              strokeWidth: 2.5,
                                            ),
                                          )
                                        : const Text(
                                            'Subscribe ₹49 / Month',
                                            style: TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15,
                                            ),
                                          ),
                                  ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 16),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                color: isDark
                                    ? Colors.white.withOpacity(0.3)
                                    : Colors.black54,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Secure payment via Google Play',
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white.withOpacity(0.3)
                                      : Colors.black54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          TextButton(
                            onPressed: () {
                              Get.offAllNamed(AppRoutes.login);
                            },
                            child: Text(
                              'Back to Login',
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white.withOpacity(0.45)
                                    : Colors.black54,
                                fontSize: 13,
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

class _BenefitItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;

  const _BenefitItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.035) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.07) : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(isDark ? 0.08 : 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.accent, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark
                        ? Colors.white.withOpacity(0.4)
                        : Colors.black54,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.check_circle_rounded,
            color: AppColors.accent,
            size: 19,
          ),
        ],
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
        boxShadow: [BoxShadow(color: color, blurRadius: size * 0.8)],
      ),
    );
  }
}
