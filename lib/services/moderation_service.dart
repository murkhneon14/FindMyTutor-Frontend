import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api.dart';

/// Reporting and blocking users, and deleting your own account.
class ModerationService {
  ModerationService({http.Client? client}) : _client = client ?? http.Client();

  static final ModerationService instance = ModerationService();
  static const _blockedKey = 'blocked_user_ids';

  final http.Client _client;

  Future<Map<String, String>?> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    if (token.isEmpty) return null;
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<bool> _send(
    Future<http.Response> Function(Map<String, String> headers) request,
  ) async {
    try {
      final headers = await _headers();
      if (headers == null) return false;
      final response = await request(
        headers,
      ).timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode > 299) return false;
      final data = jsonDecode(response.body);
      return data is Map && data['success'] == true;
    } catch (error) {
      debugPrint('Moderation request failed: $error');
      return false;
    }
  }

  /// [context] is where it happened: 'chat', 'space' or 'profile'.
  Future<bool> report({
    required String userId,
    required String reason,
    required String context,
    String? contextId,
  }) => _send(
    (headers) => _client.post(
      Uri.parse(ApiConfig.moderationReport),
      headers: headers,
      body: jsonEncode({
        'reportedUserId': userId,
        'reason': reason,
        'context': context,
        if (contextId != null) 'contextId': contextId,
      }),
    ),
  );

  Future<bool> block(String userId) async {
    final ok = await _send(
      (headers) => _client.put(
        Uri.parse(ApiConfig.moderationBlock(userId)),
        headers: headers,
      ),
    );
    if (ok) await _saveBlocked((await cachedBlockedIds())..add(userId));
    return ok;
  }

  Future<bool> unblock(String userId) async {
    final ok = await _send(
      (headers) => _client.delete(
        Uri.parse(ApiConfig.moderationBlock(userId)),
        headers: headers,
      ),
    );
    if (ok) await _saveBlocked((await cachedBlockedIds())..remove(userId));
    return ok;
  }

  /// Blocked users from the server, with names for the "Blocked users" list.
  /// Null when it can't be loaded.
  Future<List<Map<String, String>>?> loadBlocked() async {
    try {
      final headers = await _headers();
      if (headers == null) return null;
      final response = await _client
          .get(Uri.parse(ApiConfig.moderationBlocks), headers: headers)
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data is! Map || data['blocked'] is! List) return null;
      final blocked = [
        for (final user in (data['blocked'] as List).whereType<Map>())
          {'id': '${user['userId']}', 'name': '${user['name'] ?? 'User'}'},
      ];
      await _saveBlocked({for (final user in blocked) user['id']!});
      return blocked;
    } catch (error) {
      debugPrint('Could not load blocked users: $error');
      return null;
    }
  }

  Future<Set<String>> cachedBlockedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_blockedKey) ?? const <String>[]).toSet();
  }

  Future<void> _saveBlocked(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_blockedKey, ids.toList());
  }

  /// Permanently deletes the signed-in user's account on the server.
  Future<bool> deleteAccount() => _send(
    (headers) =>
        _client.delete(Uri.parse(ApiConfig.deleteAccount), headers: headers),
  );
}
