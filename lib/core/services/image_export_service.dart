import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../utils/overlay_text_style.dart';
import '../utils/video_color_math.dart';
import '../../model/video_editor_models.dart';

class ImageExportService {
  static Future<File?> exportPhoto({
    required String photoPath,
    required VideoEditResult editResult,
  }) async {
    try {
      final photoFile = File(photoPath);
      if (!await photoFile.exists()) return null;

      final bytes = await photoFile.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final ui.Image originalImg = frame.image;

      double targetW = originalImg.width.toDouble();
      double targetH = originalImg.height.toDouble();

      if (editResult.aspectRatioLabel == '1:1') {
        final minDim = targetW < targetH ? targetW : targetH;
        targetW = minDim;
        targetH = minDim;
      } else if (editResult.aspectRatioLabel == '4:5') {
        targetW = 1080.0;
        targetH = 1350.0;
      } else if (editResult.aspectRatioLabel == '16:9') {
        targetW = 1920.0;
        targetH = 1080.0;
      } else if (editResult.aspectRatioLabel == '9:16') {
        targetW = 1080.0;
        targetH = 1920.0;
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, targetW, targetH));

      // 1. Color filter matrix
      final combinedMatrix = VideoColorMath.combined(
        filter: editResult.filter,
        intensity: editResult.filterIntensity,
        brightness: editResult.brightness,
        contrast: editResult.contrast,
        saturation: editResult.saturation,
      );

      final paint = Paint();
      if (combinedMatrix != null) {
        paint.colorFilter = ColorFilter.matrix(combinedMatrix);
      }

      // 2. Base image draw with transform
      canvas.save();
      canvas.translate(targetW / 2, targetH / 2);

      if (editResult.rotationAngle != 0) {
        canvas.rotate(editResult.rotationAngle * 3.1415926535 / 180);
      }
      if (editResult.isFlipped) {
        canvas.scale(-1.0, 1.0);
      }

      double srcLeft = 0.0;
      double srcTop = 0.0;
      double srcW = originalImg.width.toDouble();
      double srcH = originalImg.height.toDouble();

      if (editResult.cropLeft > 0 ||
          editResult.cropRight > 0 ||
          editResult.cropTop > 0 ||
          editResult.cropBottom > 0) {
        srcLeft = srcW * editResult.cropLeft.clamp(0.0, 0.45);
        srcTop = srcH * editResult.cropTop.clamp(0.0, 0.45);
        srcW = srcW * (1.0 - editResult.cropLeft - editResult.cropRight);
        srcH = srcH * (1.0 - editResult.cropTop - editResult.cropBottom);
      }

      final srcRect = Rect.fromLTWH(srcLeft, srcTop, srcW, srcH);
      final dstRect = Rect.fromCenter(
        center: Offset.zero,
        width: targetW,
        height: targetH,
      );
      canvas.drawImageRect(originalImg, srcRect, dstRect, paint);
      canvas.restore();

      // 3. Render Text Overlays
      final scaleFactor = targetH / 640.0;
      for (final item in editResult.textOverlays) {
        if (item.text.trim().isEmpty) continue;
        _drawTextOverlayOnCanvas(canvas, item, targetW, targetH, scaleFactor);
      }

      // 4. Render Sticker Overlays
      for (final item in editResult.stickerOverlays) {
        _drawStickerOverlayOnCanvas(
          canvas,
          item,
          targetW,
          targetH,
          scaleFactor,
        );
      }

      final picture = recorder.endRecording();
      final img = await picture.toImage(targetW.toInt(), targetH.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final dir = await getTemporaryDirectory();
        final outputPath =
            '${dir.path}/edited_photo_${DateTime.now().millisecondsSinceEpoch}.png';
        final file = File(outputPath);
        await file.writeAsBytes(byteData.buffer.asUint8List());
        return file;
      }
    } catch (e) {
      debugPrint('ImageExportService error: $e');
    }
    return null;
  }

  static void _drawTextOverlayOnCanvas(
    Canvas canvas,
    TextOverlayItem item,
    double canvasWidth,
    double canvasHeight,
    double scaleFactor,
  ) {
    final centerX = item.position.dx * canvasWidth;
    final centerY = item.position.dy * canvasHeight;

    canvas.save();
    canvas.translate(centerX, centerY);
    canvas.rotate(item.rotation);

    final scaledFontSize = item.fontSize * item.scale * scaleFactor;
    final textStyle = OverlayTextStyle.getStyle(
      fontStyle: item.fontStyle,
      textColor: item.textColor,
      fontSize: scaledFontSize,
      bgMode: item.bgMode,
    );

    final textSpan = TextSpan(text: item.text, style: textStyle);
    final textPainter = TextPainter(
      text: textSpan,
      textAlign: item.alignment,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final paddingH = 14.0 * scaleFactor;
    final paddingV = 6.0 * scaleFactor;
    final textWidth = textPainter.width;
    final textHeight = textPainter.height;

    final boxRect = Rect.fromCenter(
      center: Offset.zero,
      width: textWidth + (paddingH * 2),
      height: textHeight + (paddingV * 2),
    );

    if (item.bgMode == 1) {
      final paint = Paint()..color = item.bgColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(boxRect, Radius.circular(12 * scaleFactor)),
        paint,
      );
    } else if (item.bgMode == 2) {
      final paint = Paint()..color = item.bgColor.withValues(alpha: 0.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(boxRect, Radius.circular(12 * scaleFactor)),
        paint,
      );
      final borderPaint = Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * scaleFactor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(boxRect, Radius.circular(12 * scaleFactor)),
        borderPaint,
      );
    } else if (item.bgMode == 3) {
      final borderPaint = Paint()
        ..color = item.textColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * scaleFactor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(boxRect, Radius.circular(12 * scaleFactor)),
        borderPaint,
      );
    }

    textPainter.paint(canvas, Offset(-textWidth / 2, -textHeight / 2));

    canvas.restore();
  }

  static void _drawStickerOverlayOnCanvas(
    Canvas canvas,
    StickerOverlayItem item,
    double canvasWidth,
    double canvasHeight,
    double scaleFactor,
  ) {
    final centerX = item.position.dx * canvasWidth;
    final centerY = item.position.dy * canvasHeight;

    canvas.save();
    canvas.translate(centerX, centerY);
    canvas.rotate(item.rotation);

    final scaledSize = 42.0 * item.scale * scaleFactor;

    final textSpan = TextSpan(
      text: item.emoji,
      style: TextStyle(fontSize: scaledSize),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    textPainter.paint(
      canvas,
      Offset(-textPainter.width / 2, -textPainter.height / 2),
    );

    canvas.restore();
  }
}
