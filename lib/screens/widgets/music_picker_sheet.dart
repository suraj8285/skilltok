// lib/screens/widgets/music_picker_sheet.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/constants/app_colors.dart';
import '../../core/controllers/auth_controller.dart';
import '../../core/services/music_repository.dart';
import '../../model/video_editor_models.dart';

class MusicPickerSheet extends StatefulWidget {
  const MusicPickerSheet({super.key});

  static Future<AudioTrack?> show(BuildContext context) async {
    return await showModalBottomSheet<AudioTrack>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const MusicPickerSheet(),
    );
  }

  @override
  State<MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends State<MusicPickerSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final MusicRepository _musicRepo = MusicRepository();
  final AudioPlayer _previewPlayer = AudioPlayer();

  // State
  final List<AudioTrack> _forYouTracks = [];
  final List<AudioTrack> _trendingTracks = [];

  bool _isLoadingForYou = false;
  bool _isLoadingTrending = false;
  bool _hasMoreForYou = true;
  bool _hasMoreTrending = true;
  int _forYouPage = 0;
  int _trendingPage = 0;
  final int _pageSize = 20;

  String _searchQuery = '';
  Timer? _debounce;

  String? _previewingTrackId;
  String _token = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 0);
    _fetchTokenAndInitialData();
  }

  Future<void> _fetchTokenAndInitialData() async {
    try {
      final authController = Get.find<AuthController>();
      _token = authController.token.value;
    } catch (_) {}

    _loadForYou(refresh: true);
    _loadTrending(refresh: true);
  }

  Future<void> _loadForYou({bool refresh = false}) async {
    if (_isLoadingForYou) return;
    if (refresh) {
      _forYouPage = 0;
      _hasMoreForYou = true;
      _forYouTracks.clear();
    }
    if (!_hasMoreForYou) return;

    setState(() => _isLoadingForYou = true);
    try {
      final tracks = await _musicRepo.getMusic(
        query: _searchQuery,
        page: _forYouPage,
        size: _pageSize,
        token: _token,
      );
      setState(() {
        final existingIds = _forYouTracks.map((t) => t.id).toSet();
        final uniqueNewTracks = tracks
            .where((t) => !existingIds.contains(t.id))
            .toList();
        if (uniqueNewTracks.isEmpty) {
          _hasMoreForYou = false;
        } else {
          _forYouTracks.addAll(uniqueNewTracks);
          _forYouPage++;
        }
      });
    } catch (e) {
      debugPrint('Error loading For You tracks: $e');
    } finally {
      if (mounted) setState(() => _isLoadingForYou = false);
    }
  }

  Future<void> _loadTrending({bool refresh = false}) async {
    if (_isLoadingTrending) return;
    if (refresh) {
      _trendingPage = 0;
      _hasMoreTrending = true;
      _trendingTracks.clear();
    }
    if (!_hasMoreTrending) return;

    setState(() => _isLoadingTrending = true);
    try {
      final tracks = await _musicRepo.getTrendingMusic(
        page: _trendingPage,
        size: _pageSize,
        token: _token,
      );
      setState(() {
        final existingIds = _trendingTracks.map((t) => t.id).toSet();
        final uniqueNewTracks = tracks
            .where((t) => !existingIds.contains(t.id))
            .toList();
        if (uniqueNewTracks.isEmpty) {
          _hasMoreTrending = false;
        } else {
          _trendingTracks.addAll(uniqueNewTracks);
          _trendingPage++;
        }
      });
    } catch (e) {
      debugPrint('Error loading trending tracks: $e');
    } finally {
      if (mounted) setState(() => _isLoadingTrending = false);
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() {
        _searchQuery = query;
      });
      await _loadForYou(refresh: true);
    });
  }

  Future<void> _togglePreview(AudioTrack track) async {
    try {
      if (_previewingTrackId == track.id) {
        await _previewPlayer.stop();
        setState(() => _previewingTrackId = null);
        return;
      }

      final url = track.url ?? track.localPath;
      if (url == null || url.isEmpty) return;

      await _previewPlayer.stop();
      await _previewPlayer.setUrl(url);
      await _previewPlayer.play();

      setState(() => _previewingTrackId = track.id);

      // Stop after 30 seconds preview limit
      Future.delayed(const Duration(seconds: 30), () {
        if (_previewingTrackId == track.id && mounted) {
          _previewPlayer.stop();
          setState(() => _previewingTrackId = null);
        }
      });
    } catch (e) {
      debugPrint('Audio preview error: $e');
    }
  }

  Future<void> _pickDeviceAudio() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final filePath = result.files.single.path!;
        final fileName = result.files.single.name;

        final tempPlayer = AudioPlayer();
        final duration = await tempPlayer.setFilePath(filePath);
        await tempPlayer.dispose();

        final durationSec = duration != null
            ? duration.inMilliseconds / 1000.0
            : 0.0;

        final deviceTrack = AudioTrack(
          id: 'device_${DateTime.now().millisecondsSinceEpoch}',
          title: fileName.split('.').first,
          artist: 'My Device Audio',
          localPath: filePath,
          durationSec: durationSec,
          source: 'device',
        );

        await _previewPlayer.stop();
        if (mounted) Navigator.pop(context, deviceTrack);
      }
    } catch (e) {
      debugPrint('Device audio pick error: $e');
      Get.snackbar(
        'Error',
        'Could not load device audio file',
        backgroundColor: Colors.redAccent,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _selectTrack(AudioTrack track) async {
    await _previewPlayer.stop();
    if (track.source == 'library' && track.id.isNotEmpty) {
      _musicRepo.useMusic(track.id, _token);
    }
    if (mounted) Navigator.pop(context, track);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _previewPlayer.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final sheetHeight = mediaQuery.size.height * 0.88;

    return Container(
      height: sheetHeight,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white30,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Select Music',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search music or artists...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Colors.white38,
                ),
                filled: true,
                fillColor: AppColors.surfaceHi,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 0,
                  horizontal: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TabBar(
            controller: _tabController,
            labelColor: AppColors.accent,
            unselectedLabelColor: Colors.white60,
            indicatorColor: AppColors.accent,
            indicatorSize: TabBarIndicatorSize.label,
            tabs: const [
              Tab(text: 'For You'),
              Tab(text: 'Trending'),
              Tab(text: 'My Device'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTrackList(
                  tracks: _forYouTracks,
                  isLoading: _isLoadingForYou,
                  onRefresh: () => _loadForYou(refresh: true),
                  onLoadMore: _loadForYou,
                  emptyText: 'No music tracks found',
                ),
                _buildTrackList(
                  tracks: _trendingTracks,
                  isLoading: _isLoadingTrending,
                  onRefresh: () => _loadTrending(refresh: true),
                  onLoadMore: _loadTrending,
                  emptyText: 'No trending tracks available',
                ),
                _buildDeviceTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackList({
    required List<AudioTrack> tracks,
    required bool isLoading,
    required Future<void> Function() onRefresh,
    required Future<void> Function() onLoadMore,
    required String emptyText,
  }) {
    if (tracks.isEmpty && isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      );
    }

    if (tracks.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent,
      backgroundColor: AppColors.surface,
      onRefresh: onRefresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (scrollInfo) {
          if (!isLoading &&
              scrollInfo.metrics.pixels >=
                  scrollInfo.metrics.maxScrollExtent - 200) {
            onLoadMore();
          }
          return false;
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: tracks.length + 1,
          itemBuilder: (_, index) {
            if (index == tracks.length) {
              if (isLoading) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accent,
                      strokeWidth: 2,
                    ),
                  ),
                );
              }
              return const SizedBox(height: 20);
            }

            final track = tracks[index];
            final isPreviewing = _previewingTrackId == track.id;

            return ListTile(
              leading: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.white12,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: track.coverUrl != null && track.coverUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: track.coverUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) =>
                                Container(color: Colors.white24),
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.music_note_rounded,
                              color: Colors.white54,
                            ),
                          )
                        : const Icon(
                            Icons.music_note_rounded,
                            color: Colors.white54,
                          ),
                  ),
                  GestureDetector(
                    onTap: () => _togglePreview(track),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isPreviewing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              title: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                '${track.artist} • ${_formatDuration(track.durationSec)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 0,
                  ),
                  minimumSize: const Size(64, 32),
                ),
                onPressed: () => _selectTrack(track),
                child: const Text(
                  'Use',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDeviceTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.audio_file_rounded,
              size: 64,
              color: AppColors.accent,
            ),
            const SizedBox(height: 16),
            const Text(
              'Import Audio from Device',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select MP3, M4A, AAC, or WAV files from your phone storage to use as background music.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text(
                'Browse Audio Files',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: _pickDeviceAudio,
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(double seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = ((seconds % 60).toInt()).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
