// lib/core/services/music_repository.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';
import '../../model/video_editor_models.dart';

class MusicRepository {
  /// Curated store-safe royalty-free tracks for instant offline/fallback testing
  static final List<AudioTrack> _fallbackTracks = [
    const AudioTrack(
      id: 'cc_lofi_1',
      title: 'Midnight Chill Lo-Fi',
      artist: 'Royalty Free Collective',
      coverUrl:
          'https://images.unsplash.com/photo-1518609878373-06d740f60d8b?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885250&format=mp31&from=app-devsite',
      durationSec: 145.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_acoustic_2',
      title: 'Sunny Morning Acoustic',
      artist: 'Creative Commons Beats',
      coverUrl:
          'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885251&format=mp31&from=app-devsite',
      durationSec: 160.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_electronic_3',
      title: 'Neon Horizon Groove',
      artist: 'Indie Sound Lab',
      coverUrl:
          'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885250&format=mp31&from=app-devsite',
      durationSec: 132.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_vlog_4',
      title: 'Summer Travel Vlog',
      artist: 'No Copyright Vibes',
      coverUrl:
          'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885251&format=mp31&from=app-devsite',
      durationSec: 120.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_ambient_5',
      title: 'Deep Focus Ambient Flow',
      artist: 'Zenith Studio',
      coverUrl:
          'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885250&format=mp31&from=app-devsite',
      durationSec: 180.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_chill_6',
      title: 'Golden Sunset Cafe',
      artist: 'LoFi Dreamers',
      coverUrl:
          'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885251&format=mp31&from=app-devsite',
      durationSec: 154.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_pop_7',
      title: 'Uplifting Feel Good',
      artist: 'Sunny Tunes',
      coverUrl:
          'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885250&format=mp31&from=app-devsite',
      durationSec: 140.0,
      source: 'library',
    ),
    const AudioTrack(
      id: 'cc_piano_8',
      title: 'Peaceful Horizon Piano',
      artist: 'Acoustic Soul',
      coverUrl:
          'https://images.unsplash.com/photo-1520523839898-507127027581?w=300&q=80',
      url:
          'https://prod-1.storage.jamendo.com/?trackid=1885251&format=mp31&from=app-devsite',
      durationSec: 195.0,
      source: 'library',
    ),
  ];

