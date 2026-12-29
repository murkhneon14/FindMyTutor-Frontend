import 'package:find_my_tutor/config/features.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('iOS invite has no Google Play link', (tester) async {
    expect(appInviteText, isNot(contains('play.google.com')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android invite keeps the Google Play link', (tester) async {
    expect(appInviteText, contains('com.findmytutor.app'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('share origin is a non-empty rect on screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Placeholder()));
    final rect = shareOrigin(tester.element(find.byType(Placeholder)))!;
    expect(rect.isEmpty, isFalse);
    expect((Offset.zero & const Size(800, 600)).contains(rect.center), isTrue);
  });
}
