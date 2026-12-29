import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/features.dart';
import '../../config/theme.dart';
import '../../services/boost_service.dart';
import '../../services/tutor_account_service.dart';
import '../subscription/subscription_screen.dart';

class TutorPaymentHubScreen extends StatefulWidget {
  const TutorPaymentHubScreen({super.key, this.initialTab = 0});

  /// 0 = Plans & Payments, 1 = Boost Profile, 2 = Alerts & Views.
  /// Where Boost is hidden, 1 opens Plans & Payments instead.
  final int initialTab;

  @override
  State<TutorPaymentHubScreen> createState() => _TutorPaymentHubScreenState();
}

class _TutorPaymentHubScreenState extends State<TutorPaymentHubScreen>
    with SingleTickerProviderStateMixin {
  final TutorAccountService _tutorService = TutorAccountService();
  final BoostService _boostService = BoostService();

  late TabController _tabController;
  bool _loading = true;
  String? _error;

  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _studentAlerts = [];
  bool _alertsLoading = false;
  Map<String, dynamic>? _profileViewsData;

  // Boost calculator state (₹55 / km / day)
  int _selectedRadiusKm = 1;
  int _selectedDays = 1;
  bool _boostProcessing = false;

  static const List<int> _allowedRadii = [1, 2, 3, 5, 10];
  static const int _pricePerKmPerDay = 55;

  @override
  void initState() {
    super.initState();
    final tab = widget.initialTab.clamp(0, 2);
    _tabController = TabController(
      length: boostPurchaseEnabled ? 3 : 2,
      vsync: this,
      initialIndex: boostPurchaseEnabled ? tab : (tab == 2 ? 1 : 0),
    );
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final overview = await _tutorService.getBillingOverview();
    if (!mounted) return;
    if (overview['success'] != true) {
      setState(() {
        _error = overview['error']?.toString() ?? 'Could not load tutor hub';
        _loading = false;
      });
      return;
    }

    setState(() {
      _overview = overview;
      _loading = false;
    });

    final alertsInfo = overview['studentAlerts'] as Map<String, dynamic>? ?? {};
    final viewsInfo = overview['profileViews'] as Map<String, dynamic>? ?? {};

    if (alertsInfo['enabled'] == true) {
      _loadStudentAlerts();
    }
    if (viewsInfo['visible'] == true) {
      _loadProfileViews();
    }
  }

  Future<void> _loadStudentAlerts() async {
    setState(() => _alertsLoading = true);
    final res = await _tutorService.getStudentAlerts();
    if (!mounted) return;
    setState(() {
      _alertsLoading = false;
      if (res['success'] == true && res['alerts'] is List) {
        _studentAlerts = (res['alerts'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    });
  }

  Future<void> _loadProfileViews() async {
    final res = await _tutorService.getProfileViews();
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() => _profileViewsData = res);
    }
  }

  Future<void> _startBoostCheckout() async {
    setState(() => _boostProcessing = true);
    final orderRes = await _boostService.createOrder(
      radiusKm: _selectedRadiusKm,
      durationDays: _selectedDays,
    );
    if (!mounted) return;
    if (orderRes['success'] != true) {
      setState(() => _boostProcessing = false);
      _showSnack(
        orderRes['error']?.toString() ?? 'Could not create boost order',
        isError: true,
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('user_email') ?? '';
    final boostId = orderRes['boostId'].toString();
    final orderId = orderRes['orderId'].toString();
    final amount = (orderRes['amount'] as num).toInt();
    final key = orderRes['key'].toString();

    _boostService.openCheckout(
      orderId: orderId,
      amount: amount,
      razorpayKey: key,
      description: 'Boost $_selectedRadiusKm km for $_selectedDays day(s)',
      userEmail: email,
      onSuccess: (res) async {
        final verified = await _boostService.verifyPayment(
          boostId: boostId,
          orderId: res.orderId ?? orderId,
          paymentId: res.paymentId ?? '',
          signature: res.signature ?? '',
        );
        if (!mounted) return;
        setState(() => _boostProcessing = false);
        _showSnack(
          verified['success'] == true
              ? (verified['message']?.toString() ?? 'Profile boosted!')
              : (verified['error']?.toString() ?? 'Verification failed'),
          isError: verified['success'] != true,
        );
        if (verified['success'] == true) {
          _loadAll();
        }
      },
      onError: (err) {
        if (!mounted) return;
        setState(() => _boostProcessing = false);
        _showSnack(err.message ?? 'Payment cancelled', isError: true);
      },
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.errorColor : AppTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tutor Payments & Perks'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            const Tab(text: 'Plans & Billing'),
            if (boostPurchaseEnabled) const Tab(text: 'Boost Profile'),
            const Tab(text: 'Alerts & Views'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadAll,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPlansAndBillingTab(),
                    if (boostPurchaseEnabled) _buildBoostTab(),
                    _buildAlertsAndViewsTab(),
                  ],
                ),
    );
  }

  Widget _buildPlansAndBillingTab() {
    final account = _overview['account'] as Map<String, dynamic>? ?? {};
    final currentPlan = (account['subscriptionPlan'] ?? 'none').toString();
    final isPremium = account['isPremium'] == true;
    final expiresAt = account['subscriptionExpiresAt']?.toString();
    final recent = _overview['recentPayments'] as Map<String, dynamic>? ?? {};
    final boosts = (recent['boosts'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPremium
                      ? '${currentPlan.toUpperCase()} PLAN ACTIVE'
                      : 'FREE ACCOUNT',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isPremium
                      ? 'Your subscription is active'
                      : 'Upgrade to unlock student alerts & leads',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (expiresAt != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Valid until: ${expiresAt.split('T').first}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SubscriptionScreen(),
                        ),
                      ).then((_) => _loadAll());
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primaryColor,
                    ),
                    child: Text(
                      isPremium
                          ? 'Manage / Upgrade Plan (₹49 / ₹99 / ₹149)'
                          : 'View Plans (₹49 · ₹99 · ₹149)',
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (boostPurchaseEnabled || boosts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Recent Boost Payments',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
          ],
          if (boosts.isEmpty && boostPurchaseEnabled)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No boost payments yet.'),
              ),
            )
          else
            ...boosts.map(
              (b) => Card(
                child: ListTile(
                  leading: const Icon(Icons.rocket_launch_rounded),
                  title: Text(
                    '${b['radiusKm']} km · ${b['durationDays']} day(s)',
                  ),
                  subtitle: Text(
                    'Status: ${b['status']} • ${b['createdAt'].toString().split('T').first}',
                  ),
                  trailing: Text(
                    '₹${b['totalAmount']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBoostTab() {
    final boostInfo = _overview['boost'] as Map<String, dynamic>? ?? {};
    final activeBoost = boostInfo['activeBoost'] as Map<String, dynamic>?;
    final totalPrice = _selectedRadiusKm * _selectedDays * _pricePerKmPerDay;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (activeBoost != null)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.withOpacity(0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.rocket_launch_rounded, color: Colors.red),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Profile Boost Active',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                        Text(
                          '${activeBoost['radiusKm']} km radius until ${activeBoost['expiresAt'].toString().split('T').first}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.rocket_launch_rounded,
                        color: Color(0xFFD93829),
                      ),
                      const SizedBox(width: 8),
                      // Expanded lets the title wrap on narrow screens instead
                      // of overflowing the card.
                      Expanded(
                        child: Text(
                          'Boost My Profile (₹55 / km / day)',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Separate from subscription. Highlight your profile with a red BOOSTED badge at the top of nearby search results.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Boost Radius',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _allowedRadii.map((km) {
                      final selected = _selectedRadiusKm == km;
                      return ChoiceChip(
                        label: Text('$km km (₹${km * _pricePerKmPerDay}/day)'),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedRadiusKm = km),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Duration (Days)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '$_selectedDays day(s)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: _selectedDays.toDouble(),
                    min: 1,
                    max: 30,
                    divisions: 29,
                    label: '$_selectedDays day(s)',
                    onChanged: (v) =>
                        setState(() => _selectedDays = v.round()),
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$_selectedRadiusKm km × $_selectedDays day(s) × ₹$_pricePerKmPerDay',
                      ),
                      Text(
                        '₹$totalPrice',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD93829),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (activeBoost != null || _boostProcessing)
                          ? null
                          : _startBoostCheckout,
                      icon: _boostProcessing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.payment),
                      label: Text(
                        activeBoost != null
                            ? 'Boost Already Active'
                            : 'Pay ₹$totalPrice & Boost Now',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD93829),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertsAndViewsTab() {
    final viewsInfo = _overview['profileViews'] as Map<String, dynamic>? ?? {};
    final alertsInfo = _overview['studentAlerts'] as Map<String, dynamic>? ?? {};
    final viewsVisible = viewsInfo['visible'] == true;
    final alertsEnabled = alertsInfo['enabled'] == true;
    final alertRadius = alertsInfo['radiusKm'] ?? 0;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.visibility_outlined, color: Colors.deepPurple),
                      const SizedBox(width: 8),
                      Text(
                        'Profile Views (Pro Plan)',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (viewsVisible) ...[
                    Text(
                      '${_profileViewsData?['totalViews'] ?? viewsInfo['count'] ?? 0}',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),
                    const Text('Total unique daily profile views'),
                  ] else ...[
                    const Text(
                      'Upgrade to the Pro Plan (₹149/month) to see how many students and parents viewed your profile.',
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const SubscriptionScreen(initialPlanTier: 'pro'),
                        ),
                      ).then((_) => _loadAll()),
                      child: const Text('Upgrade to Pro (₹149/mo)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_outlined, color: Colors.teal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          alertsEnabled
                              ? 'New Student Alerts ($alertRadius km radius)'
                              : 'Advanced New Student Alerts',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!alertsEnabled) ...[
                    const Text(
                      'Available on Growth Plan (20 km, ₹99/mo) and Pro Plan (50 km, ₹149/mo).',
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SubscriptionScreen(
                            initialPlanTier: 'growth',
                          ),
                        ),
                      ).then((_) => _loadAll()),
                      child: const Text('Upgrade to Growth / Pro'),
                    ),
                  ] else if (_alertsLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_studentAlerts.isEmpty)
                    const Text('No nearby new student alerts yet.')
                  else
                    ..._studentAlerts.map((alert) {
                      final isRead = alert['readAt'] != null;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          isRead
                              ? Icons.mark_email_read_outlined
                              : Icons.fiber_new,
                          color: isRead ? Colors.grey : Colors.teal,
                        ),
                        title: Text(alert['studentName']?.toString() ?? 'New Student'),
                        subtitle: Text(
                          '${alert['classGrade'] ?? 'Student'} • ${alert['distanceKm']} km away',
                        ),
                        onTap: () async {
                          final id = alert['_id']?.toString();
                          if (id != null && !isRead) {
                            await _tutorService.markStudentAlertRead(id);
                            _loadStudentAlerts();
                          }
                        },
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
