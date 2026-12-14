import 'package:flutter/material.dart';

class StorySegmentRingPainter extends CustomPainter {
  final int segmentCount;
  final Color color;
  StorySegmentRingPainter({required this.segmentCount, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    const gapDegrees = 6.0;
    final sweepDegrees = (360 / segmentCount) - gapDegrees;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < segmentCount; i++) {
      final startDegrees = i * (360 / segmentCount) - 90 + (gapDegrees / 2);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startDegrees * 3.1415926535 / 180,
        sweepDegrees * 3.1415926535 / 180,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant StorySegmentRingPainter oldDelegate) {
    return oldDelegate.segmentCount != segmentCount ||
        oldDelegate.color != color;
  }
}
