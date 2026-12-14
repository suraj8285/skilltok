import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'core/utils/curl_logger.dart';
import 'core/constants/app_theme.dart';
import 'core/bindings/initial_binding.dart';
import 'core/services/notification_service.dart';
import 'core/controllers/theme_controller.dart';
import 'firebase_options.dart';
import 'routes/app_routes.dart';
import 'screens/mainapp/unknown_route_screen.dart';

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  http.runWithClient(
    () async {
      HttpOverrides.global = MyHttpOverrides();

      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        }
        await NotificationService().initialize();
      } catch (e) {
        debugPrint('Firebase/Notification initialization error: $e');
      }

      runApp(
        const ProviderScope(
          child: MyApp(),
        ),
      );
    },
    () => LoggingHttpClient(),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.isRegistered<ThemeController>()
        ? Get.find<ThemeController>()
        : Get.put(ThemeController());

    return Obx(
      () => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SkillTok',
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeController.isDarkMode.value
            ? ThemeMode.dark
            : ThemeMode.light,
        initialBinding: InitialBinding(),
        initialRoute: AppRoutes.splash,
        getPages: AppRoutes.pages,
        unknownRoute: GetPage(
          name: '/notfound',
          page: () => const UnknownRouteScreen(),
        ),
        defaultTransition: Transition.fadeIn,
      ),
    );
  }
}
