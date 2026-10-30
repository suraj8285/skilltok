import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/controllers/auth_controller.dart';
import '../interest_section/screen/interest_selection_screen.dart';
import '../payment/payment_screen.dart';
import '../screens/afterlogin/home_screen.dart';
import '../screens/beforelogin/login_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();

    return Obx(() {
      if (!auth.isAuthLoaded.value) {
        return const Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        );
      }

      if (auth.isLoggedIn) {
        if (auth.role.value == 'user' && !auth.hasPaid.value) {
          return const PaymentScreen();
        }
        if (auth.userInterests.isEmpty) {
          return const InterestSelectionScreen();
        }
        return const HomeScreen();
      }

      return const LoginScreen();
    });
  }
}