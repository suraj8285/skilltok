import 'package:flutter_cache_manager/flutter_cache_manager.dart';

// 🔸 Custom cache manager for stories
final CacheManager storyMediaCacheManager = CacheManager(
  Config(
    'storyMediaCache',
    stalePeriod: const Duration(hours: 24),
    maxNrOfCacheObjects: 300,
    fileService: _IgnoreServerHeadersFileService(),
  ),
);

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
  DateTime get validTill => DateTime.now().add(const Duration(hours: 24));
  @override
  String? get eTag => _inner.eTag;
}
