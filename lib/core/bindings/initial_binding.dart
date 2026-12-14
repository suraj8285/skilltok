import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../controllers/community_controller.dart';
import '../controllers/like_controller.dart';
import '../controllers/theme_controller.dart';
import '../services/app_update_service.dart';
import '../services/deep_link_service.dart';

/// Global binding registered on GetMaterialApp via initialBinding.
/// All controllers here are created AFTER the navigation context exists,
/// so Get.snackbar / Get.offAllNamed work safely from onInit callbacks.
class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<ThemeController>(ThemeController(), permanent: true);
    Get.put<AuthController>(AuthController(), permanent: true);
    Get.put<LikeController>(LikeController(), permanent: true);
    Get.put<CommunityController>(CommunityController(), permanent: true);
    Get.put<AppUpdateService>(AppUpdateService(), permanent: true);
    Get.putAsync<DeepLinkService>(
      () => DeepLinkService().init(),
      permanent: true,
    );
  }
}
