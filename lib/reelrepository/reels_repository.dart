import 'package:dio/dio.dart';

import '../api_Constant/api_Constant.dart';
import '../core/controllers/auth_controller.dart';
import '../model/video_model.dart';
import 'package:get/get.dart';

class ReelsRepository {
  final Dio dio;

  ReelsRepository(this.dio);

  Future<List<VideoModel>> getFeed() async {
    final auth = Get.find<AuthController>();

    final response = await dio.get(
      ApiConstants.videoFeed,
      options: Options(headers: auth.authHeader),
    );

    final List<dynamic> data = response.data['videos'] as List<dynamic>;

    return data.map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      return VideoModel.fromMap(map, (map['id'] ?? '').toString());
    }).toList();
  }
}
