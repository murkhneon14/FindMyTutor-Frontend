import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api.dart';

class BoostService {
  static final BoostService _instance = BoostService._internal();
  factory BoostService() => _instance;

  late final Razorpay _razorpay;
  Function(PaymentSuccessResponse)? _onSuccess;
  Function(PaymentFailureResponse)? _onError;

  BoostService._internal() {
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse res) {
      _onSuccess?.call(res);
    });
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse res) {
      _onError?.call(res);
    });
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<Map<String, dynamic>> getPricing() async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.boostPricing),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return {
          'success': true,
          'pricing': data['pricing'] as Map<String, dynamic>,
        };
      }
      return {'success': false, 'error': data['message'] ?? 'Failed to load pricing'};
    } catch (e) {
      debugPrint('BoostService.getPricing error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getStatus() async {
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'error': 'Not authenticated'};
      }
      final response = await http.get(
        Uri.parse(ApiConfig.boostStatus),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'boost': data['boost']};
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Failed to fetch boost status',
      };
    } catch (e) {
      debugPrint('BoostService.getStatus error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Creates a Razorpay order for either a preset plan ('weekly' | 'monthly')
  /// or a custom radius/duration pair.
  Future<Map<String, dynamic>> createOrder({
    String? plan,
    int? radiusKm,
    int? durationDays,
  }) async {
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'error': 'Not authenticated'};
      }
      final body = <String, dynamic>{};
      if (plan != null) {
        body['plan'] = plan;
      } else {
        if (radiusKm != null) body['radiusKm'] = radiusKm;
        if (durationDays != null) body['durationDays'] = durationDays;
      }

      final response = await http.post(
        Uri.parse(ApiConfig.boostCreateOrder),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Failed to create boost order',
      };
    } catch (e) {
      debugPrint('BoostService.createOrder error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  void openCheckout({
    required String orderId,
    required int amount,
    required String razorpayKey,
    required String description,
    required String userEmail,
    required Function(PaymentSuccessResponse) onSuccess,
    required Function(PaymentFailureResponse) onError,
  }) {
    _onSuccess = onSuccess;
    _onError = onError;

    _razorpay.open({
      'key': razorpayKey,
      'order_id': orderId,
      'amount': amount,
      'currency': 'INR',
      'name': 'FindMyTutor Boost',
      'description': description,
      'prefill': {'email': userEmail, 'contact': ''},
      'theme': {'color': '#203C32'},
    });
  }

  Future<Map<String, dynamic>> verifyPayment({
    required String boostId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final token = await _getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'error': 'Not authenticated'};
      }
      final response = await http.post(
        Uri.parse(ApiConfig.boostVerify),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'boostId': boostId,
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        }),
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data['message'] ?? 'Failed to verify boost payment',
      };
    } catch (e) {
      debugPrint('BoostService.verifyPayment error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}
