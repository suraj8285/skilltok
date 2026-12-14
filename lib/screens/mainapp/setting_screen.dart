import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/app_update_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/helpers.dart';
import 'edit_profile_screen.dart';

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  bool notificationEnabled = true;
  bool privateAccount = false;
  bool autoPlayVideos = true;

  @override
  void initState() {
    super.initState();
    notificationEnabled = NotificationService().isPushEnabled.value;
  }

  void _showDeactivateDialog(BuildContext context) {
    final authController = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put(AuthController());
    final passwordController = TextEditingController();
    bool isPasswordObscured = true;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xff1A1A1A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              title: const Text(
                "Deactivate Account",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Are you sure you want to deactivate your account? Your profile and content will be hidden until you log back in.",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Password",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: passwordController,
                    obscureText: isPasswordObscured,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: "Enter your password",
                      hintStyle: const TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.08),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          isPasswordObscured
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.grey,
                          size: 20,
                        ),
                        onPressed: () {
                          setDialogState(() {
                            isPasswordObscured = !isPasswordObscured;
                          });
                        },
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    "Cancel",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                Obx(
                  () => TextButton(
                    onPressed: authController.isLoading.value
                        ? null
                        : () async {
                            final password = passwordController.text.trim();
                            if (password.isEmpty) {
                              Get.snackbar(
                                'Password Required',
                                'Please enter your password to deactivate account',
                                snackPosition: SnackPosition.BOTTOM,
                                backgroundColor: const Color(
                                  0xffFF4C6A,
                                ).withValues(alpha: 0.9),
                                colorText: Colors.white,
                                borderRadius: 12,
                                margin: const EdgeInsets.all(16),
                              );
                              return;
                            }
                            await authController.deactivateAccount(
                              password: password,
                            );
                          },
                    child: authController.isLoading.value
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.redAccent,
                            ),
                          )
                        : const Text(
                            "Deactivate",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      final bgColor = isDark ? Colors.black : Colors.white;
      final overlayColor = isDark
          ? Colors.black.withValues(alpha: 0.78)
          : Colors.white.withValues(alpha: 0.85);

      return Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            /// BACKGROUND
            if (isDark)
              Positioned.fill(
                child: Image.asset(
                  'assets/background_skilltok.png',
                  fit: BoxFit.cover,
                ),
              )
            else
              Positioned.fill(
                child: Image.asset(
                  'assets/light_theme.jpeg',
                  fit: BoxFit.cover,
                ),
              ),

            Positioned.fill(child: Container(color: overlayColor)),

            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(
                  left: 18,
                  right: 18,
                  top: 10,
                  bottom: 30,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// TOP BAR
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: isDark ? Colors.white : Colors.black87,
                              size: 20,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          "Settings",
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Container(width: 40),
                      ],
                    ),

                    const SizedBox(height: 30),

                    /// ACCOUNT SECTION
                    sectionTitle("Account", isDark),
                    const SizedBox(height: 15),

                    settingTile(
                      icon: Icons.person_outline,
                      title: "Edit Profile",
                      subtitle: "Change your profile details",
                      isDark: isDark,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const EditProfileScreen(),
                          ),
                        );
                      },
                    ),

                    settingTile(
                      icon: Icons.person_off_outlined,
                      title: "Deactivate Account",
                      subtitle: "Temporarily disable your account",
                      isDark: isDark,
                      onTap: () {
                        _showDeactivateDialog(context);
                      },
                    ),

                    settingTile(
                      icon: Icons.lock_outline,
                      title: "Privacy",
                      subtitle: "Manage account privacy",
                      isDark: isDark,
                      trailing: Switch(
                        value: privateAccount,
                        activeThumbColor: const Color(0xff00F5A0),
                        onChanged: (value) {
                          setState(() {
                            privateAccount = value;
                          });
                        },
                      ),
                    ),

                    settingTile(
                      icon: Icons.notifications_none_rounded,
                      title: "Notifications",
                      subtitle: notificationEnabled
                          ? "Push notifications enabled"
                          : "Push notifications muted",
                      isDark: isDark,
                      trailing: Switch(
                        value: notificationEnabled,
                        activeThumbColor: const Color(0xff00F5A0),
                        onChanged: (value) async {
                          setState(() {
                            notificationEnabled = value;
                          });
                          await NotificationService()
                              .setPushNotificationsEnabled(value);
                          Get.snackbar(
                            'Notifications',
                            value
                                ? 'Push notifications enabled'
                                : 'Push notifications muted (in-app alerts stay active)',
                            snackPosition: SnackPosition.BOTTOM,
                            backgroundColor: const Color(0xff1E1E2C),
                            colorText: Colors.white,
                            duration: const Duration(seconds: 2),
                            borderRadius: 12,
                            margin: const EdgeInsets.all(16),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 25),

                    /// APP SECTION
                    sectionTitle("App Settings", isDark),
                    const SizedBox(height: 15),

                    settingTile(
                      icon: Icons.dark_mode_outlined,
                      title: "Dark Mode",
                      subtitle: "Enable dark appearance",
                      isDark: isDark,
                      trailing: Switch(
                        value: Get.isRegistered<ThemeController>()
                            ? ThemeController.to.isDarkMode.value
                            : true,
                        activeThumbColor: const Color(0xff00F5A0),
                        onChanged: (value) {
                          if (Get.isRegistered<ThemeController>()) {
                            ThemeController.to.toggleTheme(value);
                          }
                        },
                      ),
                    ),

                    settingTile(
                      icon: Icons.play_circle_outline_rounded,
                      title: "Auto Play Videos",
                      subtitle: "Play reels automatically",
                      isDark: isDark,
                      trailing: Switch(
                        value: autoPlayVideos,
                        activeThumbColor: const Color(0xff00F5A0),
                        onChanged: (value) {
                          setState(() {
                            autoPlayVideos = value;
                          });
                        },
                      ),
                    ),

                    settingTile(
                      icon: Icons.storage_outlined,
                      title: "Storage",
                      subtitle: "Manage app storage",
                      isDark: isDark,
                      onTap: () {},
                    ),

                    const SizedBox(height: 25),

                    /// SUPPORT SECTION
                    sectionTitle("Support", isDark),
                    const SizedBox(height: 15),

                    settingTile(
                      icon: Icons.help_outline_rounded,
                      title: "Help Center",
                      subtitle: "Get support and help",
                      isDark: isDark,
                      onTap: () {},
                    ),

                    settingTile(
                      icon: Icons.privacy_tip_outlined,
                      title: "Privacy Policy",
                      subtitle: "Read our privacy policy",
                      isDark: isDark,
                      onTap: () {
                        Helpers.openUrl(
                          'https://skilltok.social/privacy&policy',
                        );
                      },
                    ),

                    settingTile(
                      icon: Icons.description_outlined,
                      title: "Terms & Conditions",
                      subtitle: "Read our terms and conditions",
                      isDark: isDark,
                      onTap: () {
                        Helpers.openUrl(
                          'https://skilltok.social/terms&conditions',
                        );
                      },
                    ),

                    settingTile(
                      icon: Icons.system_update_rounded,
                      title: "Check for Updates",
                      subtitle:
                          "Current Version ${AppUpdateService.installedVersion}",
                      isDark: isDark,
                      trailing: Obx(() {
                        final updateService =
                            Get.isRegistered<AppUpdateService>()
                            ? AppUpdateService.to
                            : null;
                        if (updateService != null &&
                            updateService.isChecking.value) {
                          return const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xff00F5A0),
                            ),
                          );
                        }
                        if (updateService != null &&
                            updateService.hasUpdateAvailable.value) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xff00F5A0),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              "NEW",
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        }
                        return const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: Colors.grey,
                        );
                      }),
                      onTap: () {
                        if (Get.isRegistered<AppUpdateService>()) {
                          AppUpdateService.to.checkForUpdate(
                            isManual: true,
                            context: context,
                          );
                        }
                      },
                    ),

                    const SizedBox(height: 35),

                    /// LOGOUT BUTTON
                    GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) {
                            return AlertDialog(
                              backgroundColor: isDark
                                  ? const Color(0xff1A1A1A)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                              title: Text(
                                "Logout",
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                              ),
                              content: Text(
                                "Are you sure you want to logout?",
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.grey
                                      : Colors.grey.shade700,
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(context);
                                  },
                                  child: const Text(
                                    "Cancel",
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    Navigator.pop(context);
                                    final authController =
                                        Get.isRegistered<AuthController>()
                                        ? Get.find<AuthController>()
                                        : Get.put(AuthController());
                                    await authController.logout();
                                  },
                                  child: const Text(
                                    "Logout",
                                    style: TextStyle(
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        height: 58,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: Colors.redAccent.withValues(alpha: 0.12),
                          border: Border.all(
                            color: Colors.redAccent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.logout_rounded, color: Colors.redAccent),
                            SizedBox(width: 10),
                            Text(
                              "Logout",
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  /// SECTION TITLE
  Widget sectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        color: isDark ? Colors.white : Colors.black87,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  /// SETTING TILE
  Widget settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDark,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.grey.shade300,
                ),
                boxShadow: isDark
                    ? []
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      icon,
                      color: isDark ? Colors.white : Colors.black87,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: isDark ? Colors.grey : Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  trailing ??
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: isDark ? Colors.grey : Colors.grey.shade500,
                        size: 18,
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
