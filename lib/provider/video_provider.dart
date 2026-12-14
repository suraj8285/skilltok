import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/video_services.dart';

final videoServiceProvider = Provider<VideoService>((ref) {
  return VideoService();
});
