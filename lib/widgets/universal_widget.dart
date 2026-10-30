import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

class UniversalLoader extends StatelessWidget {
  final double size;
  final Color color;

  const UniversalLoader({
    super.key,
    this.size = 50.0,
    this.color = const Color(0xff4CFFCF),
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SpinKitDoubleBounce(
        color: color,
        size: size,
      ),
    );
  }

  static bool _isShowing = false;

  /// Show full screen overlay loader
  static void show(BuildContext context) {
    if (_isShowing) return; // Prevent duplicate dialogs
    _isShowing = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      barrierColor: Colors.black.withValues(alpha: 0.4), // transparent-ish overlay
      builder: (context) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: const UniversalLoader(),
        ),
      ),
    ).then((_) => _isShowing = false);
  }

  /// Hide the loader
  static void hide(BuildContext context) {
    if (!_isShowing) return;

    // context.mounted check is necessary to avoid "deactivated widget's ancestor" crash
    // after an async gap.
    if (!context.mounted) {
      _isShowing = false;
      return;
    }

    final navigator = Navigator.of(context, rootNavigator: true);

    // Check canPop to prevent accidental popping of other routes
    if (navigator.canPop()) {
      navigator.pop();
    }
    _isShowing = false;
  }
}
