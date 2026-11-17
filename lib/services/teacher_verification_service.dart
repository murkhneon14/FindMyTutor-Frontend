import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api.dart';
import '../models/teacher_verification_model.dart';

class TeacherVerificationService {
  static final TeacherVerificationService _instance =
      TeacherVerificationService._internal();
  factory TeacherVerificationService() => _instance;
  TeacherVerificationService._internal();

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  /// Fetch current verification status
  Future<Map<String, dynamic>> getStatus() async {
    try {
      final token = await _getToken();
      if (token == null) return {'success': false, 'error': 'Not authenticated'};

      final response = await http.get(
        Uri.parse(ApiConfig.teacherVerificationStatus),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        final verification =
            TeacherVerification.fromJson(data['verification'] as Map<String, dynamic>);
        return {'success': true, 'verification': verification};
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Failed to fetch status',
      };
    } catch (e) {
      debugPrint('TeacherVerificationService.getStatus error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Upload a document (raw bytes)
  Future<Map<String, dynamic>> uploadDocument({
    required String documentType,
    required File file,
    required String contentType,
  }) async {
    try {
      final token = await _getToken();
      if (token == null) return {'success': false, 'error': 'Not authenticated'};

      final bytes = await file.readAsBytes();
      final fileName = file.path.split(Platform.pathSeparator).last;

      final request = http.Request(
        'PUT',
        Uri.parse(ApiConfig.teacherVerificationUpload(documentType)),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.headers['Content-Type'] = contentType;
      request.headers['X-File-Name'] = fileName;
      request.bodyBytes = bytes;

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['success'] == true) {
        final verification =
            TeacherVerification.fromJson(data['verification'] as Map<String, dynamic>);
        return {'success': true, 'verification': verification};
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Upload failed',
      };
    } catch (e) {
      debugPrint('TeacherVerificationService.uploadDocument error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Submit verification for review
  Future<Map<String, dynamic>> submit() async {
    try {
      final token = await _getToken();
      if (token == null) return {'success': false, 'error': 'Not authenticated'};

      final response = await http.post(
        Uri.parse(ApiConfig.teacherVerificationSubmit),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        final verification =
            TeacherVerification.fromJson(data['verification'] as Map<String, dynamic>);
        return {'success': true, 'verification': verification, 'message': data['message']};
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Submission failed',
      };
    } catch (e) {
      debugPrint('TeacherVerificationService.submit error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}