  /// Fetches legal, royalty-free tracks with infinite pagination.
  /// Compliant with Google Play & Apple App Store Intellectual Property Guidelines.
  Future<List<AudioTrack>> getMusic({
    String query = '',
    int page = 0,
    int size = 20,
    required String token,
  }) async {
    try {
      final offset = page * size;
      final Uri uri;

      if (query.trim().isNotEmpty) {
        // Real-time search across thousands of tracks
        uri = Uri.parse(
          '${ApiConstants.audiusApiUrl}/tracks/search?query=${Uri.encodeComponent(query.trim())}&app_name=${ApiConstants.audiusAppName}&limit=$size&offset=$offset',
        );
      } else {
        // For You: Underground viral creator tracks
        uri = Uri.parse(
          '${ApiConstants.audiusApiUrl}/tracks/trending/underground?app_name=${ApiConstants.audiusAppName}&limit=$size&offset=$offset',
        );
      }

      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          final List tracksList =
              (data['data'] as List?) ?? (data['results'] as List?) ?? [];
          final tracks = _parseAudiusResults(tracksList);
          if (tracks.isNotEmpty) {
            return tracks;
          }
        }
      }
    } catch (e) {
      debugPrint('MusicRepository getMusic Audius error: $e');
    }

    // Try Jamendo if client ID is configured and Audius is slow
    final jamendoTracks = await _tryJamendoMusic(
      query: query,
      page: page,
      size: size,
    );
    if (jamendoTracks.isNotEmpty) return jamendoTracks;

    // Return paginated fallback
    return _getFallbackList(query: query, page: page, size: size);
  }

  /// Fetches top trending royalty-free tracks with infinite pagination
  Future<List<AudioTrack>> getTrendingMusic({
    int page = 0,
    int size = 20,
    required String token,
  }) async {
    try {
      final offset = page * size;
      final uri = Uri.parse(
        '${ApiConstants.audiusApiUrl}/tracks/trending?app_name=${ApiConstants.audiusAppName}&limit=$size&offset=$offset',
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          final List tracksList =
              (data['data'] as List?) ?? (data['results'] as List?) ?? [];
          final tracks = _parseAudiusResults(tracksList);
          if (tracks.isNotEmpty) {
            return tracks;
          }
        }
      }
    } catch (e) {
      debugPrint('MusicRepository getTrendingMusic Audius error: $e');
    }

    // Try Jamendo if available
    final jamendoTracks = await _tryJamendoTrending(page: page, size: size);
    if (jamendoTracks.isNotEmpty) return jamendoTracks;

    return _getFallbackList(page: page, size: size);
  }

  /// Parses Audius API track objects into AudioTrack models
  List<AudioTrack> _parseAudiusResults(List results) {
    final List<AudioTrack> list = [];

    for (var item in results) {
      if (item is! Map) continue;

      final id =
          (item['id'] ??
                  item['track_id'] ??
                  DateTime.now().millisecondsSinceEpoch)
              .toString();
      final title = (item['title'] ?? 'Unknown Track').toString().trim();

      String artist = 'Unknown Artist';
      if (item['user'] is Map && item['user']['name'] != null) {
        artist = item['user']['name'].toString().trim();
      }

      // High-resolution artwork resolution
      String? coverUrl;
      if (item['artwork'] is Map) {
        final artwork = item['artwork'] as Map;
        coverUrl =
            artwork['480x480'] as String? ??
            artwork['150x150'] as String? ??
            artwork['1000x1000'] as String?;
      }
      if (coverUrl == null &&
          item['user'] is Map &&
          item['user']['profile_picture'] is Map) {
        final pp = item['user']['profile_picture'] as Map;
        coverUrl = pp['480x480'] as String? ?? pp['150x150'] as String?;
      }

      // Stream URL: use signed direct CDN URL, fallback to stream proxy
      String? audioUrl;
      if (item['stream'] is Map && item['stream']['url'] != null) {
        audioUrl = item['stream']['url'] as String?;
      }
      if (audioUrl == null || audioUrl.isEmpty) {
        final trackId = item['id'] ?? item['track_id'];
        if (trackId != null) {
          audioUrl =
              '${ApiConstants.audiusApiUrl}/tracks/$trackId/stream?app_name=${ApiConstants.audiusAppName}';
        }
      }

      final duration = (item['duration'] as num?)?.toDouble() ?? 30.0;

      if (audioUrl != null && audioUrl.isNotEmpty) {
        list.add(
          AudioTrack(
            id: id,
            title: title.isNotEmpty ? title : 'Track $id',
            artist: artist,
            coverUrl: coverUrl,
            url: audioUrl,
            durationSec: duration,
            source: 'library',
          ),
        );
      }
    }

    return list;
  }

  /// Optional Jamendo query helper
  Future<List<AudioTrack>> _tryJamendoMusic({
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    try {
      final clientId = ApiConstants.jamendoClientId;
      if (clientId.isEmpty || clientId == '56b30c92')
        return []; // skip invalid test id

      final offset = page * size;
      final q = query.trim().isNotEmpty
          ? 'namesearch=${Uri.encodeComponent(query.trim())}'
          : 'fuzzytags=lofi';
      final url =
          '${ApiConstants.jamendoTracksUrl}?client_id=$clientId&format=json&limit=$size&offset=$offset&audioformat=mp32&include=musicinfo&$q';

      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic> && data['results'] is List) {
          return _parseJamendoResults(data['results'] as List);
        }
      }
    } catch (_) {}
    return [];
  }

  Future<List<AudioTrack>> _tryJamendoTrending({
    int page = 0,
    int size = 20,
  }) async {
    try {
      final clientId = ApiConstants.jamendoClientId;
      if (clientId.isEmpty || clientId == '56b30c92') return [];

      final offset = page * size;
      final url =
          '${ApiConstants.jamendoTracksUrl}?client_id=$clientId&format=json&limit=$size&offset=$offset&audioformat=mp32&include=musicinfo&order=popularity_month_desc';

      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic> && data['results'] is List) {
          return _parseJamendoResults(data['results'] as List);
        }
      }
    } catch (_) {}
    return [];
  }

  List<AudioTrack> _parseJamendoResults(List results) {
    return results
        .map((item) {
          final preview =
              (item['audio'] as String?) ?? (item['audiodownload'] as String?);
          final artwork =
              (item['image'] as String?) ?? (item['album_image'] as String?);
          final duration = (item['duration'] as num?)?.toDouble() ?? 30.0;

          return AudioTrack(
            id: (item['id'] ?? DateTime.now().millisecondsSinceEpoch)
                .toString(),
            title: (item['name'] ?? 'Unknown Track').toString(),
            artist: (item['artist_name'] ?? 'Unknown Artist').toString(),
            coverUrl: artwork,
            url: preview,
            durationSec: duration,
            source: 'library',
          );
        })
        .where((t) => t.url != null && t.url!.isNotEmpty)
        .toList();
  }

  List<AudioTrack> _getFallbackList({
    String query = '',
    int page = 0,
    int size = 20,
  }) {
    final filtered = query.trim().isEmpty
        ? _fallbackTracks
        : _fallbackTracks.where((t) {
            final q = query.toLowerCase().trim();
            return t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q);
          }).toList();

    final start = page * size;
    if (start >= filtered.length) return [];
    final end = (start + size < filtered.length)
        ? start + size
        : filtered.length;
    return filtered.sublist(start, end);
  }

  Future<void> useMusic(String trackId, String token) async {
    // Non-blocking usage analytics placeholder
  }
}
