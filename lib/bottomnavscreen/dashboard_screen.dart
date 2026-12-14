import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/controllers/theme_controller.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = Get.isRegistered<ThemeController>()
          ? ThemeController.to.isDarkMode.value
          : true;

      return Scaffold(
        backgroundColor: isDark ? Colors.black : Colors.white,
        body: Stack(
          children: [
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
            if (isDark)
              Positioned.fill(
                child: Container(color: Colors.black.withValues(alpha: 0.78)),
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dashboard',
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 25),
                    Row(
                      children: [
                        dashboardCard(
                          'Followers',
                          '12.5K',
                          Icons.people,
                          isDark,
                        ),
                        const SizedBox(width: 14),
                        dashboardCard('Likes', '88K', Icons.favorite, isDark),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        dashboardCard(
                          'Posts',
                          '120',
                          Icons.grid_view_rounded,
                          isDark,
                        ),
                        const SizedBox(width: 14),
                        dashboardCard('Views', '900K', Icons.bar_chart, isDark),
                      ],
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

  Widget dashboardCard(String title, String value, IconData icon, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(25),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xff00F5A0), size: 30),
            const SizedBox(height: 18),
            Text(
              value,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              style: TextStyle(
                color: isDark ? Colors.grey : Colors.grey.shade600,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
