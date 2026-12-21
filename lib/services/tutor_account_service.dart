import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api.dart';

class TutorAccountService {
  static final TutorAccountService _instance = TutorAccountService._internal();
  factory TutorAccountService() => _instance;
  TutorAccountService._internal();

  Future<Map<String, String>> _authHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) {
      throw Exception('Please sign in again.');
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<Map<String, dynamic>> getBillingOverview() async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.tutorBillingOverview),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Failed to fetch billing overview',
      };
    } catch (e) {
      debugPrint('TutorAccountService.getBillingOverview error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getProfileViews() async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.tutorProfileViews),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'upgradeRequired': data['upgradeRequired'] == true,
        'error': data['message'] ?? 'Pro plan required',
      };
    } catch (e) {
      debugPrint('TutorAccountService.getProfileViews error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getStudentAlerts({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final uri = Uri.parse(ApiConfig.tutorStudentAlerts).replace(
        queryParameters: {'page': '$page', 'limit': '$limit'},
      );
      final response = await http
          .get(uri, headers: await _authHeaders())
          .timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'upgradeRequired': data['upgradeRequired'] == true,
        'error': data['message'] ?? 'Growth or Pro plan required',
      };
    } catch (e) {
      debugPrint('TutorAccountService.getStudentAlerts error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<bool> markStudentAlertRead(String alertId) async {
    try {
      final response = await http
          .patch(
            Uri.parse(ApiConfig.tutorStudentAlertRead(alertId)),
            headers: await _authHeaders(),
          )
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('TutorAccountService.markStudentAlertRead error: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> redeemFreeAd({
    required String title,
    String description = '',
    required String imageUrl,
    String linkUrl = '',
    required String state,
    required int days,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiConfig.tutorRedeemAd),
            headers: await _authHeaders(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'imageUrl': imageUrl,
              'linkUrl': linkUrl,
              'state': state,
              'days': days,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Could not publish advertisement',
      };
    } catch (e) {
      debugPrint('TutorAccountService.redeemFreeAd error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}
