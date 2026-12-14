import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/firestore_service.dart';
import '../model/video_model.dart';

final feedProvider =
    StateNotifierProvider<FeedNotifier, AsyncValue<List<VideoModel>>>(
      (ref) => FeedNotifier(),
    );

class FeedNotifier extends StateNotifier<AsyncValue<List<VideoModel>>> {
  FeedNotifier() : super(const AsyncValue.loading());

  // final VideoRepository _repo = VideoRepository();
  //
  //  Future<void> loadFeed(List<String> interests) async {
  //    try {
  //      state = const AsyncValue.loading();
  //     final videos = await _repo.fetchVideos(interests);
  //  state = AsyncValue.data(videos);
  //   } catch (e) {
  //     state = AsyncValue.error(e, StackTrace.current);
  //   }
  // }

  final firestoreService = FirestoreService();

  Future<void> toggleLike(String userId, String videoId) async {
    await firestoreService.toggleLike(userId, videoId);
  }
}
