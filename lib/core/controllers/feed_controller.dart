import 'package:get/get.dart';
import 'package:dio/dio.dart';

import '../../api_Constant/api_Constant.dart';
import '../utils/curl_logger.dart';
import 'auth_controller.dart';

class FeedController extends GetxController {

  final Dio dio = Dio();

  RxBool isLoading = false.obs;

  RxList<dynamic> videos = [].obs;

  Future<void> getFeed() async {

    try {

      isLoading.value = true;

      final auth =
      Get.find<AuthController>();

      final response = await dio.get(
        ApiConstants.videoFeed,
        options: Options(
          headers: auth.authHeader,
        ),
      );

      videos.value =
          response.data['videos'] ?? [];

    } catch (e) {

      print(e);

    } finally {

      isLoading.value = false;
    }
  }

  @override
  void onInit() {
    super.onInit();
    CurlLogger.attach(dio);
    getFeed();
  }
}