// lib/screens/widgets/video_export_dialog.dart
import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/video_export_service.dart';
import '../../model/video_editor_models.dart';

class VideoExportDialog extends StatefulWidget {
  final String videoPath;
  final VideoEditResult editResult;

  const VideoExportDialog({
    super.key,
    required this.videoPath,
    required this.editResult,
  });

  static Future<File?> show(
    BuildContext context, {
    required String videoPath,
    required VideoEditResult editResult,
  }) async {
    return await showDialog<File>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          VideoExportDialog(videoPath: videoPath, editResult: editResult),
    );
  }

  @override
  State<VideoExportDialog> createState() => _VideoExportDialogState();
}

class _VideoExportDialogState extends State<VideoExportDialog> {
  double _progress = 0.0;
  String _statusMessage = 'Initializing export...';
  bool _isExporting = true;
  String? _exportedFilePath;

  @override
  void initState() {
    super.initState();
    _startExport();
  }

  Future<void> _startExport() async {
    try {
      final exportService = VideoExportService();
      final path = await exportService.exportVideo(
        videoPath: widget.videoPath,
        editResult: widget.editResult,
        onProgress: (prog, msg) {
          if (mounted) {
            setState(() {
              _progress = prog;
              _statusMessage = msg;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _isExporting = false;
          _exportedFilePath = path;
          if (path != null) {
            _statusMessage = 'Video exported successfully!';
          } else {
            _statusMessage = 'Export failed. Please try again.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _statusMessage = 'Export failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _isExporting
                  ? 'Exporting Reel'
                  : (_exportedFilePath != null ? 'Success!' : 'Export Failed'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            if (_isExporting) ...[
              LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                color: AppColors.accent,
                backgroundColor: Colors.white24,
              ),
              const SizedBox(height: 16),
            ],
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 24),
            if (!_isExporting)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
                onPressed: () => Navigator.pop(
                  context,
                  _exportedFilePath != null ? File(_exportedFilePath!) : null,
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
