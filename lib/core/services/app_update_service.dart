import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import '../../api_Constant/api_Constant.dart';
import '../constants/app_colors.dart';
import '../controllers/theme_controller.dart';
import '../utils/helpers.dart';

class AppUpdateService extends GetxService {
  static AppUpdateService get to => Get.find<AppUpdateService>();

  /// The installed version of the app, automatically loaded from pubspec.yaml via PackageInfo.
  final RxString currentAppVersion = "1.0.1".obs;
  final RxString buildNumber = "".obs;

  static String get installedVersion => Get.isRegistered<AppUpdateService>()
      ? to.currentAppVersion.value
      : "1.0.1";

  final RxBool isChecking = false.obs;
  final RxBool hasUpdateAvailable = false.obs;
  final RxString latestVersion = "".obs;
  final RxString updateUrl = "".obs;
  final RxString releaseNotes = "".obs;
  final RxBool isForceUpdate = false.obs;

  bool _isDialogShowing = false;
  bool _isInfoLoaded = false;

  @override
  void onInit() {
    super.onInit();
    _loadPackageInfo();
  }

  /// Automatically reads version & buildNumber directly from pubspec.yaml via the native platform
  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        currentAppVersion.value = info.version;
        buildNumber.value = info.buildNumber;
        _isInfoLoaded = true;
        debugPrint(
          "AppUpdateService: Automatically loaded version from pubspec: ${info.version}+${info.buildNumber}",
        );
      }
    } catch (e) {
      debugPrint("AppUpdateService: PackageInfo error (using fallback): $e");
    }
  }

  Future<void> _ensurePackageInfo() async {
    if (!_isInfoLoaded) {
      await _loadPackageInfo();
    }
  }

  /// Compares two semantic version strings (e.g. "1.0.0" vs "1.0.1").
  /// Returns:
  ///   -1 if v1 < v2 (v2 is newer)
  ///    0 if v1 == v2
  ///    1 if v1 > v2 (v1 is newer)
  static int compareVersions(String v1, String v2) {
    try {
      final clean1 = v1.split('+').first.split('-').first.trim();
      final clean2 = v2.split('+').first.split('-').first.trim();

      final parts1 = clean1
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();
      final parts2 = clean2
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();

      final maxLen = parts1.length > parts2.length
          ? parts1.length
          : parts2.length;
      for (int i = 0; i < maxLen; i++) {
        final p1 = i < parts1.length ? parts1[i] : 0;
        final p2 = i < parts2.length ? parts2[i] : 0;
        if (p1 < p2) return -1;
        if (p1 > p2) return 1;
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  /// Check for app update.
  /// If [isManual] is true (e.g. from Settings), shows a notification even if already updated.
  Future<void> checkForUpdate({
    bool isManual = false,
    BuildContext? context,
  }) async {
    if (isChecking.value) return;

    try {
      isChecking.value = true;
      await _ensurePackageInfo();

      final platform = Platform.isIOS ? 'ios' : 'android';
      final uri = Uri.parse(ApiConstants.appVersion(platform));

      final response = await http.get(uri).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        final String remoteLatest =
            (data['latestVersion'] ??
                    data['latest_version'] ??
                    currentAppVersion.value)
                .toString();
        final String remoteMin =
            (data['minVersion'] ??
                    data['min_version'] ??
                    currentAppVersion.value)
                .toString();
        final bool forceFlag =
            (data['forceUpdate'] ?? data['force_update'] ?? false) == true;
        final String url = (data['updateUrl'] ?? data['update_url'] ?? '')
            .toString();
        final String notes =
            (data['releaseNotes'] ?? data['release_notes'] ?? '').toString();

        latestVersion.value = remoteLatest;
        updateUrl.value = url;
        releaseNotes.value = notes;

        final bool isNewerAvailable =
            compareVersions(currentAppVersion.value, remoteLatest) < 0;
        final bool isBelowMinVersion =
            compareVersions(currentAppVersion.value, remoteMin) < 0;
        final bool requireForce = forceFlag || isBelowMinVersion;

        hasUpdateAvailable.value = isNewerAvailable;
        isForceUpdate.value = requireForce;

        if (isNewerAvailable) {
          if (!_isDialogShowing) {
            _showUpdateDialog(
              latest: remoteLatest,
              force: requireForce,
              url: url,
              notes: notes,
            );
          }
        } else if (isManual) {
          _showUpToDateNotice();
        }
      } else {
        if (isManual) {
          _showErrorNotice(
            "Could not check for update. Please try again later.",
          );
        }
      }
    } catch (e) {
      debugPrint("AppUpdateService check error: $e");
      if (isManual) {
        _showErrorNotice(
          "Network error. Please check your internet connection.",
        );
      }
    } finally {
      isChecking.value = false;
    }
  }

  void _showUpToDateNotice() {
    Get.snackbar(
      "SkillTok Up to Date",
      "You are already using the latest version (v${currentAppVersion.value}) ✨",
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xff00F5A0).withValues(alpha: 0.95),
      colorText: Colors.black,
      icon: const Icon(Icons.check_circle_rounded, color: Colors.black),
      borderRadius: 14,
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
    );
  }

  void _showErrorNotice(String msg) {
    Get.snackbar(
      "Update Check",
      msg,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xff2A2A36),
      colorText: Colors.white,
      borderRadius: 14,
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
    );
  }

  void _showUpdateDialog({
    required String latest,
    required bool force,
    required String url,
    required String notes,
  }) {
    _isDialogShowing = true;

    final isDark = Get.isRegistered<ThemeController>()
        ? ThemeController.to.isDarkMode.value
        : true;

    Get.dialog(
      PopScope(
        canPop: !force,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xff181824) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.grey.shade200,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.2),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Icon Badge
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.accent, AppColors.primaryPurple],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.system_update_rounded,
                      color: Colors.black,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Title
                Text(
                  force ? "Update Required!" : "New Update Available!",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),

                // Version Chip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    "v$latest (Current: v${currentAppVersion.value})",
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Subtitle / Description
                Text(
                  force
                      ? "A major update with important improvements is ready. Please update your app to continue using SkillTok."
                      : "A new version of SkillTok is available with fresh features and bug fixes.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black54,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),

                // Release notes if available
                if (notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 120),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        notes,
                        style: TextStyle(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.85)
                              : Colors.black87,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // "Update Now" Action Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        colors: [AppColors.accent, AppColors.accentDark],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        final targetUrl = url.isNotEmpty
                            ? url
                            : (Platform.isIOS
                                  ? "https://apps.apple.com/app/skilltok/id123456789"
                                  : "https://play.google.com/store/apps/details?id=com.skilltok.app");
                        Helpers.openUrl(targetUrl);
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.download_rounded,
                            color: Colors.black,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            "Update Now",
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // "Later" Action Button (Only if not force update)
                if (!force) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: TextButton(
                      onPressed: () {
                        _isDialogShowing = false;
                        Get.back();
                      },
                      child: Text(
                        "Maybe Later",
                        style: TextStyle(
                          color: isDark ? Colors.white54 : Colors.grey.shade600,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      barrierDismissible: !force,
    ).then((_) {
      _isDialogShowing = false;
    });
  }
}
