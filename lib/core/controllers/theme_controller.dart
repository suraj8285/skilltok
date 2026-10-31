import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends GetxController {
  static ThemeController get to => Get.find<ThemeController>();

  final RxBool isDarkMode = true.obs;
  static const String _themeKey = 'is_dark_mode';

  @override
  void onInit() {
    super.onInit();
    loadThemeFromPrefs();
  }

  Future<void> loadThemeFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool(_themeKey) ?? true;
      isDarkMode.value = isDark;
      Get.changeThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
    } catch (e) {
      debugPrint('Error loading theme preference: $e');
    }
  }

  Future<void> toggleTheme(bool value) async {
    try {
      isDarkMode.value = value;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, value);
      Get.changeThemeMode(value ? ThemeMode.dark : ThemeMode.light);
    } catch (e) {
      debugPrint('Error saving theme preference: $e');
    }
  }
}
