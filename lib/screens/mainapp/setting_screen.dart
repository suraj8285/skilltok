import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/utils/helpers.dart';
import 'edit_profile_screen.dart';

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {

  bool isDarkMode = true;
  bool notificationEnabled = true;
  bool privateAccount = false;
  bool autoPlayVideos = true;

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
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 13,
                    ),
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
                      hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.08),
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
                    style: TextStyle(
                      color: Colors.grey,
                    ),
                  ),
                ),
                Obx(() => TextButton(
                  onPressed: authController.isLoading.value
                      ? null
                      : () async {
                          final password = passwordController.text.trim();
                          if (password.isEmpty) {
                            Get.snackbar(
                              'Password Required',
                              'Please enter your password to deactivate account',
                              snackPosition: SnackPosition.BOTTOM,
                              backgroundColor: const Color(0xffFF4C6A).withOpacity(0.9),
                              colorText: Colors.white,
                              borderRadius: 12,
                              margin: const EdgeInsets.all(16),
                            );
                            return;
                          }
                          await authController.deactivateAccount(password: password);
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
                )),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.black,

      body: Stack(
        children: [

          /// BACKGROUND
          Positioned.fill(
            child: Image.asset(
              'assets/background_skilltok.png',
              fit: BoxFit.cover,
            ),
          ),

          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.78),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: 18,
                right: 18,
                top: 10,
                bottom: 120,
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
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(15),
                          ),

                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),

                      const Spacer(),

                      const Text(
                        "Settings",

                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const Spacer(),

                      Container(
                        width: 40,
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  /// ACCOUNT SECTION
                  sectionTitle("Account"),

                  const SizedBox(height: 15),

                  settingTile(
                    icon: Icons.person_outline,
                    title: "Edit Profile",
                    subtitle: "Change your profile details",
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
                    onTap: () {
                      _showDeactivateDialog(context);
                    },
                  ),

                  settingTile(
                    icon: Icons.lock_outline,
                    title: "Privacy",
                    subtitle: "Manage account privacy",
                    trailing: Switch(
                      value: privateAccount,

                      activeColor: const Color(0xff00F5A0),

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
                    subtitle: "Push notifications settings",

                    trailing: Switch(
                      value: notificationEnabled,

                      activeColor: const Color(0xff00F5A0),

                      onChanged: (value) {
                        setState(() {
                          notificationEnabled = value;
                        });
                      },
                    ),
                  ),

                  const SizedBox(height: 25),

                  /// APP SECTION
                  sectionTitle("App Settings"),

                  const SizedBox(height: 15),

                  settingTile(
                    icon: Icons.dark_mode_outlined,
                    title: "Dark Mode",
                    subtitle: "Enable dark appearance",

                    trailing: Switch(
                      value: isDarkMode,

                      activeColor: const Color(0xff00F5A0),

                      onChanged: (value) {
                        setState(() {
                          isDarkMode = value;
                        });
                      },
                    ),
                  ),

                  settingTile(
                    icon: Icons.play_circle_outline_rounded,
                    title: "Auto Play Videos",
                    subtitle: "Play reels automatically",

                    trailing: Switch(
                      value: autoPlayVideos,

                      activeColor: const Color(0xff00F5A0),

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
                    onTap: () {},
                  ),

                  const SizedBox(height: 25),

                  /// SUPPORT SECTION
                  sectionTitle("Support"),

                  const SizedBox(height: 15),

                  settingTile(
                    icon: Icons.help_outline_rounded,
                    title: "Help Center",
                    subtitle: "Get support and help",
                    onTap: () {},
                  ),

                  settingTile(
                    icon: Icons.privacy_tip_outlined,
                    title: "Privacy Policy",
                    subtitle: "Read our privacy policy",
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
                    onTap: () {
                      Helpers.openUrl(
                        'https://skilltok.social/terms&conditions',
                      );
                    },
                  ),

                  settingTile(
                    icon: Icons.info_outline_rounded,
                    title: "About App",
                    subtitle: "Version 1.0.0",
                    onTap: () {},
                  ),

                  const SizedBox(height: 35),

                  /// LOGOUT BUTTON
                  GestureDetector(
                    onTap: () {

                      showDialog(
                        context: context,

                        builder: (context) {

                          return AlertDialog(
                            backgroundColor: const Color(0xff1A1A1A),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),

                            title: const Text(
                              "Logout",

                              style: TextStyle(
                                color: Colors.white,
                              ),
                            ),

                            content: const Text(
                              "Are you sure you want to logout?",

                              style: TextStyle(
                                color: Colors.grey,
                              ),
                            ),

                            actions: [

                              TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                },

                                child: const Text(
                                  "Cancel",
                                  style: TextStyle(
                                    color: Colors.grey,
                                  ),
                                ),
                              ),

                              TextButton(
                                onPressed: () async {
                                  Navigator.pop(context);
                                  final authController = Get.isRegistered<AuthController>()
                                      ? Get.find<AuthController>()
                                      : Get.put(AuthController());
                                  await authController.logout();
                                },

                                child: const Text(
                                  "Logout",

                                  style: TextStyle(
                                    color: Colors.redAccent,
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
                        color: Colors.redAccent.withOpacity(0.12),

                        border: Border.all(
                          color: Colors.redAccent.withOpacity(0.4),
                        ),
                      ),

                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,

                        children: [

                          Icon(
                            Icons.logout_rounded,
                            color: Colors.redAccent,
                          ),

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
  }

  /// SECTION TITLE
  Widget sectionTitle(String title) {

    return Text(
      title,

      style: const TextStyle(
        color: Colors.white,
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
            filter: ImageFilter.blur(
              sigmaX: 10,
              sigmaY: 10,
            ),

            child: Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(22),

                border: Border.all(
                  color: Colors.white10,
                ),
              ),

              child: Row(
                children: [

                  Container(
                    padding: const EdgeInsets.all(12),

                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                    ),

                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),

                  const SizedBox(width: 15),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [

                        Text(
                          title,

                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          subtitle,

                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  trailing ??
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.grey,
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
