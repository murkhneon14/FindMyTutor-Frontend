import 'dart:convert';

import 'package:find_my_tutor/services/moderation_service.dart';
import 'package:find_my_tutor/widgets/user_safety_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<http.Request> requests;
  var status = 200;
  late ModerationService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({'auth_token': 'token'});
    requests = [];
    status = 200;
    service = ModerationService(
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'blocked': [
                {'userId': 'u2', 'name': 'Asha'},
              ],
            }),
            status,
          );
        }
        return http.Response(jsonEncode({'success': status == 200}), status);
      }),
    );
  });

  test('block, list and unblock', () async {
    expect(await service.block('u1'), isTrue);
    expect(await service.cachedBlockedIds(), {'u1'});
    expect(await service.loadBlocked(), [
      {'id': 'u2', 'name': 'Asha'},
    ]);
    expect(await service.cachedBlockedIds(), {'u2'});
    expect(await service.unblock('u2'), isTrue);
    expect(await service.cachedBlockedIds(), isEmpty);
  });

  test('failures are reported, not hidden', () async {
    status = 404;
    expect(await service.block('u1'), isFalse);
    expect(await service.cachedBlockedIds(), isEmpty);
    expect(await service.deleteAccount(), isFalse);
    expect(await service.loadBlocked(), isNull);
  });

  test('account deletion calls the server with the user token', () async {
    expect(await service.deleteAccount(), isTrue);
    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/api/auth/account');
    expect(requests.single.headers['Authorization'], 'Bearer token');
  });

  testWidgets('menu offers report reasons and block', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: UserSafetyMenu(
            userId: 'u1',
            userName: 'Asha',
            contextType: 'chat',
          ),
        ),
      ),
    );
    await tester.tap(find.byType(UserSafetyMenu));
    await tester.pumpAndSettle();
    expect(find.text('Block'), findsOneWidget);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Report Asha'), findsOneWidget);
    expect(find.text('Harassment or bullying'), findsOneWidget);
  });
}
