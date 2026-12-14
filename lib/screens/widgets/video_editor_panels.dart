// lib/screens/widgets/video_editor_panels.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/constants/app_colors.dart';
import '../../model/video_editor_models.dart';

class VideoFilterPresetPanel extends StatelessWidget {
  final VideoFilterPreset selectedFilter;
  final double filterIntensity;
  final List<Uint8List> timelineThumbnails;
  final ValueChanged<VideoFilterPreset> onFilterSelected;
  final ValueChanged<double> onIntensityChanged;

  const VideoFilterPresetPanel({
    super.key,
    required this.selectedFilter,
    required this.filterIntensity,
    required this.timelineThumbnails,
    required this.onFilterSelected,
    required this.onIntensityChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (selectedFilter.id != 'normal')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
            child: Row(
              children: [
                const Text(
                  'Intensity',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: filterIntensity,
                    min: 0.0,
                    max: 1.0,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: onIntensityChanged,
                  ),
                ),
                Text(
                  '${(filterIntensity * 100).toInt()}%',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 2),
        Expanded(
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: VideoFilterPresets.all.length,
            itemBuilder: (_, index) {
              final filter = VideoFilterPresets.all[index];
              final isSel = selectedFilter.id == filter.id;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onFilterSelected(filter);
                },
                child: Container(
                  width: 68,
                  margin: const EdgeInsets.only(right: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSel ? AppColors.accent : Colors.white30,
                            width: isSel ? 3.0 : 1.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: timelineThumbnails.isNotEmpty
                            ? ColorFiltered(
                                colorFilter: filter.matrix != null
                                    ? ColorFilter.matrix(filter.matrix!)
                                    : const ColorFilter.matrix([
                                        1,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        1,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        1,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        1,
                                        0,
                                      ]),
                                child: Image.memory(
                                  timelineThumbnails.first,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.grey.shade800,
                                    child: const Icon(
                                      Icons.movie_rounded,
                                      color: Colors.white38,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.purpleAccent,
                                      Colors.pinkAccent,
                                      Colors.orangeAccent,
                                    ],
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        filter.name,
                        style: TextStyle(
                          color: isSel ? AppColors.accent : Colors.white70,
                          fontSize: 10,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class VideoEditorAdjustPanel extends StatelessWidget {
  final double brightness;
  final double contrast;
  final double saturation;
  final ValueChanged<double> onBrightnessChanged;
  final ValueChanged<double> onContrastChanged;
  final ValueChanged<double> onSaturationChanged;

  const VideoEditorAdjustPanel({
    super.key,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.onBrightnessChanged,
    required this.onContrastChanged,
    required this.onSaturationChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 75,
                child: Text(
                  'Brightness',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: Slider(
                    value: brightness,
                    min: -0.4,
                    max: 0.4,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: onBrightnessChanged,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const SizedBox(
                width: 75,
                child: Text(
                  'Contrast',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: Slider(
                    value: contrast,
                    min: 0.6,
                    max: 1.4,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: onContrastChanged,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const SizedBox(
                width: 75,
                child: Text(
                  'Saturation',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: Slider(
                    value: saturation,
                    min: 0.0,
                    max: 2.0,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: onSaturationChanged,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class VideoEditorSpeedPanel extends StatelessWidget {
  final double playbackSpeed;
  final List<double> speedOptions;
  final ValueChanged<double> onSpeedSelected;

  const VideoEditorSpeedPanel({
    super.key,
    required this.playbackSpeed,
    required this.speedOptions,
    required this.onSpeedSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: speedOptions.map((speed) {
            final isSel = playbackSpeed == speed;
            return GestureDetector(
              onTap: () => onSpeedSelected(speed),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSel ? AppColors.accent : Colors.white12,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${speed}x',
                  style: TextStyle(
                    color: isSel ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class VideoEditorTrimPanel extends StatelessWidget {
  final double trimStart;
  final double trimEnd;
  final double totalDuration;
  final List<Uint8List> timelineThumbnails;
  final Function(double, double) onTrimChanged;

  const VideoEditorTrimPanel({
    super.key,
    required this.trimStart,
    required this.trimEnd,
    required this.totalDuration,
    required this.timelineThumbnails,
    required this.onTrimChanged,
  });

  @override
  Widget build(BuildContext context) {
    final dur = totalDuration > 0 ? totalDuration : 1.0;
    final trimmedDur = trimEnd - trimStart;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Trim: ${trimStart.toStringAsFixed(1)}s - ${trimEnd.toStringAsFixed(1)}s',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.yellowAccent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.yellowAccent, width: 1),
                ),
                child: Text(
                  '${trimmedDur.toStringAsFixed(1)}s / ${dur.toStringAsFixed(1)}s (min 1s)',
                  style: const TextStyle(
                    color: Colors.yellowAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final startRatio = (trimStart / dur).clamp(0.0, 1.0);
              final endRatio = (trimEnd / dur).clamp(0.0, 1.0);
              final leftPx = startRatio * maxWidth;
              final rightPx = endRatio * maxWidth;

              return SizedBox(
                height: 46,
                child: Stack(
                  children: [
                    Container(
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey.shade900,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: timelineThumbnails.isNotEmpty
                          ? Row(
                              children: timelineThumbnails.map((img) {
                                return Expanded(
                                  child: Image.memory(
                                    img,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.grey.shade800,
                                      child: const Icon(
                                        Icons.movie_rounded,
                                        color: Colors.white38,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            )
                          : const Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      left: 0,
                      width: leftPx,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.7),
                      ),
                    ),
                    Positioned(
                      left: rightPx,
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.7),
                      ),
                    ),
                    Positioned(
                      left: leftPx,
                      width: (rightPx - leftPx).clamp(10.0, maxWidth),
                      top: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFFFFD700),
                            width: 2.5,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 10,
                              color: const Color(0xFFFFD700),
                            ),
                            Container(
                              width: 10,
                              color: const Color(0xFFFFD700),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragUpdate: (details) {
                        final localX = details.localPosition.dx.clamp(
                          0.0,
                          maxWidth,
                        );
                        final newTime = (localX / maxWidth) * dur;

                        final distToStart = (newTime - trimStart).abs();
                        final distToEnd = (newTime - trimEnd).abs();

                        if (distToStart < distToEnd) {
                          final maxStart = trimEnd - 1.0;
                          final validStart = newTime.clamp(
                            0.0,
                            maxStart >= 0 ? maxStart : 0.0,
                          );
                          onTrimChanged(validStart, trimEnd);
                        } else {
                          final minEnd = trimStart + 1.0;
                          final validEnd = newTime.clamp(
                            minEnd <= dur ? minEnd : dur,
                            dur,
                          );
                          onTrimChanged(trimStart, validEnd);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class VideoEditorStickersPanel extends StatelessWidget {
  final List<String> emojisList;
  final ValueChanged<String> onStickerSelected;

  const VideoEditorStickersPanel({
    super.key,
    required this.emojisList,
    required this.onStickerSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        height: 52,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: emojisList.length,
          itemBuilder: (_, index) {
            final emoji = emojisList[index];
            return GestureDetector(
              onTap: () => onStickerSelected(emoji),
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHi,
                  shape: BoxShape.circle,
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
            );
          },
        ),
      ),
    );
  }
}

class VideoEditorAudioPanel extends StatelessWidget {
  final AudioTrack? selectedMusic;
  final bool isMuted;
  final double originalVolume;
  final double musicVolume;
  final double musicStartOffset;
  final Function(AudioTrack?) onMusicChanged;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onOriginalVolumeChanged;
  final ValueChanged<double> onMusicVolumeChanged;
  final ValueChanged<double> onMusicStartOffsetChanged;
  final VoidCallback onOpenPicker;

  // Voiceover fields
  final String? voiceoverPath;
  final double voiceoverVolume;
  final bool isRecordingVoiceover;
  final int recordingDurationSec;
  final VoidCallback? onStartRecording;
  final VoidCallback? onStopRecording;
  final VoidCallback? onDeleteVoiceover;
  final ValueChanged<double>? onVoiceoverVolumeChanged;

  const VideoEditorAudioPanel({
    super.key,
    required this.selectedMusic,
    required this.isMuted,
    required this.originalVolume,
    required this.musicVolume,
    required this.musicStartOffset,
    required this.onMusicChanged,
    required this.onToggleMute,
    required this.onOriginalVolumeChanged,
    required this.onMusicVolumeChanged,
    required this.onMusicStartOffsetChanged,
    required this.onOpenPicker,
    this.voiceoverPath,
    this.voiceoverVolume = 1.0,
    this.isRecordingVoiceover = false,
    this.recordingDurationSec = 0,
    this.onStartRecording,
    this.onStopRecording,
    this.onDeleteVoiceover,
    this.onVoiceoverVolumeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveOrigVol = isMuted ? 0.0 : originalVolume;
    final int origPercent = (effectiveOrigVol * 100).round();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── 1. Original Video Sound Card ──
          _buildAudioCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: (isMuted || effectiveOrigVol == 0)
                                ? Colors.redAccent.withValues(alpha: 0.15)
                                : AppColors.accent.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isMuted || effectiveOrigVol == 0
                                ? Icons.volume_off_rounded
                                : Icons.graphic_eq_rounded,
                            color: isMuted || effectiveOrigVol == 0
                                ? Colors.redAccent
                                : AppColors.accent,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Original Sound',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      onTap: onToggleMute,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (isMuted || effectiveOrigVol == 0)
                              ? Colors.redAccent.withValues(alpha: 0.2)
                              : AppColors.accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: (isMuted || effectiveOrigVol == 0)
                                ? Colors.redAccent
                                : AppColors.accent,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isMuted || effectiveOrigVol == 0
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: isMuted || effectiveOrigVol == 0
                                  ? Colors.redAccent
                                  : AppColors.accent,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isMuted || effectiveOrigVol == 0
                                  ? 'MUTED'
                                  : '$origPercent%',
                              style: TextStyle(
                                color: isMuted || effectiveOrigVol == 0
                                    ? Colors.redAccent
                                    : AppColors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Volume Slider
                Row(
                  children: [
                    const Text(
                      '0%',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 7,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                        ),
                        child: Slider(
                          value: effectiveOrigVol.clamp(0.0, 1.5),
                          min: 0.0,
                          max: 1.5,
                          activeColor: isMuted
                              ? Colors.redAccent
                              : AppColors.accent,
                          inactiveColor: Colors.white12,
                          onChanged: (v) => onOriginalVolumeChanged(v),
                        ),
                      ),
                    ),
                    const Text(
                      '150%',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Preset Chips Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildCapCutPreset('Mute', 0.0, effectiveOrigVol, isMuted),
                    _buildCapCutPreset('30%', 0.3, effectiveOrigVol, isMuted),
                    _buildCapCutPreset('70%', 0.7, effectiveOrigVol, isMuted),
                    _buildCapCutPreset('100%', 1.0, effectiveOrigVol, isMuted),
                    _buildCapCutPreset('150%', 1.5, effectiveOrigVol, isMuted),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── 2. Voice Over Recording Card ──
          _buildAudioCard(
            borderColor: isRecordingVoiceover ? Colors.redAccent : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isRecordingVoiceover
                                ? Colors.redAccent.withValues(alpha: 0.2)
                                : AppColors.accent.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.mic_rounded,
                            color: isRecordingVoiceover
                                ? Colors.redAccent
                                : AppColors.accent,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Voice Over',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                    if (voiceoverPath != null && !isRecordingVoiceover)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${(voiceoverVolume * 100).round()}%',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                if (isRecordingVoiceover) ...[
                  // Recording Active State
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Recording... ${recordingDurationSec}s',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            minimumSize: Size.zero,
                          ),
                          icon: const Icon(Icons.stop_rounded, size: 14),
                          label: const Text(
                            'STOP',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onPressed: onStopRecording,
                        ),
                      ],
                    ),
                  ),
                ] else if (voiceoverPath != null) ...[
                  // Recorded Voiceover State
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                    ),
                    child: Slider(
                      value: voiceoverVolume.clamp(0.0, 1.5),
                      min: 0.0,
                      max: 1.5,
                      activeColor: AppColors.accent,
                      inactiveColor: Colors.white12,
                      onChanged: onVoiceoverVolumeChanged,
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Colors.greenAccent,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Voiceover Added',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onStartRecording,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.mic_rounded,
                                color: AppColors.accent,
                                size: 13,
                              ),
                              SizedBox(width: 2),
                              Text(
                                'Re-record',
                                style: TextStyle(
                                  color: AppColors.accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: onDeleteVoiceover,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                                size: 13,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Remove',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // Ready to Record (CapCut style big record bar)
                  Center(
                    child: InkWell(
                      onTap: onStartRecording,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.accent.withValues(alpha: 0.25),
                              AppColors.accent.withValues(alpha: 0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.mic_rounded,
                              color: AppColors.accent,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Record Voice Over',
                              style: TextStyle(
                                color: AppColors.accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── 3. Background Music Card ──
          _buildAudioCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.music_note_rounded,
                            color: AppColors.accent,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Background Music',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                    if (selectedMusic != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${(musicVolume * 100).round()}%',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                if (selectedMusic != null) ...[
                  // Music Volume Slider
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                    ),
                    child: Slider(
                      value: musicVolume.clamp(0.0, 1.0),
                      min: 0.0,
                      max: 1.0,
                      activeColor: AppColors.accent,
                      inactiveColor: Colors.white12,
                      onChanged: onMusicVolumeChanged,
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Track Info Tile
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: AppColors.accent.withValues(alpha: 0.2),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child:
                              selectedMusic!.coverUrl != null &&
                                  selectedMusic!.coverUrl!.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: selectedMusic!.coverUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => const Icon(
                                    Icons.music_note_rounded,
                                    color: AppColors.accent,
                                    size: 20,
                                  ),
                                )
                              : const Icon(
                                  Icons.music_note_rounded,
                                  color: AppColors.accent,
                                  size: 20,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedMusic!.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                selectedMusic!.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: onOpenPicker,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.swap_horiz_rounded,
                                  color: AppColors.accent,
                                  size: 14,
                                ),
                                SizedBox(width: 2),
                                Text(
                                  'Change',
                                  style: TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          onTap: () => onMusicChanged(null),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.redAccent,
                                  size: 14,
                                ),
                                SizedBox(width: 2),
                                Text(
                                  'Remove',
                                  style: TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Start Offset Slider
                  Row(
                    children: [
                      const Text(
                        'Start Offset',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                          ),
                          child: Slider(
                            value: musicStartOffset,
                            min: 0.0,
                            max: selectedMusic!.durationSec > 1.0
                                ? selectedMusic!.durationSec - 1.0
                                : 0.0,
                            activeColor: AppColors.accent,
                            inactiveColor: Colors.white12,
                            onChanged: onMusicStartOffsetChanged,
                          ),
                        ),
                      ),
                      Text(
                        '${musicStartOffset.toStringAsFixed(1)}s',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  // Add Music Button
                  Center(
                    child: InkWell(
                      onTap: onOpenPicker,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.add_rounded,
                              color: Colors.black,
                              size: 18,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Add Music Track',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildAudioCard({required Widget child, Color? borderColor}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1C28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildCapCutPreset(
    String label,
    double value,
    double currentVal,
    bool muted,
  ) {
    final bool isSelected =
        !muted && (currentVal - value).abs() < 0.05 || (muted && value == 0.0);
    return InkWell(
      onTap: () {
        if (value == 0.0) {
          if (!muted) onToggleMute();
        } else {
          onOriginalVolumeChanged(value);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.accent.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.accent : Colors.white12,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppColors.accent : Colors.white60,
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class VideoEditorRatioTransformPanel extends StatelessWidget {
  final String aspectRatioLabel;
  final bool isFlipped;
  final ValueChanged<String> onRatioSelected;
  final VoidCallback onRotate;
  final VoidCallback onFlip;

  const VideoEditorRatioTransformPanel({
    super.key,
    required this.aspectRatioLabel,
    required this.isFlipped,
    required this.onRatioSelected,
    required this.onRotate,
    required this.onFlip,
  });

  @override
  Widget build(BuildContext context) {
    final ratios = ["9:16", "1:1", "4:5", "16:9"];
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ...ratios.map((r) {
              final isSel = aspectRatioLabel == r;
              return GestureDetector(
                onTap: () => onRatioSelected(r),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.accent : Colors.white12,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    r,
                    style: TextStyle(
                      color: isSel ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(width: 16),
            IconButton(
              icon: const Icon(
                Icons.rotate_90_degrees_ccw_rounded,
                color: Colors.white,
                size: 22,
              ),
              onPressed: onRotate,
              tooltip: 'Rotate',
            ),
            IconButton(
              icon: Icon(
                Icons.flip_rounded,
                color: isFlipped ? AppColors.accent : Colors.white,
                size: 22,
              ),
              onPressed: onFlip,
              tooltip: 'Flip',
            ),
          ],
        ),
      ),
    );
  }
}

class VideoEditorCropPanel extends StatelessWidget {
  final String cropRatioLabel;
  final ValueChanged<String> onRatioSelected;
  final VoidCallback onReset;

  const VideoEditorCropPanel({
    super.key,
    required this.cropRatioLabel,
    required this.onRatioSelected,
    required this.onReset,
    double cropLeft = 0.0,
    double cropTop = 0.0,
    double cropRight = 0.0,
    double cropBottom = 0.0,
    ValueChanged<double>? onCropLeftChanged,
    ValueChanged<double>? onCropTopChanged,
    ValueChanged<double>? onCropRightChanged,
    ValueChanged<double>? onCropBottomChanged,
    double? cropZoom,
    ValueChanged<double>? onZoomChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ratios = ["Original", "9:16", "1:1", "4:5", "16:9"];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Reset Button Chip
          GestureDetector(
            onTap: onReset,
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.accent, width: 1.0),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    color: AppColors.accent,
                    size: 14,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Reset',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Aspect Ratio Presets
          ...ratios.map((r) {
            final isSel = cropRatioLabel == r;
            return GestureDetector(
              onTap: () => onRatioSelected(r),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSel ? AppColors.accent : Colors.white12,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  r,
                  style: TextStyle(
                    color: isSel ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class VideoEditorOverlayTimingPanel extends StatefulWidget {
  final List<TextOverlayItem> textOverlays;
  final List<StickerOverlayItem> stickerOverlays;
  final double totalDuration;
  final ValueChanged<List<TextOverlayItem>> onTextOverlaysChanged;
  final ValueChanged<List<StickerOverlayItem>> onStickerOverlaysChanged;

  const VideoEditorOverlayTimingPanel({
    super.key,
    required this.textOverlays,
    required this.stickerOverlays,
    required this.totalDuration,
    required this.onTextOverlaysChanged,
    required this.onStickerOverlaysChanged,
  });

  @override
  State<VideoEditorOverlayTimingPanel> createState() =>
      _VideoEditorOverlayTimingPanelState();
}

class _VideoEditorOverlayTimingPanelState
    extends State<VideoEditorOverlayTimingPanel> {
  int _selectedTabIndex = 0; // 0: Text, 1: Stickers

  @override
  Widget build(BuildContext context) {
    final maxDur = widget.totalDuration > 0 ? widget.totalDuration : 10.0;

    return Column(
      children: [
        // Tab Selector
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () => setState(() => _selectedTabIndex = 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 0
                      ? AppColors.accent
                      : Colors.white12,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'Text Timing (${widget.textOverlays.length})',
                  style: TextStyle(
                    color: _selectedTabIndex == 0 ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => setState(() => _selectedTabIndex = 1),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 1
                      ? AppColors.accent
                      : Colors.white12,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'Sticker Timing (${widget.stickerOverlays.length})',
                  style: TextStyle(
                    color: _selectedTabIndex == 1 ? Colors.black : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _selectedTabIndex == 0
              ? _buildTextTimingList(maxDur)
              : _buildStickerTimingList(maxDur),
        ),
      ],
    );
  }

  Widget _buildTextTimingList(double maxDur) {
    if (widget.textOverlays.isEmpty) {
      return const Center(
        child: Text(
          'No text overlays added yet',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: widget.textOverlays.length,
      itemBuilder: (context, index) {
        final item = widget.textOverlays[index];
        final start = item.startTime.clamp(0.0, maxDur);
        final end = (item.endTime > maxDur ? maxDur : item.endTime).clamp(
          start + 0.5,
          maxDur,
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.title_rounded,
                    color: AppColors.accent,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    '${start.toStringAsFixed(1)}s - ${end.toStringAsFixed(1)}s',
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 28,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 12,
                    ),
                  ),
                  child: RangeSlider(
                    values: RangeValues(start, end),
                    min: 0.0,
                    max: maxDur,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: (RangeValues values) {
                      final updatedList = List<TextOverlayItem>.from(
                        widget.textOverlays,
                      );
                      updatedList[index] = item.copyWith(
                        startTime: values.start,
                        endTime: values.end,
                      );
                      widget.onTextOverlaysChanged(updatedList);
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStickerTimingList(double maxDur) {
    if (widget.stickerOverlays.isEmpty) {
      return const Center(
        child: Text(
          'No sticker overlays added yet',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: widget.stickerOverlays.length,
      itemBuilder: (context, index) {
        final item = widget.stickerOverlays[index];
        final start = item.startTime.clamp(0.0, maxDur);
        final end = (item.endTime > maxDur ? maxDur : item.endTime).clamp(
          start + 0.5,
          maxDur,
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(item.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Sticker / Emoji',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    '${start.toStringAsFixed(1)}s - ${end.toStringAsFixed(1)}s',
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 28,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 12,
                    ),
                  ),
                  child: RangeSlider(
                    values: RangeValues(start, end),
                    min: 0.0,
                    max: maxDur,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: (RangeValues values) {
                      final updatedList = List<StickerOverlayItem>.from(
                        widget.stickerOverlays,
                      );
                      updatedList[index] = item.copyWith(
                        startTime: values.start,
                        endTime: values.end,
                      );
                      widget.onStickerOverlaysChanged(updatedList);
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Drawing / Doodle Tool Panel
class VideoEditorDrawingPanel extends StatelessWidget {
  final Color selectedColor;
  final double strokeWidth;
  final bool isEraser;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onStrokeWidthChanged;
  final ValueChanged<bool> onEraserToggled;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  const VideoEditorDrawingPanel({
    super.key,
    required this.selectedColor,
    required this.strokeWidth,
    required this.isEraser,
    required this.onColorChanged,
    required this.onStrokeWidthChanged,
    required this.onEraserToggled,
    required this.onUndo,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = [
      Colors.white,
      Colors.black,
      Colors.redAccent,
      Colors.yellowAccent,
      Colors.greenAccent,
      Colors.blueAccent,
      Colors.purpleAccent,
      Colors.pinkAccent,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Eraser Toggle
              InkWell(
                onTap: () => onEraserToggled(!isEraser),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isEraser ? AppColors.accent : Colors.white12,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cleaning_services_rounded,
                        size: 16,
                        color: isEraser ? Colors.black : Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Eraser',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isEraser ? Colors.black : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Undo
              IconButton(
                icon: const Icon(
                  Icons.undo_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                onPressed: onUndo,
                tooltip: 'Undo',
              ),
              // Clear All
              IconButton(
                icon: const Icon(
                  Icons.delete_sweep_rounded,
                  color: Colors.redAccent,
                  size: 20,
                ),
                onPressed: onClear,
                tooltip: 'Clear All',
              ),
              const Spacer(),
              // Stroke Width
              Text(
                '${strokeWidth.toInt()}px',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(
                width: 100,
                child: Slider(
                  value: strokeWidth,
                  min: 2.0,
                  max: 20.0,
                  activeColor: AppColors.accent,
                  inactiveColor: Colors.white24,
                  onChanged: onStrokeWidthChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Colors row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: colors.map((c) {
                final isSel = !isEraser && selectedColor == c;
                return GestureDetector(
                  onTap: () {
                    if (isEraser) onEraserToggled(false);
                    onColorChanged(c);
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSel ? AppColors.accent : Colors.white54,
                        width: isSel ? 3 : 1.5,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

/// GIPHY GIF Sticker Panel
class VideoEditorGiphyPanel extends StatelessWidget {
  final ValueChanged<String> onGifSelected;

  const VideoEditorGiphyPanel({super.key, required this.onGifSelected});

  @override
  Widget build(BuildContext context) {
    // Curated trending GIF stickers for reels/stories
    final sampleGifs = [
      'https://media2.giphy.com/media/v1.Y2lkPTc5MGI3NjExM3Zyd2JvMjNuNW5jcG9xZ3k3eHRzYXd2OW12aDRpdHRub3c3OHg0NSZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/3o7TKSjRrfIPjeiOkM/giphy.gif',
      'https://media0.giphy.com/media/v1.Y2lkPTc5MGI3NjExOHp1NHpsOW94aHZ0bmtrbXl6MXdjdjVvNnNsc3B6d2F0MmR3aDVnMiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/l0HlRnAWXxn0MhOBK/giphy.gif',
      'https://media3.giphy.com/media/v1.Y2lkPTc5MGI3NjExMXphNGc2MmV2ZXh4bmdsZXh6a3p2bXVvMWJ1YXo2bWh1aTVkY3J6eiZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw5/3oEjI6SIIHBdRxXI40/giphy.gif',
      'https://media4.giphy.com/media/v1.Y2lkPTc5MGI3NjExZ29sY3ptb254aWpsaW9ndWR4cnB2dG84aG9jZ2k3Zm5wbmt3cXFhNyZlcD12MV9pbnRlcm5hbF9naWZfYnlfaWQmY3Q9Zw/3o7TKMtUWSWDVKrxPa/giphy.gif',
    ];

    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Trending GIF Stickers',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: sampleGifs.length,
            itemBuilder: (_, index) {
              final url = sampleGifs[index];
              return GestureDetector(
                onTap: () => onGifSelected(url),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white10,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => const Center(
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) =>
                        const Icon(Icons.gif_rounded, color: Colors.white54),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Visual Effects Panel (Glitch, VHS, Blur, B&W)
class VideoEditorEffectsPanel extends StatelessWidget {
  final String selectedEffect;
  final double effectIntensity;
  final ValueChanged<String> onEffectSelected;
  final ValueChanged<double> onIntensityChanged;

  const VideoEditorEffectsPanel({
    super.key,
    required this.selectedEffect,
    required this.effectIntensity,
    required this.onEffectSelected,
    required this.onIntensityChanged,
  });

  @override
  Widget build(BuildContext context) {
    final effects = ['None', 'Glitch', 'VHS', 'Blur', 'B&W', 'Vintage'];

    return Column(
      children: [
        if (selectedEffect != 'None')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
            child: Row(
              children: [
                const Text(
                  'Effect Intensity',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: effectIntensity,
                    min: 0.0,
                    max: 1.0,
                    activeColor: AppColors.accent,
                    inactiveColor: Colors.white24,
                    onChanged: onIntensityChanged,
                  ),
                ),
                Text(
                  '${(effectIntensity * 100).toInt()}%',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 2),
        Expanded(
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: effects.length,
            itemBuilder: (_, index) {
              final fx = effects[index];
              final isSel = selectedEffect == fx;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onEffectSelected(fx);
                },
                child: Container(
                  width: 72,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: isSel
                        ? AppColors.accent.withValues(alpha: 0.2)
                        : Colors.white10,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSel ? AppColors.accent : Colors.white24,
                      width: isSel ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      fx,
                      style: TextStyle(
                        color: isSel ? AppColors.accent : Colors.white,
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
