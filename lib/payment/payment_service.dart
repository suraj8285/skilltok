import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api_Constant/api_Constant.dart';
import '../core/controllers/auth_controller.dart';

class PaymentService {
  static const Set<String> productIds = {
    'skilltok_monthly_49',
  };
  static const String productId = 'skilltok_monthly_49';

  final InAppPurchase _inAppPurchase = InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  bool _isDisposed = false;

  final ValueNotifier<bool> isLoading = ValueNotifier(false);
  final ValueNotifier<bool> isPurchased = ValueNotifier(false);

  void _setLoading(bool val) {
    if (!_isDisposed) {
      isLoading.value = val;
    }
  }

  void _setPurchased(bool val) {
    if (!_isDisposed) {
      isPurchased.value = val;
    }
  }

  VoidCallback? onPurchaseSuccess;
  void Function(String? errorMsg)? onPurchaseError;

  Future<void> initialize({
    VoidCallback? onSuccess,
    void Function(String? errorMsg)? onError,
  }) async {
    onPurchaseSuccess = onSuccess;
    onPurchaseError = onError;

    final prefs = await SharedPreferences.getInstance();

    _setPurchased(prefs.getBool('skilltok_payment_completed') ?? false);

    _purchaseSubscription ??=
        _inAppPurchase.purchaseStream.listen(
      _handlePurchaseUpdates,
      onDone: () {
        _purchaseSubscription?.cancel();
        _purchaseSubscription = null;
      },
      onError: (error) {
        debugPrint('Purchase stream error: $error');
        _setLoading(false);
      },
    );
  }

  Future<bool> isStoreAvailable() async {
    return await _inAppPurchase.isAvailable();
  }

  Future<ProductDetails?> getProduct({void Function(String)? onErrorDetails}) async {
    final available = await _inAppPurchase.isAvailable();

    if (!available) {
      debugPrint('Google Play Billing is not available.');
      onErrorDetails?.call(
        'Google Play Store account is not logged in or Play Store billing is not available on this device.',
      );
      return null;
    }

    final response = await _inAppPurchase.queryProductDetails(
      productIds,
    );

    if (response.error != null) {
      debugPrint(
        'Product query error: ${response.error}',
      );
      onErrorDetails?.call(
        'Play Store query error: ${response.error!.message}',
      );
      return null;
    }

    if (response.productDetails.isEmpty) {
      debugPrint(
        'Product not found in set: $productIds',
      );
      onErrorDetails?.call(
        'Product ($productIds) is not configured or not active on Google Play Console.',
      );
      return null;
    }

    return response.productDetails.first;
  }

  Future<void> buyProduct() async {
    if (isLoading.value) return;

    _setLoading(true);

    try {
      String? detailError;
      final product = await getProduct(onErrorDetails: (err) {
        detailError = err;
      });

      if (product == null) {
        _setLoading(false);
        onPurchaseError?.call(
          detailError ??
              'Google Play Store account is not logged in or product details could not be loaded.',
        );
        return;
      }

      final purchaseParam = PurchaseParam(
        productDetails: product,
      );

      await _inAppPurchase.buyNonConsumable(
        purchaseParam: purchaseParam,
      );
    } catch (e) {
      debugPrint('Buy product error: $e');
      _setLoading(false);
      onPurchaseError?.call(
        'Unable to process Google Play Store purchase: $e',
      );
    }
  }


  Future<void> restorePurchases() async {
    try {
      final available = await _inAppPurchase.isAvailable();

      if (!available) return;

      await _inAppPurchase.restorePurchases();
    } catch (e) {
      debugPrint('Restore purchases error: $e');
    }
  }

  Future<void> _handlePurchaseUpdates(
    List<PurchaseDetails> purchases,
  ) async {
    for (final purchase in purchases) {
      debugPrint(
        'Purchase status: ${purchase.status}',
      );

      switch (purchase.status) {
        case PurchaseStatus.pending:
          _setLoading(true);
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _completePurchase(purchase);
          break;

        case PurchaseStatus.error:
          _setLoading(false);
          debugPrint(
            'Purchase error: ${purchase.error}',
          );
          onPurchaseError?.call(purchase.error?.message);
          break;

        case PurchaseStatus.canceled:
          _setLoading(false);
          break;
      }
    }
  }

  Future<void> _completePurchase(
    PurchaseDetails purchase,
  ) async {
    /*
     * IMPORTANT:
     * Purchase token is sent to backend API to update PostgreSQL database
     * and grant permanent access to user account.
     */
    bool verifiedOnBackend = false;
    String? serverErrorMsg;

    try {
      if (Get.isRegistered<AuthController>()) {
        final authController = Get.find<AuthController>();
        if (authController.isLoggedIn) {
          final response = await authController.dio.post(
            ApiConstants.verifyIap,
            data: {
              'productId': purchase.productID,
              'purchaseToken': purchase.verificationData.serverVerificationData,
              'orderId': purchase.purchaseID ?? '',
              'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
            },
            options: Options(headers: authController.authHeader),
          );

          if (response.statusCode == 200 || response.statusCode == 201) {
            authController.hasPaid.value = true;
            verifiedOnBackend = true;
          }
        }
      }
    } on DioException catch (e) {
      debugPrint('Backend purchase verification error: $e');
      if (e.response?.data != null && e.response?.data is Map) {
        serverErrorMsg = e.response?.data['message']?.toString();
      }
    } catch (e) {
      debugPrint('Backend purchase verification error: $e');
    }

    if (verifiedOnBackend) {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool(
        'skilltok_payment_completed',
        true,
      );

      _setPurchased(true);
      _setLoading(false);

      if (purchase.pendingCompletePurchase) {
        await _inAppPurchase.completePurchase(purchase);
      }

      onPurchaseSuccess?.call();
    } else {
      _setLoading(false);
      onPurchaseError?.call(serverErrorMsg);
    }
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await _purchaseSubscription?.cancel();
    _purchaseSubscription = null;

    isLoading.dispose();
    isPurchased.dispose();
  }
}

