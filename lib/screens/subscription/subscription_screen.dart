import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/features.dart';
import '../../models/subscription_model.dart';
import '../../services/apple_purchase_service.dart';
import '../../services/subscription_service.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({
    super.key,
    this.initialPlanTier,
    this.applePurchases,
  });

  final String? initialPlanTier;

  /// Replaces the App Store in tests.
  final ApplePurchaseService? applePurchases;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final SubscriptionService _subscriptionService = SubscriptionService();
  bool _isLoading = false;
  bool _isPremium = false;
  String _currentPlanTier = 'none';
  SubscriptionModel? _subscription;
  String? _userId;
  List<Map<String, dynamic>> _plans = SubscriptionService.defaultPlans;
  late String _selectedTier;
  Map<String, String> _applePrices = {};
  late final ApplePurchaseService _applePurchases =
      widget.applePurchases ?? ApplePurchaseService.instance;

  static const Color _themeGreen = Color(0xFF2E7D32);

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.initialPlanTier ?? 'growth';
    if (!useApplePurchases) _subscriptionService.initialize();
    _loadData();
  }

  @override
  void dispose() {
    if (!useApplePurchases) _subscriptionService.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      _userId = prefs.getString('user_id');

      final plans = await _subscriptionService.getPlans();
      if (mounted) {
        setState(() => _plans = plans);
      }
      if (useApplePurchases) {
        final prices = await _applePurchases.loadPrices(
          ApplePurchaseService.planProducts.values.toSet(),
        );
        if (mounted) setState(() => _applePrices = prices);
      }

      if (_userId != null) {
        final status = await _subscriptionService.getSubscriptionStatus(
          _userId!,
        );
        if (!mounted) return;
        setState(() {
          _isPremium = status['isPremium'] ?? false;
          _currentPlanTier =
              (status['subscriptionPlan'] ??
                      (_isPremium ? 'beginners' : 'none'))
                  .toString();
          if (status['subscription'] != null) {
            _subscription = SubscriptionModel.fromJson(status['subscription']);
          }
          if (_isPremium &&
              _currentPlanTier == 'beginners' &&
              widget.initialPlanTier == null) {
            _selectedTier = 'growth';
          }
          _selectedTier = _selectedPlan['tier'].toString();
        });
      }
    } catch (_) {
      if (mounted) _showError('Failed to load subscription status');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic> get _selectedPlan => _plans.firstWhere(
    (p) => p['tier'] == _selectedTier,
    orElse: () => _plans.first,
  );

  /// The App Store's own price on iOS, the rupee price elsewhere.
  String _priceOf(Map<String, dynamic> plan) =>
      _applePrices[ApplePurchaseService.planProducts[plan['tier']]] ??
      '₹${plan['priceInr']}';

  Future<void> _buyWithApple(Map<String, dynamic> plan) async {
    final productId = ApplePurchaseService.planProducts[plan['tier']];
    if (productId == null) {
      _showError('This plan isn\'t available on the App Store.');
      return;
    }
    setState(() => _isLoading = true);
    final result = await _applePurchases.buy(productId);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result.isSuccess) {
      await _loadData();
      if (mounted) _showSuccess('${plan['name']} activated for 30 days!');
    } else if (result.message != null) {
      _showError(result.message!);
    }
  }

  Future<void> _buySelectedPlan() async {
    if (_userId == null) {
      _showError('User not found. Please login again.');
      return;
    }

    final plan = _selectedPlan;
    if (useApplePurchases) return _buyWithApple(plan);
    final planTier = plan['tier'].toString();
    final planName = plan['name'].toString();
    final priceInr = plan['priceInr'];

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final userEmail = prefs.getString('user_email') ?? '';
      final userName = prefs.getString('user_name') ?? '';

      final result = await _subscriptionService.createOrder(
        _userId!,
        planType: planTier,
      );

      if (result['success'] == true) {
        final orderId = result['orderId']?.toString() ?? '';
        final amount = (result['amount'] as num).toInt();
        final razorpayKey = result['key']?.toString() ?? '';

        if (orderId.isEmpty || razorpayKey.isEmpty) {
          _showError('Invalid payment order received from server');
          setState(() => _isLoading = false);
          return;
        }

        _subscriptionService.openCheckout(
          orderId: orderId,
          amount: amount,
          userEmail: userEmail,
          userName: userName,
          razorpayKey: razorpayKey,
          description: '$planName (₹$priceInr / 30 days)',
          onSuccess: (PaymentSuccessResponse response) async {
            if (!mounted) return;
            setState(() => _isLoading = true);
            try {
              if ((response.paymentId ?? '').isEmpty ||
                  (response.signature ?? '').isEmpty) {
                setState(() => _isLoading = false);
                _showError('Incomplete payment confirmation.');
                return;
              }
              final verified = await _subscriptionService.verifyPayment(
                userId: _userId!,
                orderId: response.orderId ?? orderId,
                paymentId: response.paymentId!,
                signature: response.signature!,
                planType: planTier,
              );
              if (!mounted) return;
              setState(() => _isLoading = false);
              if (verified) {
                await _loadData();
                _showSuccess('$planName activated for 30 days!');
              } else {
                _showError(
                  'Payment received but verification failed. Payment ID: ${response.paymentId}',
                );
              }
            } catch (e) {
              if (!mounted) return;
              setState(() => _isLoading = false);
              _showError('Verification error: $e');
            }
          },
          onError: (PaymentFailureResponse response) {
            if (!mounted) return;
            setState(() => _isLoading = false);
            _showError('Payment failed: ${response.message}');
          },
        );
      } else {
        setState(() => _isLoading = false);
        _showError('Failed to create payment order');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showError('Error: $e');
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final selectedPlan = _selectedPlan;
    final selectedPrice = _priceOf(selectedPlan);
    final selectedName = selectedPlan['name'];
    final isSameActivePlan = _isPremium && _currentPlanTier == _selectedTier;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Subscription Plans'),
        backgroundColor: _themeGreen,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: !_isLoading
          ? Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomPadding),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _buySelectedPlan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themeGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: Text(
                    isSameActivePlan
                        ? 'Extend $selectedName (+30 days) · $selectedPrice'
                        : '${_isPremium ? 'Switch / Upgrade to' : 'Subscribe'} $selectedName · $selectedPrice',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _themeGreen))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_isPremium) _buildActiveSummaryCard(),
                const Text(
                  'Choose Your Plan',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  useApplePurchases
                      ? 'One-time 30-day plans • No auto-renewal'
                      : 'One-time 30-day plans powered by Razorpay • No auto-renewal',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                ..._plans.map(_buildPlanCard),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.shield_outlined, color: Colors.blue, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          useApplePurchases
                              ? 'Payment is charged to your Apple Account.'
                              : 'Payments secured by Razorpay. No card details stored.',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildActiveSummaryCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF43A047)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified, color: Colors.amber, size: 26),
              const SizedBox(width: 10),
              Text(
                _subscription?.displayPlanName ??
                    '${_currentPlanTier.toUpperCase()} PLAN',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_subscription != null)
            Text(
              'Valid until ${_formatDate(_subscription!.endDate)} (${_subscription!.daysRemaining} days left)',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(Map<String, dynamic> plan) {
    final tier = plan['tier'].toString();
    final name = plan['name'].toString();
    final price = _priceOf(plan);
    final features = (plan['features'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        // Free advertisement credits were dropped from the plans; hide the
        // line even if the server's plan list still includes it.
        .where((f) => !f.toLowerCase().contains('advertisement'))
        .toList();
    final isSelected = _selectedTier == tier;
    final isCurrent = _isPremium && _currentPlanTier == tier;

    final Color accent = switch (tier) {
      'pro' => const Color(0xFF6D28D9),
      'growth' => const Color(0xFF0284C7),
      _ => _themeGreen,
    };

    final String? tag = isCurrent
        ? 'ACTIVE'
        : tier == 'pro'
            ? 'BEST VALUE'
            : tier == 'growth'
                ? 'POPULAR'
                : null;

    return GestureDetector(
      onTap: () => setState(() => _selectedTier = tier),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withOpacity(0.08)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? accent : Colors.grey.withOpacity(0.25),
            width: isSelected ? 2.2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected ? accent : Colors.grey,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (tag != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  price,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '/ month (30 days)',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(f, style: const TextStyle(fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';
}
