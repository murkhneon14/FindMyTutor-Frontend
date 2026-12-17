import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api.dart';
import '../models/chat_room.dart';
import '../models/quick_request.dart';

class QuickRequestApiException implements Exception {
  final int statusCode;
  final String message;

  const QuickRequestApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class QuickRequestService {
  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) {
      throw const QuickRequestApiException(401, 'Please sign in again.');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      data = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
    } catch (_) {
      data = <String, dynamic>{};
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw QuickRequestApiException(
        response.statusCode,
        data['message']?.toString() ?? 'Quick Request could not be completed.',
      );
    }
    return data;
  }

  Future<QuickRequest> createRequest(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse(ApiConfig.quickRequests),
      headers: await _headers(),
      body: jsonEncode(body),
    );
    final data = _decode(response);
    return QuickRequest.fromJson(Map<String, dynamic>.from(data['request'] as Map));
  }

  Future<List<QuickRequest>> getMyRequests() async {
    final response = await http.get(
      Uri.parse(ApiConfig.myQuickRequests),
      headers: await _headers(),
    );
    final rows = _decode(response)['requests'] as List? ?? const [];
    return rows
        .whereType<Map>()
        .map((row) => QuickRequest.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<QuickRequestLead>> getMatchingRequests({
    String? classGrade,
    String? subject,
  }) async {
    final uri = Uri.parse(ApiConfig.matchingQuickRequests).replace(
      queryParameters: {'page': '1', 'limit': '50'},
    );
    final response = await http.get(uri, headers: await _headers());
    final rows = _decode(response)['requests'] as List? ?? const [];
    final leads = rows
        .whereType<Map>()
        .map((row) => QuickRequestLead.fromJson(Map<String, dynamic>.from(row)))
        .toList();
    return leads.where((lead) {
      final classMatches = classGrade == null || classGrade.isEmpty ||
          lead.request.classGrade.toLowerCase() == classGrade.toLowerCase();
      final subjectMatches = subject == null || subject.isEmpty ||
          lead.request.subjects.any(
            (value) => value.toLowerCase() == subject.toLowerCase(),
          );
      return classMatches && subjectMatches;
    }).toList();
  }

  Future<List<QuickRequestAlert>> getAlerts() async {
    final response = await http.get(
      Uri.parse(ApiConfig.quickRequestAlerts),
      headers: await _headers(),
    );
    final rows = _decode(response)['alerts'] as List? ?? const [];
    return rows
        .whereType<Map>()
        .map((row) => QuickRequestAlert.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> markAlertRead(String alertId) async {
    final response = await http.patch(
      Uri.parse(ApiConfig.quickRequestAlertRead(alertId)),
      headers: await _headers(),
    );
    _decode(response);
  }

  Future<void> respond({
    required String requestId,
    required String action,
    String message = '',
  }) async {
    final response = await http.post(
      Uri.parse(ApiConfig.quickRequestRespond(requestId)),
      headers: await _headers(),
      body: jsonEncode({'action': action, 'message': message}),
    );
    _decode(response);
  }

  Future<ChatRoom> startChat(String requestId) async {
    final response = await http.post(
      Uri.parse(ApiConfig.quickRequestChat(requestId)),
      headers: await _headers(),
      body: jsonEncode(const {}),
    );
    final data = _decode(response);
    return ChatRoom.fromJson(Map<String, dynamic>.from(data['chat'] as Map));
  }

  Future<ChatRoom> acceptTeacher({
    required String requestId,
    required String teacherId,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConfig.quickRequestAcceptTeacher(requestId, teacherId)),
      headers: await _headers(),
      body: jsonEncode(const {}),
    );
    final data = _decode(response);
    return ChatRoom.fromJson(Map<String, dynamic>.from(data['chat'] as Map));
  }

  Future<void> closeRequest(String requestId) async {
    final response = await http.patch(
      Uri.parse(ApiConfig.quickRequestClose(requestId)),
      headers: await _headers(),
      body: jsonEncode(const {}),
    );
    _decode(response);
  }
}
