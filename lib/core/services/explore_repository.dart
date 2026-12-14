import 'package:dio/dio.dart';
import '../../api_Constant/api_Constant.dart';
import '../../model/explore_models.dart';
import '../../model/interestmodel.dart';

import '../utils/curl_logger.dart';

class ExploreRepository {
  final Dio _dio = Dio();

  ExploreRepository() {
    CurlLogger.attach(_dio);
  }

  Future<List<InterestModel>> getInterests() async {
    try {
      final response = await _dio.get(ApiConstants.interest);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data
              .map(
                (i) => InterestModel.fromJson(
                  Map<String, dynamic>.from(i as Map),
                ),
              )
              .toList();
        } else if (data is Map && data['data'] != null) {
          return (data['data'] as List)
              .map(
                (i) => InterestModel.fromJson(
                  Map<String, dynamic>.from(i as Map),
                ),
              )
              .toList();
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<ExploreResponse> getExploreFeed({int page = 1, int limit = 60}) async {
    try {
      final response = await _dio.get(
        ApiConstants.explore,
        queryParameters: {'page': page, 'limit': limit},
      );

      if (response.statusCode == 200) {
        return ExploreResponse.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw Exception('Failed to load explore feed');
      }
    } catch (e) {
      throw Exception('Error fetching explore feed: $e');
    }
  }

  Future<SearchResponse> searchExplore(
    String query, {
    int page = 1,
    int limit = 60,
  }) async {
    try {
      final response = await _dio.get(
        ApiConstants.explore,
        queryParameters: {'q': query, 'page': page, 'limit': limit},
      );

      if (response.statusCode == 200) {
        return SearchResponse.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw Exception('Failed to search explore');
      }
    } catch (e) {
      throw Exception('Error searching explore: $e');
    }
  }
}
