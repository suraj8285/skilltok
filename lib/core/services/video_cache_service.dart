import 'dart:io';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class VideoCacheService {
  static final VideoCacheService _instance = VideoCacheService._internal();
  factory VideoCacheService() => _instance;
  VideoCacheService._internal();

  // Reels Cache Manager with custom persistence logic
  static final CacheManager _reelsCache = CacheManager(
    Config(
      'reels_cache',
      stalePeriod: const Duration(days: 3), // Reels stay for 3 days
      maxNrOfCacheObjects: 100,
      fileService: _IgnoreServerHeadersFileService(),
    ),
  );

  bool isVideoUrl(String url) {
    if (url.isEmpty) return false;
    final lower = url.toLowerCase();
    if (lower.contains('.jpg') ||
        lower.contains('.jpeg') ||
        lower.contains('.png') ||
        lower.contains('.webp') ||
        lower.contains('.gif')) {
      return false;
    }
    return true;
  }

  Future<File?> getCachedFile(String url) async {
    if (url.isEmpty || !isVideoUrl(url)) return null;
    final fileInfo = await _reelsCache.getFileFromCache(url);
    if (fileInfo != null && await fileInfo.file.exists()) {
      return fileInfo.file;
    }
    return null;
  }

  Future<File?> cacheVideo(String url) async {
    if (url.isEmpty || !isVideoUrl(url)) return null;
    try {
      final file = await _reelsCache.getSingleFile(url);
      return file;
    } catch (e) {
      return null;
    }
  }

  void cancelDownload(String url) {
    // CacheManager handles concurrency and cancellations internally
  }
}

// Helper class that ignores server cache headers to force disk persistence
class _IgnoreServerHeadersFileService extends HttpFileService {
  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final response = await super.get(url, headers: headers);
    return _OverriddenFileServiceResponse(response);
  }
}

class _OverriddenFileServiceResponse implements FileServiceResponse {
  final FileServiceResponse _inner;
  _OverriddenFileServiceResponse(this._inner);

  @override
  Stream<List<int>> get content => _inner.content;
  @override
  int? get contentLength => _inner.contentLength;
  @override
  String get fileExtension => _inner.fileExtension;
  @override
  int get statusCode => _inner.statusCode;
  @override
  DateTime get validTill => DateTime.now().add(const Duration(days: 3));
  @override
  String? get eTag => _inner.eTag;
}
