// lib/model/video_editor_models.dart
import 'package:flutter/material.dart';

/// Audio track data model supporting library tracks, device audio, and voiceover (Phase 2 placeholder)
class AudioTrack {
  final String id;
  final String title;
  final String artist;
  final String? coverUrl;
  final String? url;
  final String? localPath;
  final double durationSec;
  final String source; // 'library' | 'device' | 'voiceover'

  const AudioTrack({
    required this.id,
    required this.title,
    required this.artist,
    this.coverUrl,
    this.url,
    this.localPath,
    required this.durationSec,
    required this.source,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'coverUrl': coverUrl,
    'url': url,
    'localPath': localPath,
    'durationSec': durationSec,
    'source': source,
  };

  factory AudioTrack.fromJson(Map<String, dynamic> json) => AudioTrack(
    id: (json['id'] ?? '').toString(),
    title: (json['title'] ?? 'Unknown Track').toString(),
    artist: (json['artist'] ?? 'Unknown Artist').toString(),
    coverUrl: json['coverUrl']?.toString(),
    url: json['url']?.toString(),
    localPath: json['localPath']?.toString(),
    durationSec: ((json['durationSec'] ?? 0.0) as num).toDouble(),
    source: (json['source'] ?? 'library').toString(),
  );
}

/// Filter preset definition
class VideoFilterPreset {
  final String id;
  final String name;
  final List<double>? matrix;

  const VideoFilterPreset({required this.id, required this.name, this.matrix});
}

/// Color filter matrices for video filters
class VideoFilterPresets {
  static const VideoFilterPreset normal = VideoFilterPreset(
    id: 'normal',
    name: 'Normal',
    matrix: null,
  );

