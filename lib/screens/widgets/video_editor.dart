import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/video_color_math.dart';
import '../../core/utils/overlay_text_style.dart';
import '../../model/video_editor_models.dart';
import 'video_editor_panels.dart';
import 'music_picker_sheet.dart';
import 'text_editor.dart';

class VideoEditor {
  static Future<VideoEditResult?> open(
    BuildContext context, {
    required File videoFile,
    VideoEditResult? initialSettings,
    bool isVideo = true,
  }) async {
    return await Navigator.push<VideoEditResult>(
      context,
      MaterialPageRoute(
        builder: (_) => VideoEditorScreen(
          videoPath: videoFile.path,
          initialResult: initialSettings,
          isVideo: isVideo,
        ),
      ),
    );
  }
}

class VideoEditorScreen extends StatefulWidget {
  final String videoPath;
  final VideoEditResult? initialResult;
  final bool isVideo;

  const VideoEditorScreen({
    super.key,
    required this.videoPath,
    this.initialResult,
    this.isVideo = true,
  });

  @override
  State<VideoEditorScreen> createState() => _VideoEditorState();
}

class _VideoEditorState extends State<VideoEditorScreen>
    with TickerProviderStateMixin {
  late VideoPlayerController _videoPlayerController;

  // Audio focus fight rokne ke liye interruption handling OFF
  final AudioPlayer _musicPlayer = AudioPlayer(
    handleInterruptions: false,
    androidApplyAudioAttributes: false,
    handleAudioSessionActivation: false,
  );
  bool _isInitialized = false;
  bool _isPlaying = true;

  // Edit State
  VideoFilterPreset _selectedFilter = VideoFilterPresets.normal;
  double _filterIntensity = 1.0;
  double _playbackSpeed = 1.0;
  bool _isMuted = false;
  double _trimStart = 0.0;
  double _trimEnd = 10.0;
  double _totalDuration = 10.0;

  // Audio State
  AudioTrack? _selectedMusic;
  double _musicStartOffset = 0.0;
  double _originalVolume = 1.0;
  double _musicVolume = 1.0;

  // Voiceover State
  final AudioPlayer _voiceoverPlayer = AudioPlayer(
    handleInterruptions: false,
    androidApplyAudioAttributes: false,
    handleAudioSessionActivation: false,
  );
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _voiceoverPath;
  double _voiceoverVolume = 1.0;
  bool _isRecordingVoiceover = false;
  int _recordingDurationSec = 0;
  Timer? _recordingTimer;

  // Adjust State
  double _brightness = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;

  // Transform State
  int _rotationAngle = 0;
  bool _isFlipped = false;
  String _aspectRatioLabel = "9:16";

  // Crop State
  double _cropZoom = 1.0;
  Offset _cropPan = Offset.zero;
  double _cropLeft = 0.0;
  double _cropTop = 0.0;
  double _cropRight = 0.0;
  double _cropBottom = 0.0;
  double _baseCropZoom = 1.0;
  Offset _baseCropPan = Offset.zero;
  String _cropRatioLabel = "Original";

  // Overlays
  List<TextOverlayItem> _textOverlays = [];
  List<StickerOverlayItem> _stickerOverlays = [];
  bool _isDraggingText = false;
  bool _isOverTrashBin = false;
  double _baseScale = 1.0;
  double _baseRotation = 0.0;

  // Active Tool Panel
  int _activePanelIndex =
      -1; // 0: Filter, 1: Adjust, 2: Speed, 3: Trim, 4: Text, 5: Sticker, 6: Audio, 7: Ratio, 8: Crop

  // Timeline Thumbnails
  List<Uint8List> _timelineThumbnails = [];

  double _imageAspectRatio = 9 / 16;

  @override
  void initState() {
    super.initState();
    if (widget.initialResult != null) {
      final r = widget.initialResult!;
      _selectedFilter = r.filter;
      _filterIntensity = r.filterIntensity;
      _playbackSpeed = r.playbackSpeed;
      _isMuted = r.isMuted;
      _trimStart = r.trimStart;
      _trimEnd = r.trimEnd;
      _selectedMusic = r.music;
      _musicStartOffset = r.musicStartOffset;
      _originalVolume = r.originalVolume;
      _musicVolume = r.musicVolume;
      _rotationAngle = r.rotationAngle;
      _isFlipped = r.isFlipped;
      _aspectRatioLabel = r.aspectRatioLabel;
      _brightness = r.brightness;
      _contrast = r.contrast;
      _saturation = r.saturation;
      _cropZoom = r.cropZoom;
      _cropPan = r.cropPan;
      _cropRatioLabel = r.cropRatioLabel;
      _textOverlays = List.from(r.textOverlays);
      _stickerOverlays = List.from(r.stickerOverlays);

      _voiceoverPath = r.voiceoverPath;
      _voiceoverVolume = r.voiceoverVolume;

      _cropLeft = r.cropLeft;
      _cropTop = r.cropTop;
      _cropRight = r.cropRight;
      _cropBottom = r.cropBottom;
    }

    if (widget.isVideo) {
      _initVideoPlayer();
    } else {
      _initPhotoPlayer();
    }
  }

  Future<void> _initPhotoPlayer() async {
    try {
      final bytes = await File(widget.videoPath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _isInitialized = true;
          _totalDuration = 5.0;
          _imageAspectRatio = frame.image.width / frame.image.height;
        });
      }
    } catch (e) {
      debugPrint('Error initializing photo preview: $e');
      if (mounted) {
        setState(() => _isInitialized = true);
      }
    }
  }

  Future<void> _initVideoPlayer() async {
    _videoPlayerController = VideoPlayerController.file(
      File(widget.videoPath),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await _videoPlayerController.initialize();
      final dur = _videoPlayerController.value.duration.inMilliseconds / 1000.0;
      setState(() {
        _isInitialized = true;
        if (widget.initialResult == null) {
          _trimEnd = dur > 0 ? dur : 10.0;
        }
        _totalDuration = dur > 0 ? dur : 10.0;
      });

      _videoPlayerController.setLooping(true);
      await _videoPlayerController.setVolume(_isMuted ? 0.0 : _originalVolume);

      // ── Voiceover preload (play se PEHLE) ──
      bool voiceoverReady = false;
      final voPath = _voiceoverPath;
      if (voPath != null && voPath.isNotEmpty) {
        try {
          if (File(voPath).existsSync()) {
            await _voiceoverPlayer.setFilePath(voPath);
            await _voiceoverPlayer.setVolume(_voiceoverVolume);
            voiceoverReady = true;
          } else if (mounted) {
            setState(() => _voiceoverPath = null);
          }
        } catch (e) {
          debugPrint('Error preloading voiceover: $e');
        }
      }

      // ── Music preload ──
      bool musicReady = false;
      if (_selectedMusic != null) {
        final url = _selectedMusic!.url ?? _selectedMusic!.localPath;
        if (url != null && url.isNotEmpty) {
          try {
            await _musicPlayer.stop();
            if (url.startsWith('http://') || url.startsWith('https://')) {
              await _musicPlayer.setUrl(url);
            } else {
              await _musicPlayer.setFilePath(url);
            }
            await _musicPlayer.setVolume(_musicVolume);
            await _musicPlayer.setLoopMode(LoopMode.all);
            musicReady = true;
          } catch (e) {
            debugPrint('Error loading initial music: $e');
          }
        }
      }

      // ── Loop listener ──
      Duration lastPosition = Duration.zero;
      _videoPlayerController.addListener(() {
        if (!mounted) return;
        final value = _videoPlayerController.value;
        if (value.isPlaying) {
          final currentPos = value.position;
          setState(() {});
          // Video loop hua to voiceover + music dono restart
          if (currentPos < lastPosition &&
              (lastPosition - currentPos) > const Duration(milliseconds: 500)) {
            if (_voiceoverPath != null && !_isRecordingVoiceover) {
              _voiceoverPlayer.seek(Duration.zero);
              _voiceoverPlayer.play();
            }
            if (_selectedMusic != null) {
              _musicPlayer.seek(Duration.zero);
            }
          }
          lastPosition = currentPos;
        }
      });

      // ── Ab sab ek saath start karo ──
      await _videoPlayerController.play();
      if (musicReady) _musicPlayer.play();
      if (voiceoverReady) {
        await _voiceoverPlayer.seek(Duration.zero);
        _voiceoverPlayer.play();
      }

      _generateThumbnails();
    } catch (e) {
      debugPrint('Video init error: $e');
    }
  }

  Future<void> _generateThumbnails() async {
    try {
      final duration = _totalDuration > 0 ? _totalDuration : 10.0;
      final step = duration / 6;
      List<Uint8List> tempThumbs = [];

      for (int i = 0; i < 6; i++) {
        final timeMs = (i * step * 1000).toInt();
        final thumb = await VideoThumbnail.thumbnailData(
          video: widget.videoPath,
          timeMs: timeMs,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 120,
          quality: 50,
        );
        if (thumb != null && thumb.isNotEmpty) {
          tempThumbs.add(thumb);
        }
      }

      if (tempThumbs.isNotEmpty && mounted) {
        setState(() => _timelineThumbnails = tempThumbs);
      }
    } catch (e) {
      debugPrint('Error generating video thumbnails: $e');
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    _voiceoverPlayer.dispose();
    _musicPlayer.dispose();
    if (widget.isVideo) {
      _videoPlayerController.dispose();
    }
    super.dispose();
  }

  void _togglePlayPause() {
    if (!widget.isVideo) return;
    if (_isRecordingVoiceover) return; // recording ke time toggle ignore

    setState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        final currentPos = _videoPlayerController.value.position;
        _videoPlayerController.play();
        if (_selectedMusic != null) {
          _musicPlayer.seek(currentPos);
          _musicPlayer.play();
        }
        if (_voiceoverPath != null) {
          _voiceoverPlayer.seek(currentPos);
          _voiceoverPlayer.play();
        }
      } else {
        _videoPlayerController.pause();
        _musicPlayer.pause();
        _voiceoverPlayer.pause();
      }
    });
  }

  Future<void> _startVoiceoverRecording() async {
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please allow Microphone permission in phone Settings to record voiceover.',
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final path =
          '${tempDir.path}/voiceover_${DateTime.now().millisecondsSinceEpoch}.m4a';

      // Recording ke time baaki sab audio band
      await _musicPlayer.pause();
      await _voiceoverPlayer.pause();
      await _videoPlayerController.setVolume(0.0);

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 44100,
          bitRate: 128000,
          numChannels: 1,
        ),
        path: path,
      );

      final isRec = await _audioRecorder.isRecording();
      debugPrint('Voiceover isRecording: $isRec -> $path');
      if (!isRec) {
        throw Exception('Recorder start nahi hua');
      }

      setState(() {
        _voiceoverPath = path;
        _isRecordingVoiceover = true;
        _recordingDurationSec = 0;
        _isPlaying = true;
      });

      await _videoPlayerController.seekTo(Duration.zero);
      await _videoPlayerController.play();

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted && _isRecordingVoiceover) {
          setState(() => _recordingDurationSec++);
        }
      });
    } catch (e) {
      debugPrint('Voiceover recording error: $e');
      await _videoPlayerController.setVolume(_isMuted ? 0.0 : _originalVolume);
      if (mounted) {
        setState(() => _isRecordingVoiceover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recording error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _stopVoiceoverRecording() async {
    try {
      _recordingTimer?.cancel();
      final recordedPath = await _audioRecorder.stop();
      await _videoPlayerController.pause();
      await _videoPlayerController.setVolume(_isMuted ? 0.0 : _originalVolume);

      final finalPath = (recordedPath != null && recordedPath.isNotEmpty)
          ? recordedPath
          : _voiceoverPath;

      final file = finalPath != null ? File(finalPath) : null;
      final size = (file != null && file.existsSync()) ? file.lengthSync() : 0;
      debugPrint('Voiceover stop -> path: $finalPath, size: $size bytes');

      if (size <= 0) {
        setState(() {
          _isRecordingVoiceover = false;
          _isPlaying = false;
          _voiceoverPath = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Voiceover empty record hua. Dobara try karo.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      setState(() {
        _isRecordingVoiceover = false;
        _voiceoverPath = finalPath;
      });

      await _voiceoverPlayer.stop();
      await _voiceoverPlayer.setFilePath(finalPath!);
      await _voiceoverPlayer.setVolume(_voiceoverVolume);
      await _voiceoverPlayer.seek(Duration.zero);

      // Turant preview chalao: video + voiceover + music saath me
      await _videoPlayerController.seekTo(Duration.zero);
      await _videoPlayerController.play();
      _voiceoverPlayer.play();
      if (_selectedMusic != null) {
        await _musicPlayer.seek(Duration.zero);
        _musicPlayer.play();
      }
      if (mounted) setState(() => _isPlaying = true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎙️ Voiceover recorded successfully!'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Stop voiceover error: $e');
      if (mounted) {
        setState(() {
          _isRecordingVoiceover = false;
          _isPlaying = false;
        });
      }
    }
  }

  Future<void> _deleteVoiceover() async {
    try {
      await _voiceoverPlayer.stop();
      setState(() {
        _voiceoverPath = null;
      });
    } catch (e) {
      debugPrint('Delete voiceover error: $e');
    }
  }

  Future<void> _openMusicPicker() async {
    final track = await MusicPickerSheet.show(context);
    if (track != null) {
      setState(() {
        _selectedMusic = track;
        _musicStartOffset = 0.0;
      });
      final url = track.url ?? track.localPath;
      if (url != null && url.isNotEmpty) {
        try {
          await _musicPlayer.stop();
          if (url.startsWith('http://') || url.startsWith('https://')) {
            await _musicPlayer.setUrl(url);
          } else {
            await _musicPlayer.setFilePath(url);
          }
          await _musicPlayer.setVolume(_musicVolume);
          await _musicPlayer.setLoopMode(LoopMode.all);
          _musicPlayer.play();
        } catch (e) {
          debugPrint('Error playing music: $e');
        }
      }
      try {
        await _videoPlayerController.play();
      } catch (_) {}
      if (mounted) {
        setState(() => _isPlaying = true);
      }
    }
  }

  Future<void> _addNewTextOverlay() async {
    final newItem = TextOverlayItem(
      id: 'txt_${DateTime.now().millisecondsSinceEpoch}',
      text: '',
      position: const Offset(0.5, 0.5),
      fontStyle: 'Classic',
      textColor: Colors.white,
      bgColor: Colors.black,
      bgMode: 1,
      fontSize: 28,
    );

    final res = await TextEditor.open(context, newItem);
    if (res != null &&
        res.action == TextEditorAction.updated &&
        res.item != null) {
      setState(() {
        _textOverlays.add(res.item!);
      });
    }
  }

  Future<void> _editTextOverlay(TextOverlayItem item) async {
    final res = await TextEditor.open(context, item);
    if (res != null) {
      setState(() {
        if (res.action == TextEditorAction.updated && res.item != null) {
          final idx = _textOverlays.indexWhere((t) => t.id == item.id);
          if (idx != -1) {
            _textOverlays[idx] = res.item!;
          }
        } else if (res.action == TextEditorAction.deleted) {
          _textOverlays.removeWhere((t) => t.id == item.id);
        }
      });
    }
  }

  void _onDonePressed() {
    if (widget.isVideo) {
      _videoPlayerController.pause();
      _musicPlayer.pause();
      _voiceoverPlayer.pause();
    }

    debugPrint('Done pressed -> voiceoverPath: $_voiceoverPath');

    final result = VideoEditResult(
      filter: _selectedFilter,
      filterIntensity: _filterIntensity,
      playbackSpeed: _playbackSpeed,
      isMuted: _isMuted,
      trimStart: _trimStart,
      trimEnd: _trimEnd,
      textOverlays: _textOverlays,
      stickerOverlays: _stickerOverlays,
      music: _selectedMusic,
      musicStartOffset: _musicStartOffset,
      voiceoverPath: _voiceoverPath,
      voiceoverVolume: _voiceoverVolume,
      originalVolume: _originalVolume,
      musicVolume: _musicVolume,
      rotationAngle: _rotationAngle,
      isFlipped: _isFlipped,
      aspectRatioLabel: _aspectRatioLabel,
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      cropZoom: _cropZoom,
      cropPan: _cropPan,
      cropLeft: _cropLeft,
      cropTop: _cropTop,
      cropRight: _cropRight,
      cropBottom: _cropBottom,
      cropRatioLabel: _cropRatioLabel,
    );

    Navigator.pop(context, result);
  }

  double _getAspectRatioValue() {
    if (_aspectRatioLabel == '1:1') return 1.0;
    if (_aspectRatioLabel == '4:5') return 4 / 5;
    if (_aspectRatioLabel == '16:9') return 16 / 9;
    if (_aspectRatioLabel == '9:16') return 9 / 16;
    if (widget.isVideo &&
        _videoPlayerController.value.isInitialized &&
        _videoPlayerController.value.aspectRatio > 0) {
      return _videoPlayerController.value.aspectRatio;
    }
    if (!widget.isVideo && _imageAspectRatio > 0) {
      return _imageAspectRatio;
    }
    return 9 / 16;
  }

  double _getActualVideoAspectRatio() {
    if (widget.isVideo) {
      if (!_videoPlayerController.value.isInitialized) return 9 / 16;
      final size = _videoPlayerController.value.size;
      if (size.width == 0 || size.height == 0) return 9 / 16;

      final bool isRotated90Or270 =
          _rotationAngle == 90 || _rotationAngle == 270;
      final w = isRotated90Or270 ? size.height : size.width;
      final h = isRotated90Or270 ? size.width : size.height;
      return w / h;
    } else {
      return _imageAspectRatio > 0 ? _imageAspectRatio : 9 / 16;
    }
  }

  Widget _buildFilteredVideoPlayer() {
    Widget player;
    if (widget.isVideo) {
      if (!_videoPlayerController.value.isInitialized) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        );
      }

      final rawSize = _videoPlayerController.value.size;
      final bool isRotated90Or270 =
          _rotationAngle == 90 || _rotationAngle == 270;
      final w = isRotated90Or270 ? rawSize.height : rawSize.width;
      final h = isRotated90Or270 ? rawSize.width : rawSize.height;

      player = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: w > 0 ? w : 1080,
          height: h > 0 ? h : 1920,
          child: VideoPlayer(_videoPlayerController),
        ),
      );
    } else {
      player = Image.file(File(widget.videoPath), fit: BoxFit.cover);
    }

    if (_isFlipped || _rotationAngle != 0) {
      player = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..rotateZ(_rotationAngle * 3.1415926535 / 180)
          ..multiply(
            Matrix4.diagonal3Values(_isFlipped ? -1.0 : 1.0, 1.0, 1.0),
          ),
        child: player,
      );
    }

    if (_cropZoom > 1.0 || _cropPan != Offset.zero) {
      player = Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..scale(_cropZoom)
          ..translate(_cropPan.dx, _cropPan.dy),
        child: player,
      );
    }

    if (_cropLeft > 0 || _cropTop > 0 || _cropRight > 0 || _cropBottom > 0) {
      player = ClipRect(
        clipper: _BoundaryClipper(
          leftFraction: _cropLeft,
          topFraction: _cropTop,
          rightFraction: _cropRight,
          bottomFraction: _cropBottom,
        ),
        child: player,
      );
    }

    final combinedMatrix = VideoColorMath.combined(
      filter: _selectedFilter,
      intensity: _filterIntensity,
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
    );

    if (combinedMatrix != null) {
      player = ColorFiltered(
        colorFilter: ColorFilter.matrix(combinedMatrix),
        child: player,
      );
    }

    return player;
  }

  Widget _buildTextOverlayWidget(TextOverlayItem item) {
    final currentPosSec =
        (widget.isVideo && _videoPlayerController.value.isInitialized)
        ? _videoPlayerController.value.position.inMilliseconds / 1000.0
        : 0.0;

    final isPanelActive = _activePanelIndex == 4 || _activePanelIndex == 9;
    final isVisible =
        !widget.isVideo ||
        isPanelActive ||
        _isDraggingText ||
        (currentPosSec >= item.startTime && currentPosSec <= item.endTime);

    if (!isVisible) return const SizedBox.shrink();

    final textStyle = OverlayTextStyle.getStyle(
      fontStyle: item.fontStyle,
      textColor: item.textColor,
      fontSize: item.fontSize * item.scale,
      bgMode: item.bgMode,
    );

    final bgDecoration = OverlayTextStyle.getBackground(
      bgMode: item.bgMode,
      bgColor: item.bgColor,
      textColor: item.textColor,
    );

    final alignX = ((item.position.dx - 0.5) * 2.0).clamp(-1.0, 1.0);
    final alignY = ((item.position.dy - 0.5) * 2.0).clamp(-1.0, 1.0);

    return Positioned.fill(
      child: Align(
        alignment: Alignment(alignX, alignY),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _editTextOverlay(item),
          onScaleStart: (details) {
            _baseScale = item.scale;
            _baseRotation = item.rotation;
            setState(() {
              _isDraggingText = true;
            });
          },
          onScaleUpdate: (details) {
            setState(() {
              if (details.pointerCount == 1) {
                final Size screenSize = MediaQuery.of(context).size;
                final newDx =
                    (item.position.dx +
                            details.focalPointDelta.dx / screenSize.width)
                        .clamp(0.05, 0.95);
                final newDy =
                    (item.position.dy +
                            details.focalPointDelta.dy / screenSize.height)
                        .clamp(0.05, 0.95);
                item.position = Offset(newDx, newDy);

                _isOverTrashBin = newDy > 0.78 && newDx > 0.35 && newDx < 0.65;
              }

              if (details.pointerCount >= 2) {
                item.scale = (_baseScale * details.scale).clamp(0.5, 3.5);
                item.rotation = _baseRotation + details.rotation;
              }
            });
          },
          onScaleEnd: (_) {
            if (_isOverTrashBin) {
              HapticFeedback.mediumImpact();
              setState(() {
                _textOverlays.removeWhere((t) => t.id == item.id);
                _isDraggingText = false;
                _isOverTrashBin = false;
              });
            } else {
              setState(() {
                _isDraggingText = false;
                _isOverTrashBin = false;
              });
            }
          },
          child: Transform.rotate(
            angle: item.rotation,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: bgDecoration,
              child: Text(
                item.text,
                style: textStyle,
                textAlign: item.alignment,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStickerOverlayWidget(StickerOverlayItem item) {
    final currentPosSec =
        (widget.isVideo && _videoPlayerController.value.isInitialized)
        ? _videoPlayerController.value.position.inMilliseconds / 1000.0
        : 0.0;

    final isPanelActive = _activePanelIndex == 5 || _activePanelIndex == 9;
    final isVisible =
        !widget.isVideo ||
        isPanelActive ||
        _isDraggingText ||
        (currentPosSec >= item.startTime && currentPosSec <= item.endTime);

    if (!isVisible) return const SizedBox.shrink();

    final alignX = ((item.position.dx - 0.5) * 2.0).clamp(-1.0, 1.0);
    final alignY = ((item.position.dy - 0.5) * 2.0).clamp(-1.0, 1.0);

    return Positioned.fill(
      child: Align(
        alignment: Alignment(alignX, alignY),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _baseScale = item.scale;
            _baseRotation = item.rotation;
            setState(() {
              _isDraggingText = true;
            });
          },
          onScaleUpdate: (details) {
            setState(() {
              if (details.pointerCount == 1) {
                final Size screenSize = MediaQuery.of(context).size;
                final newDx =
                    (item.position.dx +
                            details.focalPointDelta.dx / screenSize.width)
                        .clamp(0.05, 0.95);
                final newDy =
                    (item.position.dy +
                            details.focalPointDelta.dy / screenSize.height)
                        .clamp(0.05, 0.95);
                item.position = Offset(newDx, newDy);

                _isOverTrashBin = newDy > 0.78 && newDx > 0.35 && newDx < 0.65;
              }

              if (details.pointerCount >= 2) {
                item.scale = (_baseScale * details.scale).clamp(0.5, 3.5);
                item.rotation = _baseRotation + details.rotation;
              }
            });
          },
          onScaleEnd: (_) {
            if (_isOverTrashBin) {
              HapticFeedback.mediumImpact();
              setState(() {
                _stickerOverlays.removeWhere((s) => s.id == item.id);
                _isDraggingText = false;
                _isOverTrashBin = false;
              });
            } else {
              setState(() {
                _isDraggingText = false;
                _isOverTrashBin = false;
              });
            }
          },
          child: Transform.rotate(
            angle: item.rotation,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(8),
              child: Text(
                item.emoji,
                style: TextStyle(fontSize: 42 * item.scale),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrashBinOverlay() {
    return Positioned(
      bottom: 120,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: _isOverTrashBin ? 64 : 52,
          height: _isOverTrashBin ? 64 : 52,
          decoration: BoxDecoration(
            color: _isOverTrashBin ? Colors.redAccent : Colors.black54,
            shape: BoxShape.circle,
            border: Border.all(
              color: _isOverTrashBin ? Colors.white : Colors.white38,
              width: 2,
            ),
          ),
          child: Icon(
            Icons.delete_outline_rounded,
            color: Colors.white,
            size: _isOverTrashBin ? 32 : 26,
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveVideoCropOverlay() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        final leftPx = _cropLeft * w;
        final topPx = _cropTop * h;
        final rightPx = _cropRight * w;
        final bottomPx = _cropBottom * h;

        final cropW = (w - leftPx - rightPx).clamp(20.0, w);
        final cropH = (h - topPx - bottomPx).clamp(20.0, h);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Dark dimming layer outside crop rect
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topPx,
              child: Container(color: Colors.black.withValues(alpha: 0.55)),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: bottomPx,
              child: Container(color: Colors.black.withValues(alpha: 0.55)),
            ),
            Positioned(
              top: topPx,
              left: 0,
              width: leftPx,
              height: cropH,
              child: Container(color: Colors.black.withValues(alpha: 0.55)),
            ),
            Positioned(
              top: topPx,
              right: 0,
              width: rightPx,
              height: cropH,
              child: Container(color: Colors.black.withValues(alpha: 0.55)),
            ),

            // Active Crop Frame with 3x3 Grid
            Positioned(
              left: leftPx,
              top: topPx,
              width: cropW,
              height: cropH,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.accent, width: 2.0),
                ),
                child: Stack(
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.white30,
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.white30,
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Expanded(child: SizedBox.expand()),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: const BoxDecoration(
                              border: Border(
                                right: BorderSide(
                                  color: Colors.white30,
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            decoration: const BoxDecoration(
                              border: Border(
                                right: BorderSide(
                                  color: Colors.white30,
                                  width: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Expanded(child: SizedBox.expand()),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Left Handle
            Positioned(
              left: (leftPx - 15).clamp(0.0, w),
              top: topPx,
              width: 30,
              height: cropH,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _cropLeft = (_cropLeft + details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Center(
                  child: Container(
                    width: 6,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

            // Right Handle
            Positioned(
              left: (w - rightPx - 15).clamp(0.0, w),
              top: topPx,
              width: 30,
              height: cropH,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _cropRight = (_cropRight - details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Center(
                  child: Container(
                    width: 6,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

            // Top Handle
            Positioned(
              left: leftPx,
              top: (topPx - 15).clamp(0.0, h),
              width: cropW,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (details) {
                  setState(() {
                    _cropTop = (_cropTop + details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Center(
                  child: Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom Handle
            Positioned(
              left: leftPx,
              top: (h - bottomPx - 15).clamp(0.0, h),
              width: cropW,
              height: 30,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (details) {
                  setState(() {
                    _cropBottom = (_cropBottom - details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Center(
                  child: Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

            // Corner Handles
            Positioned(
              left: leftPx - 12,
              top: topPx - 12,
              width: 28,
              height: 28,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  setState(() {
                    _cropLeft = (_cropLeft + details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                    _cropTop = (_cropTop + details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            Positioned(
              left: (w - rightPx - 16),
              top: topPx - 12,
              width: 28,
              height: 28,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  setState(() {
                    _cropRight = (_cropRight - details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                    _cropTop = (_cropTop + details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            Positioned(
              left: leftPx - 12,
              top: (h - bottomPx - 16),
              width: 28,
              height: 28,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  setState(() {
                    _cropLeft = (_cropLeft + details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                    _cropBottom = (_cropBottom - details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            Positioned(
              left: (w - rightPx - 16),
              top: (h - bottomPx - 16),
              width: 28,
              height: 28,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  setState(() {
                    _cropRight = (_cropRight - details.delta.dx / w).clamp(
                      0.0,
                      0.45,
                    );
                    _cropBottom = (_cropBottom - details.delta.dy / h).clamp(
                      0.0,
                      0.45,
                    );
                  });
                },
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // ── 1. Fullscreen Immersive Video Canvas ──
            Positioned.fill(
              child: GestureDetector(
                onTap: _togglePlayPause,
                onScaleStart: (_) {
                  _baseCropZoom = _cropZoom;
                  _baseCropPan = _cropPan;
                },
                onScaleUpdate: (details) {
                  setState(() {
                    _cropZoom = (_baseCropZoom * details.scale).clamp(1.0, 3.5);
                    _cropPan = _baseCropPan + details.focalPointDelta;
                  });
                },
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _getAspectRatioValue(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: _buildFilteredVideoPlayer(),
                        ),
                        if (_activePanelIndex == 8)
                          Center(
                            child: AspectRatio(
                              aspectRatio: _getActualVideoAspectRatio(),
                              child: _buildInteractiveVideoCropOverlay(),
                            ),
                          ),
                        ..._textOverlays.map(
                          (item) => _buildTextOverlayWidget(item),
                        ),
                        ..._stickerOverlays.map(
                          (item) => _buildStickerOverlayWidget(item),
                        ),
                        if (widget.isVideo && !_isPlaying)
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white30,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 38,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            if (_isDraggingText) _buildTrashBinOverlay(),

            // ── 2. Top Action Bar Overlay ──
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                        if (widget.isVideo)
                          IconButton(
                            icon: Icon(
                              _isMuted || _originalVolume == 0.0
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: _isMuted || _originalVolume == 0.0
                                  ? Colors.redAccent
                                  : Colors.white,
                              size: 24,
                            ),
                            tooltip: _isMuted
                                ? 'Unmute Recorded Voice'
                                : 'Mute Recorded Voice',
                            onPressed: () {
                              setState(() {
                                _isMuted = !_isMuted;
                                _videoPlayerController.setVolume(
                                  _isMuted ? 0.0 : _originalVolume,
                                );
                              });
                            },
                          ),
                      ],
                    ),
                    if (_selectedMusic != null)
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: GestureDetector(
                            onTap: _openMusicPicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.accent,
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.music_note_rounded,
                                    color: AppColors.accent,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _selectedMusic!.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                      ),
                      onPressed: _onDonePressed,
                      child: const Text(
                        'Next',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── 3. Bottom Controls Overlay ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.95),
                        Colors.black.withValues(alpha: 0.70),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_activePanelIndex != -1)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          height: _activePanelIndex == 6 ? 285.0 : 135.0,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF141522,
                            ).withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white12,
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 16,
                                  right: 12,
                                  top: 6,
                                  bottom: 2,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _getPanelTitle(_activePanelIndex),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                    IconButton(
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(4),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        color: Colors.white70,
                                        size: 20,
                                      ),
                                      onPressed: () => setState(
                                        () => _activePanelIndex = -1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(child: _buildActivePanel()),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            _buildToolButton(
                              0,
                              Icons.filter_vintage_rounded,
                              'Filters',
                            ),
                            _buildToolButton(1, Icons.tune_rounded, 'Adjust'),
                            if (widget.isVideo)
                              _buildToolButton(2, Icons.speed_rounded, 'Speed'),
                            if (widget.isVideo)
                              _buildToolButton(
                                3,
                                Icons.content_cut_rounded,
                                'Trim',
                              ),
                            _buildToolButton(
                              4,
                              Icons.text_fields_rounded,
                              'Text',
                            ),
                            _buildToolButton(
                              5,
                              Icons.emoji_emotions_rounded,
                              'Stickers',
                            ),
                            if (widget.isVideo)
                              _buildToolButton(
                                9,
                                Icons.timer_outlined,
                                'Timing',
                              ),
                            if (widget.isVideo)
                              _buildToolButton(
                                6,
                                Icons.music_note_rounded,
                                'Audio',
                              ),
                            _buildToolButton(
                              7,
                              Icons.aspect_ratio_rounded,
                              'Ratio',
                            ),
                            _buildToolButton(8, Icons.crop_rounded, 'Crop'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getPanelTitle(int index) {
    switch (index) {
      case 0:
        return 'Filters';
      case 1:
        return 'Adjustments';
      case 2:
        return 'Playback Speed';
      case 3:
        return 'Trim Video';
      case 4:
        return 'Add Text';
      case 5:
        return 'Add Sticker';
      case 6:
        return 'Audio & Music';
      case 7:
        return 'Canvas & Ratio';
      case 8:
        return 'Crop Video';
      case 9:
        return 'Overlay Timing';
      default:
        return '';
    }
  }

  Widget _buildToolButton(int index, IconData icon, String label) {
    final isSel = _activePanelIndex == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        if (index == 4 && _textOverlays.isEmpty) {
          _addNewTextOverlay();
        }
        setState(() {
          _activePanelIndex = _activePanelIndex == index ? -1 : index;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSel ? AppColors.accent : Colors.white70,
              size: 22,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: isSel ? AppColors.accent : Colors.white70,
                fontSize: 10,
                fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivePanel() {
    switch (_activePanelIndex) {
      case 0:
        return VideoFilterPresetPanel(
          selectedFilter: _selectedFilter,
          filterIntensity: _filterIntensity,
          timelineThumbnails: _timelineThumbnails,
          onFilterSelected: (f) => setState(() => _selectedFilter = f),
          onIntensityChanged: (val) => setState(() => _filterIntensity = val),
        );
      case 1:
        return VideoEditorAdjustPanel(
          brightness: _brightness,
          contrast: _contrast,
          saturation: _saturation,
          onBrightnessChanged: (v) => setState(() => _brightness = v),
          onContrastChanged: (v) => setState(() => _contrast = v),
          onSaturationChanged: (v) => setState(() => _saturation = v),
        );
      case 2:
        return VideoEditorSpeedPanel(
          playbackSpeed: _playbackSpeed,
          speedOptions: const [0.5, 1.0, 1.5, 2.0],
          onSpeedSelected: (s) {
            setState(() => _playbackSpeed = s);
            _videoPlayerController.setPlaybackSpeed(s);
          },
        );
      case 3:
        return VideoEditorTrimPanel(
          trimStart: _trimStart,
          trimEnd: _trimEnd,
          totalDuration: _totalDuration,
          timelineThumbnails: _timelineThumbnails,
          onTrimChanged: (start, end) {
            setState(() {
              _trimStart = start;
              _trimEnd = end;
            });
            _videoPlayerController.seekTo(
              Duration(milliseconds: (start * 1000).toInt()),
            );
          },
        );
      case 4:
        return Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Add New Text',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: _addNewTextOverlay,
              ),
              if (_textOverlays.isNotEmpty) ...[
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.timer_outlined, size: 18),
                  label: const Text('Timing'),
                  onPressed: () => setState(() => _activePanelIndex = 9),
                ),
              ],
            ],
          ),
        );
      case 5:
        return VideoEditorStickersPanel(
          emojisList: const ['🔥', '❤️', '👏', '😂', '✨', '🚀', '💯', '😎'],
          onStickerSelected: (emoji) {
            setState(() {
              _stickerOverlays.add(
                StickerOverlayItem(
                  id: 'st_${DateTime.now().millisecondsSinceEpoch}',
                  emoji: emoji,
                  position: const Offset(0.5, 0.5),
                ),
              );
            });
          },
        );
      case 6:
        return VideoEditorAudioPanel(
          selectedMusic: _selectedMusic,
          isMuted: _isMuted,
          originalVolume: _originalVolume,
          musicVolume: _musicVolume,
          musicStartOffset: _musicStartOffset,
          voiceoverPath: _voiceoverPath,
          voiceoverVolume: _voiceoverVolume,
          isRecordingVoiceover: _isRecordingVoiceover,
          recordingDurationSec: _recordingDurationSec,
          onStartRecording: _startVoiceoverRecording,
          onStopRecording: _stopVoiceoverRecording,
          onDeleteVoiceover: _deleteVoiceover,
          onVoiceoverVolumeChanged: (v) {
            setState(() => _voiceoverVolume = v);
            _voiceoverPlayer.setVolume(v);
          },
          onMusicChanged: (track) {
            setState(() => _selectedMusic = track);
            if (track == null) {
              _musicPlayer.stop();
            }
          },
          onToggleMute: () {
            setState(() {
              _isMuted = !_isMuted;
              _videoPlayerController.setVolume(
                _isMuted ? 0.0 : _originalVolume,
              );
            });
          },
          onOriginalVolumeChanged: (v) {
            setState(() {
              _originalVolume = v;
              if (v > 0.0 && _isMuted) {
                _isMuted = false;
              } else if (v == 0.0) {
                _isMuted = true;
              }
              _videoPlayerController.setVolume(
                _isMuted ? 0.0 : _originalVolume,
              );
            });
          },
          onMusicVolumeChanged: (v) {
            setState(() => _musicVolume = v);
            _musicPlayer.setVolume(v);
          },
          onMusicStartOffsetChanged: (v) =>
              setState(() => _musicStartOffset = v),
          onOpenPicker: _openMusicPicker,
        );
      case 7:
        return VideoEditorRatioTransformPanel(
          aspectRatioLabel: _aspectRatioLabel,
          isFlipped: _isFlipped,
          onRatioSelected: (r) => setState(() => _aspectRatioLabel = r),
          onRotate: () =>
              setState(() => _rotationAngle = (_rotationAngle + 90) % 360),
          onFlip: () => setState(() => _isFlipped = !_isFlipped),
        );
      case 8:
        return VideoEditorCropPanel(
          cropZoom: _cropZoom,
          cropLeft: _cropLeft,
          cropTop: _cropTop,
          cropRight: _cropRight,
          cropBottom: _cropBottom,
          cropRatioLabel: _cropRatioLabel,
          onZoomChanged: (z) => setState(() => _cropZoom = z),
          onCropLeftChanged: (cl) => setState(() => _cropLeft = cl),
          onCropTopChanged: (ct) => setState(() => _cropTop = ct),
          onCropRightChanged: (cr) => setState(() => _cropRight = cr),
          onCropBottomChanged: (cb) => setState(() => _cropBottom = cb),
          onRatioSelected: (r) => setState(() => _cropRatioLabel = r),
          onReset: () => setState(() {
            _cropZoom = 1.0;
            _cropLeft = 0.0;
            _cropTop = 0.0;
            _cropRight = 0.0;
            _cropBottom = 0.0;
            _cropRatioLabel = 'Original';
          }),
        );
      case 9:
        return VideoEditorOverlayTimingPanel(
          textOverlays: _textOverlays,
          stickerOverlays: _stickerOverlays,
          totalDuration: _totalDuration,
          onTextOverlaysChanged: (updated) =>
              setState(() => _textOverlays = updated),
          onStickerOverlaysChanged: (updated) =>
              setState(() => _stickerOverlays = updated),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _BoundaryClipper extends CustomClipper<Rect> {
  final double leftFraction;
  final double topFraction;
  final double rightFraction;
  final double bottomFraction;

  _BoundaryClipper({
    required this.leftFraction,
    required this.topFraction,
    required this.rightFraction,
    required this.bottomFraction,
  });

  @override
  Rect getClip(Size size) {
    final left = size.width * leftFraction;
    final top = size.height * topFraction;
    final right = size.width * (1.0 - rightFraction);
    final bottom = size.height * (1.0 - bottomFraction);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  bool shouldReclip(_BoundaryClipper oldClipper) {
    return oldClipper.leftFraction != leftFraction ||
        oldClipper.topFraction != topFraction ||
        oldClipper.rightFraction != rightFraction ||
        oldClipper.bottomFraction != bottomFraction;
  }
}
