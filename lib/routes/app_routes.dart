// import 'package:get/get.dart';
// import '../core/bindings/auth_binding.dart';
// import '../interest_section/screen/interest_selection_screen.dart';
// import '../screens/beforelogin/splash_screen.dart';
// import '../screens/beforelogin/login_screen.dart';
// import '../screens/beforelogin/signup_screen.dart';
//
// import '../screens/afterlogin/home_screen.dart';
// import '../screens/mainapp/profile_screen.dart';
// import '../screens/mainapp/setting_screen.dart';
// import '../screens/communities/community_detail_screen.dart';
// import '../model/community_model.dart';
//
// class AppRoutes {
//
//   static const splash              = '/splash';
//   static const login               = '/login';
//   static const signup              = '/signup';
//   static const interestSelection   = '/interest-selection';
//   static const home                = '/home';
//   static const profile             = '/profile/:id';
//   static const settings            = '/settings';
//   static const communityDetail     = '/community-detail';
//
//
//   static final pages = [
//     GetPage(
//       name: splash,
//       page: () => const SplashScreen(),
//       binding: AuthBinding(),
//     ),
//     GetPage(
//       name: login,
//       page: () => const LoginScreen(),
//       binding: AuthBinding(),
//     ),
//     GetPage(
//       name: signup,
//       page: () => const SignupScreen(),
//       binding: AuthBinding(),
//     ),
//     GetPage(
//       name: interestSelection,
//       page: () => const InterestSelectionScreen(),
//       binding: AuthBinding(),
//     ),
//     GetPage(
//       name: home,
//       page: () => const HomeScreen(),
//     ),
//     GetPage(
//       name: profile,
//       page: () => ProfileScreen(userId: Get.parameters['id'] ?? Get.arguments ?? ''),
//     ),
//     GetPage(
//       name: settings,
//       page: () => const SettingScreen(),
//     ),
//     GetPage(
//       name: communityDetail,
//       page: () => CommunityDetailScreen(
//         community: Get.arguments as CommunityModel,
//       ),
//     ),
//   ];
// }

import 'package:get/get.dart';
import '../core/bindings/auth_binding.dart';
import '../interest_section/screen/interest_selection_screen.dart';
import '../payment/payment_screen.dart';
import '../screens/beforelogin/splash_screen.dart';
import '../screens/beforelogin/login_screen.dart';
import '../screens/beforelogin/signup_screen.dart';
import '../screens/beforelogin/forgot_password_screen.dart';

import '../screens/afterlogin/home_screen.dart';
import '../screens/mainapp/profile_screen.dart';
import '../screens/mainapp/setting_screen.dart';
import '../screens/communities/community_detail_screen.dart';
import '../screens/communities/communities_screen.dart';
import '../model/community_model.dart';

class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const signup = '/signup';
  static const forgotPassword = '/forgot-password';
  static const interestSelection = '/interest-selection';
  static const payment = '/payment';
  static const home = '/home';
  static const profile = '/profile/:id';
  static const settings = '/settings';
  static const communityDetail = '/community-detail';
  static const communities = '/communities';

  static final pages = [
    GetPage(
      name: splash,
      page: () => const SplashScreen(),
      binding: AuthBinding(),
    ),

    GetPage(
      name: login,
      page: () => const LoginScreen(),
      binding: AuthBinding(),
    ),

    GetPage(
      name: signup,
      page: () => const SignupScreen(),
      binding: AuthBinding(),
    ),

    GetPage(
      name: forgotPassword,
      page: () => const ForgotPasswordScreen(),
      binding: AuthBinding(),
    ),

    GetPage(
      name: interestSelection,
      page: () => const InterestSelectionScreen(),
      binding: AuthBinding(),
    ),

    GetPage(
      name: payment,
      page: () => const PaymentScreen(),
      binding: AuthBinding(),
    ),

    GetPage(name: home, page: () => const HomeScreen()),

    GetPage(
      name: profile,
      page: () =>
          ProfileScreen(userId: (Get.parameters['id'] ?? Get.arguments ?? '').toString()),
    ),

    GetPage(name: settings, page: () => const SettingScreen()),

    GetPage(
      name: communityDetail,
      page: () =>
          CommunityDetailScreen(community: Get.arguments as CommunityModel),
    ),
    GetPage(name: communities, page: () => const CommunitiesScreen()),
  ];
}
