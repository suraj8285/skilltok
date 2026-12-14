import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../../routes/app_routes.dart';
import '../../api_Constant/api_Constant.dart';
import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';

/// INTEREST MODEL
class Interest {
  final int id;
  final String name;

  Interest({required this.id, required this.name});

  factory Interest.fromJson(Map<String, dynamic> json) {
    return Interest(id: json['id'] as int, name: json['name'] as String);
  }
}

class InterestSelectionScreen extends StatefulWidget {
  const InterestSelectionScreen({super.key});

  @override
  State<InterestSelectionScreen> createState() =>
      _InterestSelectionScreenState();
}

class _InterestSelectionScreenState extends State<InterestSelectionScreen> {
  /// SELECTED ITEMS (BY ID)
  final List<int> selectedInterestIds = [];

  /// INTERESTS LIST
  List<Interest> interests = [];
  bool isLoading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _fetchInterests();
  }

  /// FETCH INTERESTS FROM API
  Future<void> _fetchInterests() async {
    setState(() {
      isLoading = true;
      error = null;
    });
    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      print('🔄 Fetching interests...');

      final response = await dio.get(ApiConstants.interest);

      if (response.statusCode == 200) {
        final data = response.data;
        List<dynamic> listData = [];
        if (data is Map<String, dynamic> && data['data'] is List) {
          listData = data['data'] as List;
        } else if (data is List) {
          listData = data;
        }

        if (mounted) {
          setState(() {
            interests = listData
                .map((item) => Interest.fromJson(item as Map<String, dynamic>))
                .toList();
            isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error fetching interests: $e');
      if (mounted) {
        setState(() {
          final msg = e.toString().toLowerCase();
          if (msg.contains('socketexception') ||
              msg.contains('failed host lookup') ||
              msg.contains('connection error') ||
              msg.contains('network') ||
              msg.contains('connecttimeout')) {
            error = 'Please check your internet connection and try again.';
          } else {
            error = 'Unable to load interests. Please try again.';
          }
          isLoading = false;
        });
      }
    }
  }

  /// SELECT / UNSELECT
  void toggleSelection(int interestId) {
    if (selectedInterestIds.contains(interestId)) {
      setState(() {
        selectedInterestIds.remove(interestId);
      });
    } else {
      /// MAX 5 SELECT
      if (selectedInterestIds.length >= 5) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("You can select maximum 5 interests")),
        );

        return;
      }

      setState(() {
        selectedInterestIds.add(interestId);
      });
    }
  }

  Future<void> continueToHome() async {
    if (selectedInterestIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select at least 1 interest")),
      );
      return;
    }

    final authController = Get.find<AuthController>();
    final success = await authController.saveUserInterests(selectedInterestIds);

    if (success && mounted) {
      Get.offAllNamed(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return Scaffold(
        backgroundColor: isDark ? AppColors.backgroundDark : Colors.white,
        body: Stack(
          children: [
            if (isDark) ...[
              /// BACKGROUND IMAGE
              Positioned.fill(
                child: Image.asset(
                  "assets/background_skilltok.png",
                  fit: BoxFit.cover,
                ),
              ),

              /// DARK OVERLAY
              Positioned.fill(
                child: Container(color: Colors.black.withValues(alpha: 0.75)),
              ),
            ] else ...[
              /// LIGHT BACKGROUND
              Positioned.fill(
                child: Image.asset(
                  "assets/light_theme.jpeg",
                  fit: BoxFit.cover,
                ),
              ),
            ],

            SafeArea(
              child: Column(
                children: [
                  /// TOP SECTION
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 18,
                    ),
                    child: Column(
                      children: [
                        Container(
                          height: 78,
                          width: 78,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.accent.withValues(alpha: 0.12),
                            border: Border.all(
                              color: AppColors.accent,

                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.interests_rounded,
                            color: AppColors.accent,
                            size: 36,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "Choose Your Interests",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),
                        Text(
                          "Select 1 to 5 interests to personalize your experience",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.7)
                                : Colors.black54,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(height: 18),

                        /// SELECTED COUNT
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.4),
                            ),
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.grey.shade100,
                          ),
                          child: Text(
                            "${selectedInterestIds.length}/5 Selected",
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  /// INTEREST LIST FROM API (GRID)
                  Expanded(
                    child: isLoading
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const CircularProgressIndicator(
                                  color: AppColors.accent,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Loading interests...',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.7)
                                        : Colors.grey.shade600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.wifi_off_rounded,
                                      color: Colors.redAccent,
                                      size: 40,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Connection Issue',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    error ?? '',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.6)
                                          : Colors.grey.shade600,
                                      fontSize: 13,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    onPressed: _fetchInterests,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 18,
                                      color: Colors.black,
                                    ),
                                    label: const Text(
                                      "Retry Connection",
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.accent,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : interests.isEmpty
                        ? Center(
                            child: Text(
                              'No interests available',
                              style: TextStyle(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.7)
                                    : Colors.grey.shade600,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 1.2,
                                ),
                            itemCount: interests.length,
                            itemBuilder: (context, index) {
                              final interest = interests[index];
                              final isSelected = selectedInterestIds.contains(
                                interest.id,
                              );

                              return GestureDetector(
                                onTap: () {
                                  toggleSelection(interest.id);
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: 10,
                                      sigmaY: 10,
                                    ),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 250,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        color: isSelected
                                            ? AppColors.accent.withValues(
                                                alpha: 0.2,
                                              )
                                            : (isDark
                                                  ? Colors.white.withValues(
                                                      alpha: 0.05,
                                                    )
                                                  : Colors.grey.shade100),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.accent
                                              : (isDark
                                                    ? Colors.white.withValues(
                                                        alpha: 0.12,
                                                      )
                                                    : Colors.grey.shade300),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Stack(
                                        children: [
                                          /// CENTER TEXT
                                          Center(
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  interest.name,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: isSelected
                                                        ? AppColors.accent
                                                        : (isDark
                                                              ? Colors.white
                                                              : Colors.black87),
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          /// CHECK ICON (TOP RIGHT)
                                          if (isSelected)
                                            Positioned(
                                              top: 8,
                                              right: 8,
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: AppColors.accent,
                                                ),
                                                child: const Icon(
                                                  Icons.check,
                                                  color: Colors.black,
                                                  size: 16,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  /// CONTINUE BUTTON
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: ElevatedButton(
                        onPressed: continueToHome,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Text(
                          "Continue",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
