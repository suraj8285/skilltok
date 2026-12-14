import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/explore_repository.dart';
import '../model/explore_models.dart';
import '../model/interestmodel.dart';

class ExploreState {
  final List<InterestModel> interests;
  final List<ExploreVideo> exploreVideos;
  final List<ExploreCreator> searchCreators;
  final List<ExploreVideo> searchVideos;
  final bool isLoading;
  final bool isSearching;
  final int explorePage;
  final int searchPage;
  final bool hasMoreExplore;
  final bool hasMoreSearch;
  final String? error;

  ExploreState({
    this.interests = const [],
    this.exploreVideos = const [],
    this.searchCreators = const [],
    this.searchVideos = const [],
    this.isLoading = false,
    this.isSearching = false,
    this.explorePage = 1,
    this.searchPage = 1,
    this.hasMoreExplore = true,
    this.hasMoreSearch = true,
    this.error,
  });

  ExploreState copyWith({
    List<InterestModel>? interests,
    List<ExploreVideo>? exploreVideos,
    List<ExploreCreator>? searchCreators,
    List<ExploreVideo>? searchVideos,
    bool? isLoading,
    bool? isSearching,
    int? explorePage,
    int? searchPage,
    bool? hasMoreExplore,
    bool? hasMoreSearch,
    String? error,
  }) {
    return ExploreState(
      interests: interests ?? this.interests,
      exploreVideos: exploreVideos ?? this.exploreVideos,
      searchCreators: searchCreators ?? this.searchCreators,
      searchVideos: searchVideos ?? this.searchVideos,
      isLoading: isLoading ?? this.isLoading,
      isSearching: isSearching ?? this.isSearching,
      explorePage: explorePage ?? this.explorePage,
      searchPage: searchPage ?? this.searchPage,
      hasMoreExplore: hasMoreExplore ?? this.hasMoreExplore,
      hasMoreSearch: hasMoreSearch ?? this.hasMoreSearch,
      error: error,
    );
  }
}

final exploreRepositoryProvider = Provider((ref) => ExploreRepository());

final exploreProvider = StateNotifierProvider<ExploreNotifier, ExploreState>((
  ref,
) {
  return ExploreNotifier(ref.watch(exploreRepositoryProvider));
});

class ExploreNotifier extends StateNotifier<ExploreState> {
  final ExploreRepository _repository;

  ExploreNotifier(this._repository) : super(ExploreState()) {
    fetchInterests();
    fetchExploreFeed();
  }

  Future<void> fetchInterests() async {
    try {
      final interests = await _repository.getInterests();
      print('Interests fetched: ${interests.length}');
      state = state.copyWith(interests: interests);
    } catch (e, stack) {
      print('fetchInterests ERROR: $e');
      print(stack);
    }
  }

  Future<void> fetchExploreFeed({bool isRefresh = false}) async {
    if (state.isLoading || (!isRefresh && !state.hasMoreExplore)) return;

    if (isRefresh) {
      state = state.copyWith(
        explorePage: 1,
        hasMoreExplore: true,
        exploreVideos: [],
      );
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _repository.getExploreFeed(
        page: state.explorePage,
      );

      final newVideos = response.videos;
      final hasMore =
          response.pagination != null &&
          (response.pagination!.page < (response.pagination!.totalPages ?? 1));

      state = state.copyWith(
        exploreVideos: [...state.exploreVideos, ...newVideos],
        isLoading: false,
        explorePage: state.explorePage + 1,
        hasMoreExplore: hasMore,
      );
    } catch (e) {
      String errorMsg = e.toString();
      final msg = errorMsg.toLowerCase();
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('connection failed') ||
          msg.contains('unreachable')) {
        errorMsg = "Please check your internet connection";
      }
      state = state.copyWith(isLoading: false, error: errorMsg);
    }
  }

  Future<void> search(String query, {bool isLoadMore = false}) async {
    if (query.isEmpty) {
      state = state.copyWith(
        isSearching: false,
        searchVideos: [],
        searchCreators: [],
        searchPage: 1,
      );
      return;
    }

    if (state.isLoading || (isLoadMore && !state.hasMoreSearch)) return;

    if (!isLoadMore) {
      state = state.copyWith(
        searchPage: 1,
        hasMoreSearch: true,
        searchVideos: [],
        searchCreators: [],
        isSearching: true,
      );
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _repository.searchExplore(
        query,
        page: state.searchPage,
      );

      final newVideos = response.videos;
      final newCreators = response.creators;

      // Since SearchResponse pagination doesn't have totalPages in the prompt's example,
      // we can use the length of results as a hint or just assume there's more if we got a full page.
      final hasMore = newVideos.length >= 20 || newCreators.length >= 20;

      state = state.copyWith(
        searchVideos: isLoadMore
            ? [...state.searchVideos, ...newVideos]
            : newVideos,
        searchCreators: isLoadMore
            ? [...state.searchCreators, ...newCreators]
            : newCreators,
        isLoading: false,
        searchPage: state.searchPage + 1,
        hasMoreSearch: hasMore,
        isSearching: true,
      );
    } catch (e) {
      String errorMsg = e.toString();
      final msg = errorMsg.toLowerCase();
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('connection failed') ||
          msg.contains('unreachable')) {
        errorMsg = "Please check your internet connection";
      }
      state = state.copyWith(isLoading: false, error: errorMsg);
    }
  }
}