  static const VideoFilterPreset clarendon = VideoFilterPreset(
    id: 'clarendon',
    name: 'Clarendon',
    matrix: [
      1.2,
      0.0,
      0.0,
      0.0,
      10.0,
      0.0,
      1.2,
      0.0,
      0.0,
      10.0,
      0.0,
      0.0,
      1.4,
      0.0,
      20.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset lark = VideoFilterPreset(
    id: 'lark',
    name: 'Lark',
    matrix: [
      1.1,
      0.0,
      0.0,
      0.0,
      15.0,
      0.0,
      1.2,
      0.0,
      0.0,
      15.0,
      0.0,
      0.0,
      1.3,
      0.0,
      25.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset valencia = VideoFilterPreset(
    id: 'valencia',
    name: 'Valencia',
    matrix: [
      1.3,
      0.1,
      0.0,
      0.0,
      20.0,
      0.1,
      1.1,
      0.0,
      0.0,
      10.0,
      0.0,
      0.0,
      0.9,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset noir = VideoFilterPreset(
    id: 'noir',
    name: 'Noir',
    matrix: [
      0.33,
      0.33,
      0.33,
      0.0,
      0.0,
      0.33,
      0.33,
      0.33,
      0.0,
      0.0,
      0.33,
      0.33,
      0.33,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset sepia = VideoFilterPreset(
    id: 'sepia',
    name: 'Sepia',
    matrix: [
      0.393,
      0.769,
      0.189,
      0.0,
      0.0,
      0.349,
      0.686,
      0.168,
      0.0,
      0.0,
      0.272,
      0.534,
      0.131,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset cyberpunk = VideoFilterPreset(
    id: 'cyberpunk',
    name: 'Cyberpunk',
    matrix: [
      1.4,
      0.0,
      0.2,
      0.0,
      15.0,
      0.0,
      1.1,
      0.3,
      0.0,
      0.0,
      0.4,
      0.0,
      1.6,
      0.0,
      30.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset goldenHour = VideoFilterPreset(
    id: 'golden_hour',
    name: 'Golden',
    matrix: [
      1.4,
      0.2,
      0.0,
      0.0,
      25.0,
      0.1,
      1.2,
      0.0,
      0.0,
      15.0,
      0.0,
      0.0,
      0.8,
      0.0,
      -10.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset oceanic = VideoFilterPreset(
    id: 'oceanic',
    name: 'Oceanic',
    matrix: [
      0.8,
      0.0,
      0.0,
      0.0,
      -10.0,
      0.0,
      1.2,
      0.2,
      0.0,
      10.0,
      0.2,
      0.2,
      1.5,
      0.0,
      30.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset drama = VideoFilterPreset(
    id: 'drama',
    name: 'Drama',
    matrix: [
      1.3,
      0.0,
      0.0,
      0.0,
      -10.0,
      0.0,
      1.3,
      0.0,
      0.0,
      -10.0,
      0.0,
      0.0,
      1.3,
      0.0,
      -10.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset vividWarm = VideoFilterPreset(
    id: 'vivid_warm',
    name: 'Vivid',
    matrix: [
      1.3,
      0.0,
      0.0,
      0.0,
      15.0,
      0.0,
      1.15,
      0.0,
      0.0,
      5.0,
      0.0,
      0.0,
      0.95,
      0.0,
      0.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const VideoFilterPreset vintageFilm = VideoFilterPreset(
    id: 'vintage_film',
    name: 'Vintage',
    matrix: [
      0.9,
      0.1,
      0.1,
      0.0,
      15.0,
      0.1,
      0.8,
      0.1,
      0.0,
      10.0,
      0.1,
      0.1,
      0.7,
      0.0,
      20.0,
      0.0,
      0.0,
      0.0,
      1.0,
      0.0,
    ],
  );

  static const List<VideoFilterPreset> all = [
    normal,
    clarendon,
    lark,
    valencia,
    noir,
    sepia,
    cyberpunk,
    goldenHour,
    oceanic,
    drama,
    vividWarm,
    vintageFilm,
  ];
}

/// Text overlay data on video with Instagram styling
class TextOverlayItem {
  String id;
  String text;
  Offset position; // Normalized coordinates [0.0 - 1.0]
  Color textColor;
  Color bgColor;
  double fontSize;
  double scale;
  double rotation; // Radians for two-finger rotation
  String fontStyle; // 'Classic', 'Neon', 'Strong', 'Typewriter', 'Serif'
  TextAlign alignment;
  int bgMode; // 0: None, 1: Solid Pill, 2: Glass, 3: Outline
  double startTime; // seconds
  double endTime; // seconds

  TextOverlayItem({
    required this.id,
    required this.text,
    required this.position,
    this.textColor = Colors.white,
    this.bgColor = Colors.black,
    this.fontSize = 24,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.fontStyle = 'Classic',
    this.alignment = TextAlign.center,
    this.bgMode = 1,
    this.startTime = 0.0,
    this.endTime = 999.0,
  });

  TextOverlayItem copyWith({
    String? id,
    String? text,
    Offset? position,
    Color? textColor,
    Color? bgColor,
    double? fontSize,
    double? scale,
    double? rotation,
    String? fontStyle,
    TextAlign? alignment,
    int? bgMode,
    double? startTime,
    double? endTime,
  }) {
    return TextOverlayItem(
      id: id ?? this.id,
      text: text ?? this.text,
      position: position ?? this.position,
      textColor: textColor ?? this.textColor,
      bgColor: bgColor ?? this.bgColor,
      fontSize: fontSize ?? this.fontSize,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      fontStyle: fontStyle ?? this.fontStyle,
      alignment: alignment ?? this.alignment,
      bgMode: bgMode ?? this.bgMode,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}

/// Sticker / Emoji layer
class StickerOverlayItem {
  String id;
  String emoji;
  Offset position;
  double scale;
  double rotation; // Radians for two-finger rotation
  double startTime; // seconds
  double endTime; // seconds

  StickerOverlayItem({
    required this.id,
    required this.emoji,
    required this.position,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.startTime = 0.0,
    this.endTime = 999.0,
  });

  StickerOverlayItem copyWith({
    String? id,
    String? emoji,
    Offset? position,
    double? scale,
    double? rotation,
    double? startTime,
    double? endTime,
  }) {
    return StickerOverlayItem(
      id: id ?? this.id,
      emoji: emoji ?? this.emoji,
      position: position ?? this.position,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}

/// Drawing stroke model for Doodle tool
class DrawingStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isEraser;

  DrawingStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isEraser = false,
  });
}

/// GIPHY GIF Sticker model
class GiphyStickerItem {
  String id;
  String url;
  Offset position;
  double scale;
  double rotation;
  double startTime;
  double endTime;

  GiphyStickerItem({
    required this.id,
    required this.url,
    required this.position,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.startTime = 0.0,
    this.endTime = 999.0,
  });
}

class VideoClipItem {
  final String id;
  final String path;
  double duration;
  double trimStart;
  double trimEnd;
  double speed;

  VideoClipItem({
    required this.id,
    required this.path,
    required this.duration,
    this.trimStart = 0.0,
    double? trimEnd,
    this.speed = 1.0,
  }) : trimEnd = trimEnd ?? duration;

  double get effectiveDuration => (trimEnd - trimStart) / speed;

  VideoClipItem copyWith({
    String? id,
    String? path,
    double? duration,
    double? trimStart,
    double? trimEnd,
    double? speed,
  }) {
    return VideoClipItem(
      id: id ?? this.id,
      path: path ?? this.path,
      duration: duration ?? this.duration,
      trimStart: trimStart ?? this.trimStart,
      trimEnd: trimEnd ?? this.trimEnd,
      speed: speed ?? this.speed,
    );
  }
}

/// Result produced after editing
class VideoEditResult {
  final List<VideoClipItem> clips;
  final VideoFilterPreset filter;
  final double filterIntensity; // 0.0 to 1.0
  final double playbackSpeed;
  final bool isMuted;
  final double trimStart; // seconds
  final double trimEnd; // seconds
  final List<TextOverlayItem> textOverlays;
  final List<StickerOverlayItem> stickerOverlays;
  final List<DrawingStroke> drawings;
  final List<GiphyStickerItem> gifStickers;
  final AudioTrack? music;
  final double musicStartOffset; // seconds
  final String? voiceoverPath;
  final double voiceoverVolume;
  final double originalVolume;
  final double musicVolume;
  final int rotationAngle; // 0, 90, 180, 270
  final bool isFlipped;
  final String aspectRatioLabel; // "9:16", "1:1", "4:5", "16:9"
  final double brightness;
  final double contrast;
  final double saturation;
  final double cropZoom; // 1.0 to 3.0
  final Offset cropPan; // pan offset
  final double cropLeft; // 0.0 to 0.45
  final double cropTop; // 0.0 to 0.45
  final double cropRight; // 0.0 to 0.45
  final double cropBottom; // 0.0 to 0.45
  final String cropRatioLabel; // "Free", "9:16", "1:1", "4:5", "16:9"
  final double canvasWidth;
  final double canvasHeight;

  VideoEditResult({
    this.clips = const [],
    required this.filter,
    this.filterIntensity = 1.0,
    required this.playbackSpeed,
    required this.isMuted,
    required this.trimStart,
    required this.trimEnd,
    required this.textOverlays,
    required this.stickerOverlays,
    this.drawings = const [],
    this.gifStickers = const [],
    this.music,
    this.musicStartOffset = 0.0,
    this.voiceoverPath,
    this.voiceoverVolume = 1.0,
    required this.originalVolume,
    required this.musicVolume,
    required this.rotationAngle,
    required this.isFlipped,
    required this.aspectRatioLabel,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    this.cropZoom = 1.0,
    this.cropPan = Offset.zero,
    this.cropLeft = 0.0,
    this.cropTop = 0.0,
    this.cropRight = 0.0,
    this.cropBottom = 0.0,
    this.cropRatioLabel = 'Original',
    this.canvasWidth = 360.0,
    this.canvasHeight = 640.0,
  });
}
