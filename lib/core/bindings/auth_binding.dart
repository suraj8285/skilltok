import 'package:get/get.dart';
import '../controllers/community_controller.dart';

/// Per-route binding for auth-related pages.
/// AuthController & LikeController are already permanent via InitialBinding.
class AuthBinding extends Bindings {
  @override
  void dependencies() {
    // CommunityController registered here so it's available if navigated to
    // a community route from any auth page.
    Get.lazyPut<CommunityController>(() => CommunityController(), fenix: true);
  }
}