import 'package:get/get.dart' hide MultipartFile, FormData;
import 'package:dio/dio.dart';

import '../../api_Constant/api_Constant.dart';
import '../utils/curl_logger.dart';
import 'auth_controller.dart';

class VideoController extends GetxController {

  final Dio dio = Dio();

  RxBool isUploading = false.obs;

  RxDouble progress = 0.0.obs;

  @override
  void onInit() {
    super.onInit();
    CurlLogger.attach(dio);
  }

  Future<void> uploadVideo(
      String filePath,
      String caption,
      ) async {

    try {

      isUploading.value = true;

      final auth =
      Get.find<AuthController>();

      FormData formData =
      FormData.fromMap({

        "video":
        await MultipartFile.fromFile(
          filePath,
        ),

        "caption": caption,
      });

      await dio.post(
        ApiConstants.uploadVideo,

        data: formData,

        options: Options(
          headers: auth.authHeader,
        ),

        onSendProgress: (
            sent,
            total,
            ) {

          progress.value =
              sent / total;
        },
      );

    } catch(e){

      print(e);

    } finally {

      isUploading.value = false;
    }
  }
}