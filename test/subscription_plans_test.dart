import 'package:find_my_tutor/screens/subscription/subscription_screen.dart';
import 'package:find_my_tutor/services/apple_purchase_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sells every plan except Pro, unless [sellsPro].
class _Store extends InAppPurchasePlatform {
  _Store({this.sellsPro = false});
  final bool sellsPro;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids)
            if (sellsPro || id != ApplePurchaseService.planProducts['pro'])
              ProductDetails(
                id: id,
                title: id,
                description: '',
                price: '₹ 1',
                rawPrice: 1,
                currencyCode: 'INR',
              ),
        ],
        notFoundIDs: const [],
      );
}

void main() {
  final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

  Future<ElevatedButton> openPro(WidgetTester tester, _Store store) async {
    SharedPreferences.setMockInitialValues({'user_id': '6a255119801347843f29d55a'});
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = ApplePurchaseService(store: store);
    addTearDown(service.stop);
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(
          initialPlanTier: 'pro',
          applePurchases: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Beginners Plan'), findsOneWidget);
    expect(find.text('Growth Plan'), findsOneWidget);
    expect(find.text('Pro Plan'), findsOneWidget);
    return tester.widget<ElevatedButton>(find.byType(ElevatedButton));
  }

  test('Pro uses its App Store product', () {
    expect(
      ApplePurchaseService.planProducts['pro'],
      'com.nikhilnectar.findmytutor.plan.pro',
    );
  });

  testWidgets('a plan Apple does not return can be tapped and explains why', (
    tester,
  ) async {
    final button = await openPro(tester, _Store());
    expect(button.onPressed, isNotNull);
    expect(find.text('Subscribe Pro Plan · ₹149'), findsOneWidget);
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('available on the App Store'), findsOneWidget);
    // Close the page while the platform is still iOS.
    await tester.pumpWidget(const SizedBox());
  }, variant: iOS);

  testWidgets('shows the App Store price once Apple returns it', (tester) async {
    final button = await openPro(tester, _Store(sellsPro: true));
    expect(button.onPressed, isNotNull);
    expect(find.text('Subscribe Pro Plan · ₹ 1'), findsOneWidget);
    // Close the page while the platform is still iOS.
    await tester.pumpWidget(const SizedBox());
  }, variant: iOS);
}
