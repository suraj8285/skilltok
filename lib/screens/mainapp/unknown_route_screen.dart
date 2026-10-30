import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../auth/authgate.dart';

class UnknownRouteScreen extends StatefulWidget {
  const UnknownRouteScreen({super.key});

  @override
  State<UnknownRouteScreen> createState() => _UnknownRouteScreenState();
}

class _UnknownRouteScreenState extends State<UnknownRouteScreen> {
  @override
  void initState() {
    super.initState();
    print("UnknownRouteScreen: initState called, Get.currentRoute: ${Get.currentRoute}");
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final canPop = Navigator.canPop(context);
      print("UnknownRouteScreen: canPop is $canPop");
      if (canPop) {
        print("UnknownRouteScreen: Popping back");
        Get.back();
      } else {
        print("UnknownRouteScreen: Performing Get.offAll to AuthGate");
        Get.offAll(() => const AuthGate());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );
  }
}
