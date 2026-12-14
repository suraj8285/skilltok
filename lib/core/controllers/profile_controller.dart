import 'package:get/get.dart';
import 'package:dio/dio.dart';

import '../../api_Constant/api_Constant.dart';
import '../utils/curl_logger.dart';
import 'auth_controller.dart';

class ProfileController extends GetxController {
  final Dio dio = Dio();

  RxBool isLoading = false.obs;

  RxMap<String, dynamic> profile = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    CurlLogger.attach(dio);
    getProfile();
  }

  Future<void> getProfile() async {
    try {
      isLoading.value = true;
      final auth = Get.find<AuthController>();
      final response = await dio.get(
        ApiConstants.myProfile,
        options: Options(headers: auth.authHeader),
      );
      profile.value = Map<String, dynamic>.from(response.data as Map);
    } catch (e) {
      print(e);
    } finally {
      isLoading.value = false;
    }
  }
}
