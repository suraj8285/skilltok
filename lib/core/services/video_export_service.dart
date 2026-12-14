import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import '../../core/utils/overlay_text_style.dart';
import '../../model/video_editor_models.dart';

class _OverlaySpec {
  final String filePath;
  final double startTime;
  final double endTime;

  _OverlaySpec({
    required this.filePath,
    required this.startTime,
    required this.endTime,
  });
}

class VideoOverlayRenderer {
  static Future<File?> renderTextOverlayToPng({
    required TextOverlayItem item,
    required double canvasWidth,
    required double canvasHeight,
    required String outputPath,
    double previewHeight = 640.0,
  }) async {
    try {
      final scaleFactor =
          canvasHeight / (previewHeight > 0 ? previewHeight : 640.0);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, canvasWidth, canvasHeight),
      );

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

      final picture = recorder.endRecording();
      final img = await picture.toImage(
        canvasWidth.toInt(),
        canvasHeight.toInt(),
      );
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final file = File(outputPath);
        await file.writeAsBytes(byteData.buffer.asUint8List());
        return file;
      }
    } catch (e) {
      debugPrint('Failed to render text overlay to PNG: $e');
    }
    return null;
  }

  static Future<File?> renderStickerOverlayToPng({
    required StickerOverlayItem item,
    required double canvasWidth,
    required double canvasHeight,
    required String outputPath,
    double previewHeight = 640.0,
  }) async {
    try {
      final scaleFactor =
          canvasHeight / (previewHeight > 0 ? previewHeight : 640.0);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, canvasWidth, canvasHeight),
      );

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

      final picture = recorder.endRecording();
      final img = await picture.toImage(
        canvasWidth.toInt(),
        canvasHeight.toInt(),
      );
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final file = File(outputPath);
        await file.writeAsBytes(byteData.buffer.asUint8List());
        return file;
      }
    } catch (e) {
      debugPrint('Failed to render sticker overlay to PNG: $e');
    }
    return null;
  }
}

class VideoExportService {
  final Dio _dio = Dio();

  /// Check karta hai ki video mein audio stream hai ya nahi.
  Future<bool> _hasAudioStream(String path) async {
    try {
      final info = await FFprobeKit.getMediaInformation(path);
      final streams = info.getMediaInformation()?.getStreams() ?? [];
      return streams.any((s) => s.getType() == 'audio');
    } catch (_) {
      return true;
    }
  }

