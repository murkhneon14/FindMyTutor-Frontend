import 'dart:async';
import 'dart:convert';

import 'package:find_my_tutor/services/apple_purchase_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = '6a255119801347843f29d55a';
final _growth = ApplePurchaseService.planProducts['growth']!;

class _FakeStore extends InAppPurchasePlatform {
  final controller = StreamController<List<PurchaseDetails>>.broadcast();
  final completed = <String?>[];
  PurchaseStatus outcome = PurchaseStatus.purchased;
  PlatformException? startError;
  PurchaseParam? lastParam;
  int purchases = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids)
            if (id == _growth)
              ProductDetails(
                id: id,
                title: 'Growth',
                description: '',
                price: '₹99.00',
                rawPrice: 99,
                currencyCode: 'INR',
              ),
        ],
        notFoundIDs: const [],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    purchases++;
    lastParam = purchaseParam;
    if (startError != null) throw startError!;
    controller.add([purchase(outcome)]);
    return true;
  }

  PurchaseDetails purchase(PurchaseStatus status) => PurchaseDetails(
    purchaseID: '1001',
    productID: _growth,
    verificationData: PurchaseVerificationData(
      localVerificationData: '',
      serverVerificationData: 'signed-jws',
      source: 'app_store',
    ),
    transactionDate: null,
    status: status,
  );

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase.purchaseID);
}

void main() {
  late _FakeStore store;
  late int serverStatus;
  late List<http.Request> requests;
  late ApplePurchaseService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'user_id': _userId,
      'auth_token': 'token',
    });
    store = _FakeStore();
    serverStatus = 200;
    requests = [];
    service = ApplePurchaseService(
      store: store,
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({'success': serverStatus == 200, 'planTier': 'growth'}),
          serverStatus,
        );
      }),
    );
  });
  tearDown(() => service.stop());

  test('uses App Store prices', () async {
    expect(await service.loadPrices({_growth, 'missing'}), {
      _growth: '₹99.00',
    });
  });

  test('confirms with the server, then finishes the transaction', () async {
    final result = await service.buy(_growth);
    expect(result.isSuccess, isTrue);
    expect(jsonDecode(requests.single.body), {
      'userId': _userId,
      'productId': _growth,
      'transactionId': '1001',
      'signedTransaction': 'signed-jws',
    });
    expect(requests.single.headers['Authorization'], 'Bearer token');
    expect(store.completed, ['1001']);
    expect(
      store.lastParam!.applicationUserName,
      '00000000-6a25-5119-8013-47843f29d55a',
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('isPremium'), isTrue);
    expect(prefs.getString('subscriptionPlan'), 'growth');
  });

  test('server failure keeps the payment open and never charges twice',
      () async {
    serverStatus = 500;
    final failed = await service.buy(_growth);
    expect(failed.status, ApplePurchaseStatus.failed);
    expect(store.completed, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('isPremium'), isNull);

    serverStatus = 200;
    expect((await service.buy(_growth)).isSuccess, isTrue);
    expect(store.purchases, 1);
    expect(store.completed, ['1001']);
  });

  test('confirms a payment left over from an earlier session', () async {
    service.start();
    store.controller.add([store.purchase(PurchaseStatus.purchased)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(requests, hasLength(1));
    expect(store.completed, ['1001']);
  });

  test('cancelling unlocks nothing', () async {
    store.outcome = PurchaseStatus.canceled;
    final result = await service.buy(_growth);
    expect(result.status, ApplePurchaseStatus.cancelled);
    expect(requests, isEmpty);
  });

  test('reports a purchase that cannot start', () async {
    store.startError = PlatformException(code: 'nope');
    expect((await service.buy(_growth)).status, ApplePurchaseStatus.failed);
  });

  test('product missing from the App Store does not start a purchase',
      () async {
    expect((await service.buy('missing')).status, ApplePurchaseStatus.failed);
    expect(store.purchases, 0);
  });
}
