import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api.dart';

class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();
  factory SubscriptionService() => _instance;
  SubscriptionService._internal();

  static const List<Map<String, dynamic>> defaultPlans = [
    {
      'tier': 'beginners',
      'name': 'Beginners Plan',
      'priceInr': 49,
      'amountPaise': 4900,
      'durationDays': 30,
      'studentAlertRadiusKm': 0,
      'freeAdDays': 0,
      'quickRequestAccess': true,
      'profileViewsVisible': false,
      'features': [
        'Entry-level subscription plan',
        'Receive relevant student leads through Quick Request Panel',
      ],
    },
    {
      'tier': 'growth',
      'name': 'Growth Plan',
      'priceInr': 99,
      'amountPaise': 9900,
      'durationDays': 30,
      'studentAlertRadiusKm': 20,
      'freeAdDays': 2,
      'quickRequestAccess': true,
      'profileViewsVisible': false,
      'features': [
        'Advanced new student alerts within 20 km radius',
        'Receive relevant student leads through Quick Request Panel',
        'Two days of free advertisement on the platform',
      ],
    },
    {
      'tier': 'pro',
      'name': 'Pro Plan',
      'priceInr': 149,
      'amountPaise': 14900,
      'durationDays': 30,
      'studentAlertRadiusKm': 50,
      'freeAdDays': 7,
      'quickRequestAccess': true,
      'profileViewsVisible': true,
      'features': [
        'Advanced new student alerts within 50 km radius',
        'One week of free advertisement on the platform',
        'Access to Quick Request Panel for one month',
        'View the number of people who viewed your profile',
      ],
    },
  ];

  late Razorpay _razorpay;
  Function(PaymentSuccessResponse)? _onPaymentSuccess;
  Function(PaymentFailureResponse)? _onPaymentError;

  void initialize() {
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  void dispose() {
    _razorpay.clear();
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    if (_onPaymentSuccess != null) {
      _onPaymentSuccess!(response);
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (_onPaymentError != null) {
      _onPaymentError!(response);
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    print('External Wallet: ${response.walletName}');
  }

  /// Fetch available subscription tiers from backend with built-in fallback.
  Future<List<Map<String, dynamic>>> getPlans() async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.subscriptionPlans),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final plans = data['plans'];
        if (plans is List && plans.isNotEmpty) {
          return plans
              .whereType<Map>()
              .map((p) => Map<String, dynamic>.from(p))
              .toList();
        }
      }
    } catch (e) {
      print('⚠️ Using default plans (fetch failed: $e)');
    }
    return defaultPlans.map((p) => Map<String, dynamic>.from(p)).toList();
  }

  // Create a one-time payment order (not a subscription)
  Future<Map<String, dynamic>> createOrder(
    String userId, {
    String planType = 'beginners',
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.subscriptionCreate),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'userId': userId, 'planType': planType}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception('Failed to create payment order');
      }
    } catch (e) {
      throw Exception('Error creating payment order: $e');
    }
  }

  // Open Razorpay checkout for one-time payment (order-based)
  void openCheckout({
    required String orderId,
    required int amount,
    required String userEmail,
    required String userName,
    required String razorpayKey,
    String description = '30 Days Premium Access',
    required Function(PaymentSuccessResponse) onSuccess,
    required Function(PaymentFailureResponse) onError,
  }) {
    _onPaymentSuccess = onSuccess;
    _onPaymentError = onError;

    var options = {
      'key': razorpayKey,
      'order_id': orderId,
      'amount': amount,
      'currency': 'INR',
      'name': 'FindMyTutor Premium',
      'description': description,
      'prefill': {'email': userEmail, 'contact': ''},
      'theme': {'color': '#2E7D32'},
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      print('❌ Error opening Razorpay: $e');
    }
  }

  // Verify one-time payment with retry logic
  Future<bool> verifyPayment({
    required String userId,
    required String orderId,
    required String paymentId,
    required String signature,
    String? planType,
    int maxRetries = 3,
  }) async {
    int attempt = 0;

    while (attempt < maxRetries) {
      try {
        attempt++;
        if (userId.isEmpty ||
            orderId.isEmpty ||
            paymentId.isEmpty ||
            signature.isEmpty) {
          return false;
        }

        final requestBody = {
          'userId': userId,
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
          if (planType != null) 'planType': planType,
        };

        final response = await http
            .post(
              Uri.parse(ApiConfig.subscriptionVerify),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(requestBody),
            )
            .timeout(
              const Duration(seconds: 30),
              onTimeout: () {
                throw Exception('Verification request timed out');
              },
            );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('isPremium', true);
            if (data['planTier'] != null) {
              await prefs.setString(
                'subscriptionPlan',
                data['planTier'].toString(),
              );
            }
            if (data['freeAdCreditsDays'] != null) {
              await prefs.setInt(
                'freeAdCreditsDays',
                (data['freeAdCreditsDays'] as num).toInt(),
              );
            }

            await Future.delayed(const Duration(milliseconds: 500));
            try {
              await getSubscriptionStatus(userId);
            } catch (_) {}

            return true;
          } else {
            if (data['message']?.toString().toLowerCase().contains(
                      'already verified',
                    ) ==
                true) {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('isPremium', true);
              return true;
            }
          }
        } else if (response.statusCode == 400 || response.statusCode == 404) {
          return false;
        } else {
          if (attempt < maxRetries) {
            await Future.delayed(Duration(seconds: attempt * 2));
            continue;
          }
        }
      } catch (e) {
        if (e.toString().contains('SocketException') ||
            e.toString().contains('TimeoutException') ||
            e.toString().contains('timed out')) {
          if (attempt < maxRetries) {
            await Future.delayed(Duration(seconds: attempt * 2));
            continue;
          }
        }
        return false;
      }
    }

    return false;
  }

  // Get subscription status
  Future<Map<String, dynamic>> getSubscriptionStatus(String userId) async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.subscriptionStatus(userId)),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () {
              throw Exception('Request timed out');
            },
          );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final prefs = await SharedPreferences.getInstance();
        final serverIsPremium = data['isPremium'] ?? false;
        await prefs.setBool('isPremium', serverIsPremium);
        if (data['subscriptionPlan'] != null) {
          await prefs.setString(
            'subscriptionPlan',
            data['subscriptionPlan'].toString(),
          );
        }
        if (data['freeAdCreditsDays'] != null) {
          await prefs.setInt(
            'freeAdCreditsDays',
            (data['freeAdCreditsDays'] as num).toInt(),
          );
        }
        return data;
      } else {
        throw Exception('Failed to get subscription status');
      }
    } catch (e) {
      throw Exception('Error getting subscription status: $e');
    }
  }

  Future<bool> isPremiumUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('isPremium') ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<String> getCachedPlanTier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('subscriptionPlan') ?? 'none';
    } catch (_) {
      return 'none';
    }
  }
}
