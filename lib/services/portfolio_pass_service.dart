import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api.dart';

/// Razorpay checkout for the Space Portfolio Pass.
///
/// The backend must create a ₹149 monthly order and grant the pass only after
/// verifying the Razorpay signature.
class PortfolioPassService {
  PortfolioPassService() {
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (response) {
        _onSuccess?.call(response);
      })
      ..on(Razorpay.EVENT_PAYMENT_ERROR, (response) {
        _onError?.call(response);
      });
  }

  late final Razorpay _razorpay;
  Function(PaymentSuccessResponse)? _onSuccess;
  Function(PaymentFailureResponse)? _onError;

  Future<Map<String, dynamic>> createOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'error': 'Please sign in to continue.'};
      }
      final response = await http
          .post(
            Uri.parse(ApiConfig.portfolioPassCreateOrder),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'plan': 'monthly', 'product': 'portfolio_pass'}),
          )
          .timeout(const Duration(seconds: 20));
      final data = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          data is Map<String, dynamic> &&
          data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data is Map
            ? (data['message'] ?? 'Could not start Portfolio Pass checkout')
                  .toString()
            : 'Could not start Portfolio Pass checkout',
      };
    } catch (error) {
      debugPrint('PortfolioPassService.createOrder failed: $error');
      return {
        'success': false,
        'error': 'Portfolio Pass checkout is unavailable right now.',
      };
    }
  }

  void openCheckout({
    required String orderId,
    required int amount,
    required String razorpayKey,
    required String userName,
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
      'name': 'FindMyTutor',
      'description': 'Portfolio Pass · 1 month',
      'prefill': {'name': userName, 'email': userEmail},
      'theme': {'color': '#203C32'},
    });
  }

  Future<Map<String, dynamic>> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null || token.isEmpty) {
        return {'success': false, 'error': 'Please sign in again.'};
      }
      final response = await http
          .post(
            Uri.parse(ApiConfig.portfolioPassVerify),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'razorpay_order_id': orderId,
              'razorpay_payment_id': paymentId,
              'razorpay_signature': signature,
            }),
          )
          .timeout(const Duration(seconds: 25));
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          data is Map<String, dynamic> &&
          data['success'] == true) {
        return data;
      }
      return {
        'success': false,
        'error': data is Map
            ? (data['message'] ?? 'Payment verification failed').toString()
            : 'Payment verification failed',
      };
    } catch (error) {
      debugPrint('PortfolioPassService.verifyPayment failed: $error');
      return {
        'success': false,
        'error': 'Could not confirm payment. Please contact support.',
      };
    }
  }

  void dispose() => _razorpay.clear();
}
