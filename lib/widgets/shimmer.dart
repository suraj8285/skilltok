import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../core/constants/app_colors.dart';

class ShimmerLoader extends StatelessWidget {
  final Color baseColor;
  final Color highlightColor;
  final Duration period;
  final IconData? centerIcon;

  const ShimmerLoader({
    super.key,
    this.baseColor = AppColors.surfaceMenu, // grey.shade900 equivalent
    this.highlightColor = const Color(0xFF616161), // grey.shade700 equivalent
    this.period = const Duration(milliseconds: 1200),
    this.centerIcon = Icons.play_circle_outline,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Shimmer.fromColors(
            baseColor: baseColor,
            highlightColor: highlightColor,
            period: period,
            child: Container(color: Colors.black),
          ),
          if (centerIcon != null)
            Center(
              child: Icon(
                centerIcon,
                color: Colors.white24,
                size: 40,
              ),
            ),
        ],
      ),
    );
  }
}