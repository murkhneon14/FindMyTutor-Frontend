import 'package:find_my_tutor/config/features.dart';
import 'package:find_my_tutor/screens/home/tutor_payment_hub_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<int> openHub(WidgetTester tester, int initialTab) async {
    await tester.pumpWidget(
      MaterialApp(home: TutorPaymentHubScreen(initialTab: initialTab)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    return tester.widget<TabBar>(find.byType(TabBar)).controller!.index;
  }

  testWidgets('Boost is hidden on iOS and tabs still line up', (tester) async {
    expect(boostPurchaseEnabled, isFalse);
    expect(await openHub(tester, 2), 1);
    expect(find.text('Boost Profile'), findsNothing);
    expect(find.text('Alerts & Views'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Boost stays available on Android', (tester) async {
    expect(boostPurchaseEnabled, isTrue);
    expect(await openHub(tester, 1), 1);
    expect(find.text('Boost Profile'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
