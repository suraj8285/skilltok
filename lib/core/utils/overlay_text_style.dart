// lib/core/utils/overlay_text_style.dart
import 'package:flutter/material.dart';

class OverlayTextStyle {
  static TextStyle getStyle({
    required String fontStyle,
    required Color textColor,
    required double fontSize,
    required int bgMode,
  }) {
    FontWeight weight = FontWeight.bold;
    double spacing = 0.0;
    String? fontFamily;
    List<Shadow>? shadows;

    switch (fontStyle) {
      case 'Modern':
      case 'Strong':
        weight = FontWeight.w900;
        spacing = 1.2;
        break;
      case 'Neon':
        weight = FontWeight.w800;
        shadows = [
          Shadow(color: textColor, blurRadius: 16, offset: const Offset(0, 0)),
          Shadow(color: textColor, blurRadius: 32, offset: const Offset(0, 0)),
          const Shadow(
            color: Colors.black,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ];
        break;
      case 'Typewriter':
        fontFamily = 'monospace';
        weight = FontWeight.w700;
        spacing = 1.5;
        break;
      case 'Serif':
      case 'Elegant':
        fontFamily = 'serif';
        weight = FontWeight.w600;
        spacing = 0.5;
        break;
      case 'Comic':
        fontFamily = 'cursive';
        weight = FontWeight.w800;
        break;
      case 'Classic':
      default:
        weight = FontWeight.bold;
        break;
    }

    if (bgMode == 0 && shadows == null) {
      shadows = const [
        Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 2)),
      ];
    }

    return TextStyle(
      color: textColor,
      fontSize: fontSize,
      fontWeight: weight,
      fontFamily: fontFamily,
      letterSpacing: spacing,
      shadows: shadows,
    );
  }

  static BoxDecoration? getBackground({
    required int bgMode,
    required Color bgColor,
    required Color textColor,
  }) {
    if (bgMode == 1) {
      return BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      );
    } else if (bgMode == 2) {
      return BoxDecoration(
        color: bgColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1),
      );
    } else if (bgMode == 3) {
      return BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor, width: 2.5),
      );
    }
    return null;
  }
}
