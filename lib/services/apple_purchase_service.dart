import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api.dart';

enum ApplePurchaseStatus { success, cancelled, pending, failed }

class ApplePurchaseResult {
  const ApplePurchaseResult(this.status, [this.message]);

  final ApplePurchaseStatus status;
  final String? message;

  bool get isSuccess => status == ApplePurchaseStatus.success;
}

/// Sells the tutor plans and Portfolio Pass through Apple in-app purchase.
///
/// A transaction is finished only after our server confirms it. Until then
/// Apple keeps it open and sends it again, so a payment is never lost if the
/// server is down or the app closes halfway.
class ApplePurchaseService {
  ApplePurchaseService({InAppPurchasePlatform? store, http.Client? client})
    : _storeOverride = store,
      _client = client ?? http.Client();

  static final ApplePurchaseService instance = ApplePurchaseService();

  /// Must match the products in App Store Connect.
  static const planProducts = <String, String>{
    // Already on sale since 1.0.9 as "Find My Tutor Premium" (₹49). Despite its
    // ID, it is not the Pro plan.
    'beginners': 'com.nikhilnectar.findmytutor.pro',
    'growth': 'com.nikhilnectar.findmytutor.plan.growth',
    'pro': 'com.nikhilnectar.findmytutor.plan.pro',
  };
  static const portfolioPassProduct =
      'com.nikhilnectar.findmytutor.portfoliopass';

  final InAppPurchasePlatform? _storeOverride;
  final http.Client _client;
  InAppPurchasePlatform? _store;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final Map<String, ProductDetails> _products = {};
  final Map<String, PurchaseDetails> _unconfirmed = {};
  final Map<String, Completer<ApplePurchaseResult>> _waiting = {};

  /// Starts listening. Call once the user is signed in, so payments left over
  /// from an earlier session are confirmed too.
  void start() {
    if (_subscription != null) return;
    if (_storeOverride == null) InAppPurchaseStoreKitPlatform.registerPlatform();
    final store = _store = _storeOverride ?? InAppPurchasePlatform.instance;
    _subscription = store.purchaseStream.listen(
      (purchases) async {
        for (final purchase in purchases) {
          await _handle(purchase);
        }
      },
      onError: (Object error) => debugPrint('Apple purchase error: $error'),
    );
  }

  /// Store prices by product ID, in the buyer's own currency.
  Future<Map<String, String>> loadPrices(Set<String> productIds) async {
    start();
    try {
      final response = await _store!.queryProductDetails(productIds);
      for (final product in response.productDetails) {
        _products[product.id] = product;
      }
    } catch (error) {
      debugPrint('Could not load App Store products: $error');
    }
    return {
      for (final id in productIds)
        if (_products[id] != null) id: _products[id]!.price,
    };
  }

  Future<ApplePurchaseResult> buy(String productId) async {
    start();
    if (_waiting.containsKey(productId)) {
      return const ApplePurchaseResult(ApplePurchaseStatus.pending);
    }

    // Already paid but not confirmed: confirm it instead of charging again.
    final unconfirmed = _unconfirmed[productId];
    if (unconfirmed != null) return _confirm(unconfirmed);

    if (_products[productId] == null) await loadPrices({productId});
    final product = _products[productId];
    if (product == null) {
      return const ApplePurchaseResult(
        ApplePurchaseStatus.failed,
        'This isn\'t available on the App Store right now. Please try later.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('user_id') ?? '';
    final accountToken = accountTokenFor(userId);
    if (accountToken == null) {
      return const ApplePurchaseResult(
        ApplePurchaseStatus.failed,
        'Please sign in again to continue.',
      );
    }

    final completer = Completer<ApplePurchaseResult>();
    _waiting[productId] = completer;
    try {
      await _store!.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product,
          applicationUserName: accountToken,
        ),
      );
    } on PlatformException catch (error) {
      debugPrint('Apple purchase failed to start: ${error.code}');
      _finishWaiting(
        productId,
        ApplePurchaseResult(
          ApplePurchaseStatus.failed,
          error.code == 'storekit_duplicate_product_object'
              ? 'An earlier payment is still being confirmed. Please reopen the app and try again.'
              : 'The purchase could not be started. Please try again.',
        ),
      );
    }
    return completer.future;
  }

  /// Apple only accepts a UUID here, so the 24-digit user ID is padded with
  /// eight leading zeros. The server reverses this to check who paid.
  static String? accountTokenFor(String userId) {
    if (!RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(userId)) return null;
    final hex = '00000000${userId.toLowerCase()}';
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> _handle(PurchaseDetails purchase) async {
    switch (purchase.status) {
      case PurchaseStatus.pending:
        _finishWaiting(
          purchase.productID,
          const ApplePurchaseResult(
            ApplePurchaseStatus.pending,
            'Your purchase is waiting for approval. It will unlock once approved.',
          ),
        );
      case PurchaseStatus.canceled:
        _finishWaiting(
          purchase.productID,
          const ApplePurchaseResult(ApplePurchaseStatus.cancelled),
        );
      case PurchaseStatus.error:
        _finishWaiting(
          purchase.productID,
          const ApplePurchaseResult(
            ApplePurchaseStatus.failed,
            'The purchase didn\'t go through. Please try again.',
          ),
        );
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        _unconfirmed[purchase.productID] = purchase;
        _finishWaiting(purchase.productID, await _confirm(purchase));
    }
  }

  Future<ApplePurchaseResult> _confirm(PurchaseDetails purchase) async {
    const notConfirmed = ApplePurchaseResult(
      ApplePurchaseStatus.failed,
      'Your payment went through, but we couldn\'t confirm it yet. You won\'t be charged again. Please reopen the app in a few minutes.',
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';
      if (token.isEmpty) return notConfirmed;
      final response = await _client
          .post(
            Uri.parse(ApiConfig.applePurchaseVerify),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'userId': prefs.getString('user_id') ?? '',
              'productId': purchase.productID,
              'transactionId': purchase.purchaseID,
              'signedTransaction':
                  purchase.verificationData.serverVerificationData,
            }),
          )
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) return notConfirmed;
      final data = jsonDecode(response.body);
      if (data is! Map || data['success'] != true) return notConfirmed;

      await _store!.completePurchase(purchase);
      _unconfirmed.remove(purchase.productID);
      if (planProducts.containsValue(purchase.productID)) {
        await prefs.setBool('isPremium', true);
        final tier = data['planTier'];
        if (tier != null) await prefs.setString('subscriptionPlan', '$tier');
      }
      return const ApplePurchaseResult(ApplePurchaseStatus.success);
    } catch (error) {
      debugPrint('Could not confirm Apple purchase: $error');
      return notConfirmed;
    }
  }

  void _finishWaiting(String productId, ApplePurchaseResult result) =>
      _waiting.remove(productId)?.complete(result);

  @visibleForTesting
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