  Future<String?> exportVideo({
    required String videoPath,
    required VideoEditResult editResult,
    required Function(double progress, String statusText) onProgress,
  }) async {
    try {
      onProgress(0.05, 'Preparing export settings...');
      final dir = await getTemporaryDirectory();
      final outputPath =
          '${dir.path}/export_${DateTime.now().millisecondsSinceEpoch}.mp4';

      print(
        'Export start -> voiceoverPath: ${editResult.voiceoverPath}, '
        'music: ${editResult.music?.title}, muted: ${editResult.isMuted}',
      );

      String? musicFilePath;
      if (editResult.music != null) {
        final music = editResult.music!;
        if (music.localPath != null && File(music.localPath!).existsSync()) {
          musicFilePath = music.localPath;
        } else if (music.url != null && music.url!.isNotEmpty) {
          onProgress(0.10, 'Downloading background music...');
          try {
            final cacheDir = await getTemporaryDirectory();
            final musicFileName =
                'music_${music.id.isNotEmpty ? music.id : DateTime.now().millisecondsSinceEpoch}.mp3';
            final cachedFile = File('${cacheDir.path}/$musicFileName');

            if (!await cachedFile.exists()) {
              await _dio.download(music.url!, cachedFile.path);
            }
            musicFilePath = cachedFile.path;
          } catch (e) {
            print('Failed to download background music: $e');
          }
        }
      }

      onProgress(0.20, 'Rendering text and sticker overlays...');
      final List<_OverlaySpec> overlaySpecs = [];

      double exportCanvasW = 1080.0;
      double exportCanvasH = 1920.0;
      if (editResult.aspectRatioLabel == '1:1') {
        exportCanvasW = 1080.0;
        exportCanvasH = 1080.0;
      } else if (editResult.aspectRatioLabel == '4:5') {
        exportCanvasW = 1080.0;
        exportCanvasH = 1350.0;
      } else if (editResult.aspectRatioLabel == '16:9') {
        exportCanvasW = 1920.0;
        exportCanvasH = 1080.0;
      }

      for (int i = 0; i < editResult.textOverlays.length; i++) {
        final item = editResult.textOverlays[i];
        if (item.text.trim().isEmpty) continue;
        final pngPath =
            '${dir.path}/overlay_txt_${i}_${DateTime.now().millisecondsSinceEpoch}.png';
        final rendered = await VideoOverlayRenderer.renderTextOverlayToPng(
          item: item,
          canvasWidth: exportCanvasW,
          canvasHeight: exportCanvasH,
          outputPath: pngPath,
        );
        if (rendered != null) {
          overlaySpecs.add(
            _OverlaySpec(
              filePath: rendered.path,
              startTime: item.startTime,
              endTime: item.endTime,
            ),
          );
        }
      }

      for (int i = 0; i < editResult.stickerOverlays.length; i++) {
        final item = editResult.stickerOverlays[i];
        final pngPath =
            '${dir.path}/overlay_stk_${i}_${DateTime.now().millisecondsSinceEpoch}.png';
        final rendered = await VideoOverlayRenderer.renderStickerOverlayToPng(
          item: item,
          canvasWidth: exportCanvasW,
          canvasHeight: exportCanvasH,
          outputPath: pngPath,
        );
        if (rendered != null) {
          overlaySpecs.add(
            _OverlaySpec(
              filePath: rendered.path,
              startTime: item.startTime,
              endTime: item.endTime,
            ),
          );
        }
      }

      onProgress(0.30, 'Building FFmpeg processing graph...');

      // Trim duration (source timeline)
      final trimStart = editResult.trimStart;
      final trimEnd = editResult.trimEnd > trimStart
          ? editResult.trimEnd
          : trimStart + 1.0;
      final duration = trimEnd - trimStart;
      // Output duration (speed ke baad)
      final outDuration = duration / editResult.playbackSpeed;

      // Build FFmpeg command arguments
      final List<String> cmdArgs = [];

      // 1. Input video (with trim)
      if (trimStart > 0) {
        cmdArgs.add('-ss');
        cmdArgs.add(trimStart.toStringAsFixed(2));
      }
      cmdArgs.add('-i');
      cmdArgs.add(videoPath);

      // 2. Input music (if present)
      bool hasMusic = musicFilePath != null && File(musicFilePath).existsSync();
      int musicInputIdx = -1;
      if (hasMusic) {
        musicInputIdx = 1;
        cmdArgs.add('-ss');
        cmdArgs.add(editResult.musicStartOffset.toStringAsFixed(2));
        cmdArgs.add('-stream_loop');
        cmdArgs.add('-1');
        cmdArgs.add('-i');
        cmdArgs.add(musicFilePath);
      }

      // 3. Input voiceover (if present) - trimStart ke saath cut
      bool hasVoiceover =
          editResult.voiceoverPath != null &&
          editResult.voiceoverPath!.isNotEmpty &&
          File(editResult.voiceoverPath!).existsSync();
      int voiceoverInputIdx = -1;
      if (hasVoiceover) {
        voiceoverInputIdx = hasMusic ? 2 : 1;
        if (trimStart > 0) {
          cmdArgs.add('-ss');
          cmdArgs.add(trimStart.toStringAsFixed(2));
        }
        cmdArgs.add('-i');
        cmdArgs.add(editResult.voiceoverPath!);
      }

      // 4. Input overlays
      final overlayStartIdx = 1 + (hasMusic ? 1 : 0) + (hasVoiceover ? 1 : 0);
      for (final spec in overlaySpecs) {
        cmdArgs.add('-i');
        cmdArgs.add(spec.filePath);
      }

      // Build filter lists
      List<String> videoFilters = [];

      // Speed filter (video)
      if (editResult.playbackSpeed != 1.0) {
        final pts = (1.0 / editResult.playbackSpeed).toStringAsFixed(4);
        videoFilters.add('setpts=$pts*PTS');
      }

      // Color filter preset matrix
      if (editResult.filter.matrix != null &&
          editResult.filter.id != 'normal') {
        final m = editResult.filter.matrix!;
        videoFilters.add(
          'colorchannelmixer=rr=${m[0]}:rg=${m[1]}:rb=${m[2]}:ra=${m[3]}:gr=${m[5]}:gg=${m[6]}:gb=${m[7]}:ga=${m[8]}:br=${m[10]}:bg=${m[11]}:bb=${m[12]}:ba=${m[13]}',
        );
      }

      // Adjustments (brightness, contrast, saturation)
      if (editResult.brightness != 0.0 ||
          editResult.contrast != 1.0 ||
          editResult.saturation != 1.0) {
        videoFilters.add(
          'eq=brightness=${editResult.brightness}:contrast=${editResult.contrast}:saturation=${editResult.saturation}',
        );
      }

      // Rotation / Flip
      if (editResult.rotationAngle == 90) {
        videoFilters.add('transpose=1');
      } else if (editResult.rotationAngle == 180) {
        videoFilters.add('transpose=2,transpose=2');
      } else if (editResult.rotationAngle == 270) {
        videoFilters.add('transpose=2');
      }
      if (editResult.isFlipped) {
        videoFilters.add('hflip');
      }

      // Aspect Ratio / Custom Crop
      if (editResult.cropLeft > 0 ||
          editResult.cropRight > 0 ||
          editResult.cropTop > 0 ||
          editResult.cropBottom > 0) {
        final cl = editResult.cropLeft.clamp(0.0, 0.45);
        final cr = editResult.cropRight.clamp(0.0, 0.45);
        final ct = editResult.cropTop.clamp(0.0, 0.45);
        final cb = editResult.cropBottom.clamp(0.0, 0.45);
        videoFilters.add(
          'crop=trunc(iw*(1-$cl-$cr)/2)*2:trunc(ih*(1-$ct-$cb)/2)*2:trunc(iw*$cl/2)*2:trunc(ih*$ct/2)*2',
        );
      } else if (editResult.cropZoom > 1.0 ||
          editResult.cropPan != Offset.zero) {
        final z = editResult.cropZoom;
        final px = -editResult.cropPan.dx;
        final py = -editResult.cropPan.dy;
        videoFilters.add(
          'crop=trunc(iw/$z/2)*2:trunc(ih/$z/2)*2:trunc(((iw-iw/$z)/2+$px)/2)*2:trunc(((ih-ih/$z)/2+$py)/2)*2',
        );
      } else if (editResult.aspectRatioLabel == '1:1') {
        videoFilters.add(
          'crop=trunc(min(iw\\,ih)/2)*2:trunc(min(iw\\,ih)/2)*2',
        );
      } else if (editResult.aspectRatioLabel == '4:5') {
        videoFilters.add(
          'crop=trunc(min(iw\\,ih*4/5)/2)*2:trunc(min(ih\\,iw*5/4)/2)*2',
        );
      } else if (editResult.aspectRatioLabel == '16:9') {
        videoFilters.add('crop=trunc(iw/2)*2:trunc((iw*9/16)/2)*2');
      }

      // Target dimensions + yuv420p
      videoFilters.add(
        'scale=${exportCanvasW.toInt()}:${exportCanvasH.toInt()}:force_original_aspect_ratio=decrease',
      );
      videoFilters.add(
        'pad=${exportCanvasW.toInt()}:${exportCanvasH.toInt()}:(ow-iw)/2:(oh-ih)/2',
      );
      videoFilters.add('format=yuv420p');

      // ---- VIDEO filter_complex ----
      String filterComplex = '';
      final String baseVideoTag = overlaySpecs.isNotEmpty
          ? '[v_base];'
          : '[v];';
      filterComplex += '[0:v]${videoFilters.join(",")}$baseVideoTag';

      if (overlaySpecs.isNotEmpty) {
        String currentTag = 'v_base';
        for (int i = 0; i < overlaySpecs.length; i++) {
          final spec = overlaySpecs[i];
          final inputIdx = overlayStartIdx + i;
          final nextTag = (i == overlaySpecs.length - 1) ? 'v' : 'v_ov_$i';
          final t1 = ((spec.startTime - trimStart) / editResult.playbackSpeed)
              .clamp(0.0, outDuration);
          final t2 = ((spec.endTime - trimStart) / editResult.playbackSpeed)
              .clamp(0.0, outDuration);

          filterComplex +=
              '[$currentTag][$inputIdx:v]overlay=0:0:enable=\'between(t,${t1.toStringAsFixed(2)},${t2.toStringAsFixed(2)})\'[$nextTag];';
          currentTag = nextTag;
        }
      }

      // ---- AUDIO ----
      final List<String> mixInputs = [];
      final String tempoFilter = editResult.playbackSpeed != 1.0
          ? 'atempo=${editResult.playbackSpeed.clamp(0.5, 2.0).toStringAsFixed(2)}'
          : '';

      // Sab audio ko same format me laao, warna amix me mono/stereo mismatch hota hai
      const String fmt =
          'aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo';

      // Original audio (sirf agar video mein audio stream ho)
      final bool videoHasAudio = await _hasAudioStream(videoPath);
      if (videoHasAudio) {
        final vol = editResult.isMuted ? 0.0 : editResult.originalVolume;
        final origChain = [
          fmt,
          if (tempoFilter.isNotEmpty) tempoFilter,
          'volume=$vol',
        ].join(',');
        filterComplex += '[0:a]$origChain[orig];';
        mixInputs.add('[orig]');
      }

      // Background music
      if (hasMusic) {
        filterComplex +=
            '[$musicInputIdx:a]$fmt,volume=${editResult.musicVolume},atrim=0:${outDuration.toStringAsFixed(2)},asetpts=PTS-STARTPTS[music];';
        mixInputs.add('[music]');
      }

      // Voiceover
      if (hasVoiceover) {
        final voFile = File(editResult.voiceoverPath!);
        print(
          'Export voiceover: ${voFile.path}, size=${voFile.lengthSync()} bytes, inputIdx=$voiceoverInputIdx',
        );
        final voChain = [
          fmt,
          'volume=${editResult.voiceoverVolume}',
          if (tempoFilter.isNotEmpty) tempoFilter,
          'atrim=0:${outDuration.toStringAsFixed(2)}',
          'asetpts=PTS-STARTPTS',
        ].join(',');
        filterComplex += '[$voiceoverInputIdx:a]$voChain[vo];';
        mixInputs.add('[vo]');
      } else {
        print('Export: voiceover NAHI mila. path=${editResult.voiceoverPath}');
      }

      if (mixInputs.isEmpty) {
        // Koi audio nahi: silent track
        filterComplex +=
            'anullsrc=r=44100:cl=stereo,atrim=0:${outDuration.toStringAsFixed(2)}[a]';
      } else if (mixInputs.length == 1) {
        filterComplex += '${mixInputs.first}anull[a]';
      } else {
        filterComplex +=
            '${mixInputs.join('')}amix=inputs=${mixInputs.length}:duration=longest:dropout_transition=0:normalize=0[a]';
      }

      cmdArgs.add('-filter_complex');
      cmdArgs.add(filterComplex);
      cmdArgs.add('-map');
      cmdArgs.add('[v]');
      cmdArgs.add('-map');
      cmdArgs.add('[a]');
      cmdArgs.add('-t');
      cmdArgs.add(outDuration.toStringAsFixed(2));
      cmdArgs.add('-c:v');
      cmdArgs.add('libx264');
      cmdArgs.add('-preset');
      cmdArgs.add('fast');
      cmdArgs.add('-pix_fmt');
      cmdArgs.add('yuv420p');
      cmdArgs.add('-c:a');
      cmdArgs.add('aac');
      cmdArgs.add('-b:a');
      cmdArgs.add('128k');
      cmdArgs.add(outputPath);

      onProgress(0.40, 'Encoding video with FFmpeg...');
      print('FFmpeg filter_complex: $filterComplex');

      final session = await FFmpegKit.executeWithArguments(cmdArgs);
      final returnCode = await session.getReturnCode();

      // Clean up temporary PNG files
      for (final spec in overlaySpecs) {
        try {
          final file = File(spec.filePath);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }

      if (ReturnCode.isSuccess(returnCode)) {
        onProgress(1.0, 'Export completed successfully!');
        return outputPath;
      } else {
        final logs = await session.getLogsAsString();
        print('FFmpeg export failed: $logs');
        throw Exception('Video export failed with return code $returnCode');
      }
    } catch (e) {
      print('VideoExportService error: $e');
      throw Exception('Video export failed: $e');
    }
  }
}
