import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math' as math;
import '../../config/theme.dart';
import '../../models/subject.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/location_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api.dart';
import '../../services/chat_service.dart';
import '../../models/chat_room.dart';
import '../chat_screen.dart';
import '../../services/subscription_service.dart';
import '../subscription/subscription_screen.dart';
import 'notifications_bottom_sheet.dart';
import '../../services/notification_storage_service.dart';
import '../../services/banner_service.dart';
import '../../services/app_cache.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/location_drift_banner.dart';
import '../../widgets/glossy_3d_button.dart';
import '../../models/teacher_verification_model.dart';
import '../../services/teacher_verification_service.dart';
import 'teacher_verification_screen.dart';
import 'study_shelf_books.dart';
import 'study_book_reader_screen.dart';
import 'study_newspaper_card.dart';
import 'study_playlist_carousel.dart';
import 'quick_request_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.onOpenQuickRequests});

  /// Switches to the Quick Request tab in the nav bar. When null (Explore
  /// shown on its own), the panel opens as a separate screen instead.
  final void Function(String role)? onOpenQuickRequests;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const Color _royalNavy = Color(0xFF3B1017);
  static const Color _royalPlum = Color(0xFF8E202B);
  static const Color _royalGold = Color(0xFFE8C66E);
  static const Color _royalCanvas = Color(0xFFFFF8F1);

  late TabController _tabController;
  late PageController _bannerController;
  late AnimationController _lightsController;
  final TextEditingController _searchController = TextEditingController();
  final ChatService _chatService = ChatService();
  Position? _currentLocation;
  bool _isLoadingLocation = false;
  bool _isSearching = false;
  List<dynamic> _searchResults = [];
  List<String> _selectedSubjects = []; // Changed to support multiple subjects
  List<String> _selectedPreferredClasses =
      []; // Filter by preferred classes/grades
  String? _selectedGender; // Filter by gender (for students searching teachers)
  final TextEditingController _minFeeFilterController = TextEditingController();
  final TextEditingController _maxFeeFilterController = TextEditingController();
  double _searchRadius = 5.0; // km
  String? _currentUserId;
  String? _currentUserName;
  String? _userRole; // Track user role (teacher/student)
  final List<Map<String, dynamic>> _featuredProfiles = [];
  bool _loadingFeaturedProfiles = false;
  bool _hasPremiumAccess = false;
  TeacherVerification? _teacherVerification;
  String? _teacherVerificationStatus;
  bool _isTeacherVerificationBannerDismissed = false;
  int _currentBannerPage = 0;
  int _unreadNotificationCount = 0;
  List<Map<String, dynamic>> _liveBanners = [];
  bool _isLoadingBanners = false;
  String? _selectedStateForBanner;
  List<dynamic>? _storedProfileCoordinates; // GeoJSON [lon, lat] from profile
  final List<String> _indianStates = [
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chhattisgarh',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
    'Delhi',
    'Jammu and Kashmir',
  ];

  final List<Subject> _subjects = [
    Subject(
      name: 'Mathematics',
      imageUrl:
          'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800',
      tutorCount: 245,
      color: const Color(0xFF6366F1),
    ),
    Subject(
      name: 'History',
      imageUrl:
          'https://images.unsplash.com/photo-1461360370896-922624d12aa1?w=800',
      tutorCount: 189,
      color: const Color(0xFFEC4899),
    ),
    Subject(
      name: 'Science',
      imageUrl:
          'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800',
      tutorCount: 312,
      color: const Color(0xFF10B981),
    ),
    Subject(
      name: 'English',
      imageUrl:
          'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=800',
      tutorCount: 198,
      color: const Color(0xFFF59E0B),
    ),
    Subject(
      name: 'Physics',
      imageUrl:
          'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=800',
      tutorCount: 156,
      color: const Color(0xFF8B5CF6),
    ),
    Subject(
      name: 'Chemistry',
      imageUrl:
          'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=800',
      tutorCount: 143,
      color: const Color(0xFF06B6D4),
    ),
    Subject(
      name: 'Biology',
      imageUrl:
          'https://images.unsplash.com/photo-1530026405186-ed1f139313f8?w=800',
      tutorCount: 138,
      color: const Color(0xFF4CAF50),
    ),
    Subject(
      name: 'Geography',
      imageUrl:
          'https://images.unsplash.com/photo-1524661135-423995f22d0b?w=800',
      tutorCount: 128,
      color: const Color(0xFF14B8A6),
    ),
    Subject(
      name: 'Hindi',
      imageUrl:
          'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=800',
      tutorCount: 167,
      color: const Color(0xFFEF4444),
    ),
    Subject(
      name: 'Political Science',
      imageUrl:
          'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=800',
      tutorCount: 134,
      color: const Color(0xFF7C3AED),
    ),
    Subject(
      name: 'Business Studies',
      imageUrl:
          'https://images.unsplash.com/photo-1460925895917-afdab827c52f?w=800',
      tutorCount: 178,
      color: const Color(0xFF059669),
    ),
    Subject(
      name: 'Accountancy',
      imageUrl:
          'https://images.unsplash.com/photo-1554224155-6726b3ff858f?w=800',
      tutorCount: 152,
      color: const Color(0xFFDC2626),
    ),
    Subject(
      name: 'Economics',
      imageUrl:
          'https://images.unsplash.com/photo-1551288049-bebda4e38f71?w=800',
      tutorCount: 165,
      color: const Color(0xFFF97316),
    ),
    Subject(
      name: 'Music Lessons',
      imageUrl:
          'https://images.unsplash.com/photo-1511379938547-c1f69419868d?w=800',
      tutorCount: 98,
      color: const Color(0xFFE91E63),
    ),
    Subject(
      name: 'Baking Lessons',
      imageUrl:
          'https://images.unsplash.com/photo-1556909212-d5b604d0c90d?w=800',
      tutorCount: 76,
      color: const Color(0xFF795548),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _bannerController = PageController(viewportFraction: 0.9);
    _lightsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    // Show the banners from the splash preload / last launch right away;
    // fresh ones replace them quietly once they arrive.
    _liveBanners = List.of(AppCache.instance.banners);
    if (_liveBanners.isEmpty) {
      AppCache.instance.loadSaved().then((_) {
        if (mounted && _liveBanners.isEmpty &&
            AppCache.instance.banners.isNotEmpty) {
          setState(() => _liveBanners = List.of(AppCache.instance.banners));
          _startAutoScroll();
        }
      });
    }
    _getCurrentLocation();
    _loadCurrentUser();
    _loadPremiumStatus();
    _loadUnreadNotificationCount();
    _startAutoScroll();
  }

  void _startAutoScroll() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _bannerController.hasClients && _liveBanners.isNotEmpty) {
        final count = _liveBanners.length;
        final nextPage = (_currentBannerPage + 1) % count;
        _bannerController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
        _currentBannerPage = nextPage;
        _startAutoScroll();
      }
    });
  }

  Future<void> _loadCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    String? userId = prefs.getString('user_id');
    String? userName = prefs.getString('user_name');
    String? userRole = prefs.getString('user_role');

    // Fetch profile from API when we have token (to get correct role including teacherProfile)
    final token = prefs.getString('auth_token');
    if (token != null) {
      try {
        // Shared/cached with splash, Spaces and Account.
        final response = await AppCache.instance.getMe(token);

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final user = data['user'] ?? data;

          userId = user['_id']?.toString() ?? user['id']?.toString();
          userName = user['name']?.toString();
          final userEmail = user['email']?.toString();
          userRole = user['role']?.toString();

          // If user has teacherProfile, treat as teacher for search section
          final teacherProfile = user['teacherProfile'];
          if (teacherProfile != null &&
              teacherProfile is Map &&
              teacherProfile.isNotEmpty) {
            userRole = 'teacher';
            _teacherVerificationStatus = teacherProfile['verificationStatus']
                ?.toString();
            // Extract stored location coordinates for drift check
            final coords = teacherProfile['location']?['coordinates'];
            if (coords is List && coords.length == 2) {
              if (mounted) setState(() => _storedProfileCoordinates = coords);
            }
          } else {
            // Student profile
            final studentProfile = user['studentProfile'];
            if (studentProfile != null && studentProfile is Map) {
              final coords = studentProfile['location']?['coordinates'];
              if (coords is List && coords.length == 2) {
                if (mounted) setState(() => _storedProfileCoordinates = coords);
              }
            }
          }

          // Save to SharedPreferences for future use
          if (userId != null) await prefs.setString('user_id', userId);
          if (userName != null) await prefs.setString('user_name', userName);
          if (userEmail != null) await prefs.setString('user_email', userEmail);
          if (userRole != null) await prefs.setString('user_role', userRole);

          print(
            '✅ Fetched and saved user data: ID=$userId, Name=$userName, Role=$userRole',
          );
        } else {
          print('❌ Error fetching profile: HTTP ${response.statusCode}');
        }
      } catch (e) {
        print('❌ Error fetching profile: $e');
        // Continue with cached data if available
      }
    }

    // Always set the state with the loaded or fetched data
    if (mounted) {
      setState(() {
        _currentUserId = userId;
        _currentUserName = userName;
        _userRole = userRole;
      });
    }

    print('User role loaded: $_userRole');
    if (userRole == 'teacher') {
      _loadTeacherVerificationStatus();
    }
    if (_currentLocation != null) _loadFeaturedProfiles();
  }

  Future<void> _loadFeaturedProfiles() async {
    if (_userRole == null ||
        _currentLocation == null ||
        _loadingFeaturedProfiles) {
      return;
    }

    _loadingFeaturedProfiles = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token == null) return;

      final isTeacher = _userRole == 'teacher';
      final response = await http
          .post(
            Uri.parse(
              isTeacher ? ApiConfig.nearbyStudents : ApiConfig.nearbyTeachers,
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'latitude': _currentLocation!.latitude,
              'longitude': _currentLocation!.longitude,
              'radius': 25,
              'page': 1,
              'limit': 40,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200 || response.body.trim().startsWith('<')) {
        return;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rawProfiles = isTeacher
          ? data['students'] ?? const []
          : data['tutors'] ?? data['teachers'] ?? const [];
      if (rawProfiles is! List) return;

      final profiles = rawProfiles
          .whereType<Map>()
          .map((teacher) => Map<String, dynamic>.from(teacher))
          .where(_isUserPremium)
          .toList();
      if (!mounted) return;
      setState(() {
        _featuredProfiles
          ..clear()
          ..addAll(profiles.take(12));
      });
    } catch (e) {
      debugPrint('Featured premium profile load failed: $e');
    } finally {
      if (mounted) setState(() => _loadingFeaturedProfiles = false);
    }
  }

  Future<void> _loadPremiumStatus() async {
    final isPremium = await SubscriptionService().isPremiumUser();
    if (mounted) setState(() => _hasPremiumAccess = isPremium);
  }

  void _openQuickRequestPanel() {
    final role = _userRole;
    if (role == null) return;
    final openTab = widget.onOpenQuickRequests;
    if (openTab != null) {
      openTab(role);
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => QuickRequestScreen(
          userRole: role,
          initialTab: role == 'teacher' ? 0 : 1,
        ),
      ),
    );
  }

  void _openSearchTab() {
    _tabController.animateTo(
      1,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _submitExploreSearch(String query) async {
    final value = query.trim();
    if (value.isEmpty) {
      _openSearchTab();
      return;
    }
    await _searchBySubject(value);
  }

  Future<void> _loadTeacherVerificationStatus() async {
    final result = await TeacherVerificationService().getStatus();
    if (!mounted || result['success'] != true) return;
    setState(() {
      _teacherVerification = result['verification'] as TeacherVerification;
      _teacherVerificationStatus = _teacherVerification!.status;
    });
  }

  Future<void> _openTeacherVerification() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const TeacherVerificationScreen(),
      ),
    );
    if (mounted) _loadTeacherVerificationStatus();
  }

  Widget? _buildTeacherVerificationBanner() {
    final verification = _teacherVerification;
    final status = verification?.status ?? _teacherVerificationStatus;
    if (_isTeacherVerificationBannerDismissed ||
        _userRole != 'teacher' ||
        status == null ||
        status == 'verified') {
      return null;
    }

    final isUnderReview = status == 'pending_review';
    final needsChanges = status == 'changes_requested' || status == 'rejected';
    final title = isUnderReview
        ? 'Verification in progress'
        : needsChanges
        ? 'Update your verification'
        : 'Get teacher verified';
    final subtitle = isUnderReview
        ? 'Your documents are being reviewed'
        : needsChanges
        ? 'Review your documents and submit updates'
        : 'Build trust with students by verifying your profile';
    final actionLabel = isUnderReview
        ? 'View'
        : needsChanges
        ? 'Update'
        : 'Start';

    return SafeArea(
      top: false,
      // Sits above the floating frosted nav bar (MainNavigation extendBody).
      bottom: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FBDD),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFDDF5B4),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isUnderReview
                    ? Icons.hourglass_top_rounded
                    : Icons.verified_user_outlined,
                color: const Color(0xFF75B820),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1C2733),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF65717D),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _openTeacherVerification,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFA5E943),
                foregroundColor: const Color(0xFF17212B),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: Text(actionLabel),
            ),
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Dismiss verification banner',
              onPressed: () =>
                  setState(() => _isTeacherVerificationBannerDismissed = true),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.close_rounded,
                size: 16,
                color: const Color(0xFF1C2733).withOpacity(.48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadUnreadNotificationCount() async {
    final count = await NotificationStorageService.getUnreadCount();
    if (mounted) {
      setState(() => _unreadNotificationCount = count);
    }
  }

  void _showNotificationsSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const NotificationsBottomSheet(),
    );
    _loadUnreadNotificationCount();
  }

  Widget _buildLocationIcon() {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _royalGold.withOpacity(0.55), width: 1),
        color: Colors.white.withOpacity(0.07),
      ),
      child: IconButton(
        tooltip: _currentLocation == null ? 'Set location' : 'Refresh location',
        onPressed: _isLoadingLocation ? null : _getCurrentLocation,
        color: _royalGold,
        icon: _isLoadingLocation
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.location_on_outlined),
      ),
    );
  }

  Widget _buildNotificationIcon() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _royalGold.withOpacity(0.55), width: 1),
            color: Colors.white.withOpacity(0.07),
          ),
          child: IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: _showNotificationsSheet,
            color: _royalGold,
            tooltip: 'Notifications',
          ),
        ),
        if (_unreadNotificationCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              child: Text(
                _unreadNotificationCount > 99
                    ? '99+'
                    : '$_unreadNotificationCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _bannerController.dispose();
    _lightsController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingLocation = true);
    try {
      final position = await LocationService.getCurrentLocation();
      if (position != null && mounted) {
        setState(() {
          _currentLocation = position;
        });
        // Fetch nearby banners once we have location
        _fetchNearbyBanners();
        _loadFeaturedProfiles();
      }
    } catch (e) {
      print('Error getting location: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingLocation = false);
      }
    }
  }

  Future<void> _fetchNearbyBanners() async {
    print('🔄 _fetchNearbyBanners called');
    if (_currentLocation == null && _selectedStateForBanner == null) {
      print('⚠️ Location and state are null — skipping banner fetch');
      return;
    }

    // Only show the loading card when there is nothing to show yet; otherwise
    // keep the current banners on screen while fresh ones load.
    if (mounted && _liveBanners.isEmpty) {
      setState(() => _isLoadingBanners = true);
    }
    try {
      final banners = await AppCache.instance.fetchBanners(
        latitude: _currentLocation?.latitude,
        longitude: _currentLocation?.longitude,
        state: _selectedStateForBanner,
      );
      print('📦 Received ${banners.length} banners from BannerService');
      // A failed background refresh returns nothing: keep what's on screen
      // unless the user picked a different state.
      if (banners.isEmpty &&
          _selectedStateForBanner == null &&
          _liveBanners.isNotEmpty) {
        return;
      }
      if (mounted) {
        setState(() {
          _liveBanners = banners;
        });
        if (banners.isNotEmpty) {
          // Restart auto-scroll now that we have banners
          _startAutoScroll();
          // Track impressions for all visible banners
          for (final b in banners) {
            final id = b['_id']?.toString();
            if (id != null) BannerService.trackImpression(id);
          }
        }
      }
    } catch (e) {
      print('❌ Error fetching banners: $e');
    } finally {
      if (mounted) setState(() => _isLoadingBanners = false);
    }
  }

  bool _isUserPremium(Map<String, dynamic> item) {
    try {
      if (item['isPremium'] == true ||
          item['is_premium'] == true ||
          item['isPremiumMember'] == true) {
        return true;
      }
      final user = (item['userId'] is Map)
          ? item['userId'] as Map
          : ((item['user'] is Map) ? item['user'] as Map : null);

      if (user != null) {
        if (user['isPremium'] == true ||
            user['is_premium'] == true ||
            user['isPremiumMember'] == true) {
          return true;
        }
        if (user['subscriptionStatus'] == 'active') {
          return true;
        }
        final userSub = user['subscription'];
        if (userSub is Map && userSub['status'] == 'active') {
          return true;
        }
      }

      if (item['subscriptionStatus'] == 'active') {
        return true;
      }
      final itemSub = item['subscription'];
      if (itemSub is Map && itemSub['status'] == 'active') {
        return true;
      }
    } catch (e) {
      print('⚠️ Error in _isUserPremium check: $e');
    }
    return false;
  }

  bool _isBoosted(Map<String, dynamic> item) {
    if (item['isBoosted'] == true) return true;
    final user = item['userId'];
    return user is Map && user['isBoosted'] == true;
  }

  double _distanceOf(Map<String, dynamic> item) {
    final value = item['distance'];
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? double.infinity;
  }

  /// Search result order: Boosted profiles first (paid placement), then
  /// Premium members, then nearest first.
  List<Map<String, dynamic>> _sortResults(
    List<Map<String, dynamic>> results,
  ) {
    results.sort((a, b) {
      final aBoost = _isBoosted(a);
      final bBoost = _isBoosted(b);
      if (aBoost != bBoost) return aBoost ? -1 : 1;
      final aPrem = _isUserPremium(a);
      final bPrem = _isUserPremium(b);
      if (aPrem != bPrem) return aPrem ? -1 : 1;
      return _distanceOf(a).compareTo(_distanceOf(b));
    });
    return results;
  }

  Future<void> _searchNearbyTeachers() async {
    if (_currentLocation == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enable location to search nearby teachers'),
            backgroundColor: Colors.red,
          ),
        );
      }
      await _getCurrentLocation();
      return;
    }

    if (!mounted) return;
    setState(() => _isSearching = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      print('Auth Token: ${token != null ? 'Token exists' : 'No token found'}');

      if (token == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please login to search for teachers'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final requestBody = {
        'latitude': _currentLocation!.latitude,
        'longitude': _currentLocation!.longitude,
        'radius': _searchRadius,
        if (_selectedSubjects.isNotEmpty)
          'subjects': _selectedSubjects, // Send array of subjects
        // Note: preferredClasses filtering is done client-side after fetching
        if (_selectedGender != null) 'gender': _selectedGender, // Gender filter
        'page': 1,
        'limit': 50, // Fetch more results for client-side class filtering
      };

      print('🔍 ========== SEARCH NEARBY TEACHERS ==========');
      print('🔍 Endpoint: ${ApiConfig.nearbyTeachers}');
      print(
        '🔍 Request Headers: Content-Type: application/json, Authorization: Bearer ***',
      );
      print('🔍 Request Body: $requestBody');
      print('🔍 ============================================');

      final response = await http
          .post(
            Uri.parse(ApiConfig.nearbyTeachers),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception(
                'Request timeout - please check your internet connection',
              );
            },
          );

      print('✅ Response status: ${response.statusCode}');
      print('📦 Response body: ${response.body}');

      if (response.statusCode == 200) {
        // Check if response is HTML instead of JSON
        if (response.body.trim().startsWith('<')) {
          throw FormatException(
            'Server returned HTML instead of JSON. Endpoint may not exist.',
          );
        }

        final responseData = jsonDecode(response.body);
        print('✅ Parsed response data: $responseData');

        final tutors = responseData['tutors'] ?? [];
        print('✅ Found ${tutors.length} teachers');

        // Apply client-side filters as fallback (in case backend doesn't filter)
        List<Map<String, dynamic>> filteredTutors =
            List<Map<String, dynamic>>.from(tutors);

        // Client-side class/preferred-class filter
        if (_selectedPreferredClasses.isNotEmpty) {
          filteredTutors = filteredTutors.where((t) {
            final teacherClasses =
                (t['preferredClasses'] as List?)
                    ?.map((e) => e.toString().toLowerCase())
                    .toList() ??
                const [];
            // Match if teacher has any of the selected classes
            // Use flexible matching to handle format differences
            // e.g. '1st Grade' vs '1st', 'BA' vs 'Bachelor\'s'
            return _selectedPreferredClasses.any((selected) {
              final sel = selected.toLowerCase();
              return teacherClasses.any(
                (tc) =>
                    tc == sel ||
                    tc.contains(sel) ||
                    sel.contains(tc) ||
                    tc.startsWith(sel.replaceAll(' grade', '')) ||
                    sel.startsWith(tc.replaceAll(' grade', '')),
              );
            });
          }).toList();
        }

        // Client-side gender filter
        if (_selectedGender != null && _userRole != 'teacher') {
          filteredTutors = filteredTutors.where((t) {
            final teacherGender = (t['userId']?['gender'] ?? t['gender'])
                ?.toString();
            return teacherGender?.toLowerCase() ==
                _selectedGender!.toLowerCase();
          }).toList();
        }

        // Client-side fee range filter
        final minFeeFilter = int.tryParse(_minFeeFilterController.text.trim());
        final maxFeeFilter = int.tryParse(_maxFeeFilterController.text.trim());
        if (minFeeFilter != null || maxFeeFilter != null) {
          filteredTutors = filteredTutors.where((t) {
            final tMinFees = (t['minFees'] ?? t['fees'] ?? 0) is int
                ? (t['minFees'] ?? t['fees'] ?? 0)
                : int.tryParse((t['minFees'] ?? t['fees'] ?? '0').toString()) ??
                      0;
            final tMaxFees = (t['maxFees'] ?? t['fees'] ?? 0) is int
                ? (t['maxFees'] ?? t['fees'] ?? 0)
                : int.tryParse((t['maxFees'] ?? t['fees'] ?? '0').toString()) ??
                      0;
            if (minFeeFilter != null && tMaxFees < minFeeFilter) return false;
            if (maxFeeFilter != null && tMinFees > maxFeeFilter) return false;
            return true;
          }).toList();
        }

        final sortedTutors = _sortResults(filteredTutors);

        setState(() {
          _searchResults = sortedTutors;
        });

        if (mounted) {
          if (_searchResults.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No teachers found in your area'),
                backgroundColor: Colors.blue,
              ),
            );
          }
        }
      } else {
        print('❌ API Error - Status Code: ${response.statusCode}');
        print('❌ Response Headers: ${response.headers}');
        print('❌ Response Body: ${response.body}');

        final errorMessage = response.body.isNotEmpty
            ? jsonDecode(response.body)['message'] ?? 'Unknown error occurred'
            : 'No response from server';

        print('❌ Error Message: $errorMessage');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $errorMessage'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('❌❌❌ EXCEPTION in _searchNearbyTeachers ❌❌❌');
      print('❌ Error Type: ${e.runtimeType}');
      print('❌ Error Message: $e');
      print('❌ Stack Trace:');
      print(stackTrace);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _searchNearbyStudents() async {
    if (_currentLocation == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enable location to search nearby students'),
            backgroundColor: Colors.red,
          ),
        );
      }
      await _getCurrentLocation();
      return;
    }

    if (!mounted) return;
    setState(() => _isSearching = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      print('Auth Token: ${token != null ? 'Token exists' : 'No token found'}');

      if (token == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please login to search for students'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final requestBody = {
        'latitude': _currentLocation!.latitude,
        'longitude': _currentLocation!.longitude,
        'radius': _searchRadius,
        // Note: classGrades filtering is done client-side after fetching
        'page': 1,
        'limit': 50, // Fetch more results for client-side class filtering
      };

      print('🔍 ========== SEARCH NEARBY STUDENTS ==========');
      print('🔍 Endpoint: ${ApiConfig.nearbyStudents}');
      print(
        '🔍 Request Headers: Content-Type: application/json, Authorization: Bearer ***',
      );
      print('🔍 Request Body: $requestBody');
      print('🔍 ============================================');

      final response = await http
          .post(
            Uri.parse(ApiConfig.nearbyStudents),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception(
                'Request timeout - please check your internet connection',
              );
            },
          );

      print('✅ Response status: ${response.statusCode}');
      print('📦 Response body: ${response.body}');

      if (response.statusCode == 200) {
        // Check if response is HTML instead of JSON
        if (response.body.trim().startsWith('<')) {
          throw FormatException(
            'Server returned HTML instead of JSON. Endpoint may not exist.',
          );
        }

        final responseData = jsonDecode(response.body);
        print('✅ Parsed response data: $responseData');

        final students = responseData['students'] ?? [];
        print('✅ Found ${students.length} students');

        // Apply client-side class/grade filter as fallback
        List<Map<String, dynamic>> filteredStudents =
            List<Map<String, dynamic>>.from(students);
        if (_selectedPreferredClasses.isNotEmpty) {
          filteredStudents = filteredStudents.where((s) {
            final studentClass =
                (s['classGrade'] ?? s['class'])?.toString().toLowerCase() ?? '';
            // Use flexible matching to handle format differences
            // e.g. filter '1st Grade' should match stored '1st' and vice versa
            return _selectedPreferredClasses.any((selected) {
              final sel = selected.toLowerCase();
              return studentClass == sel ||
                  studentClass.contains(sel) ||
                  sel.contains(studentClass) ||
                  studentClass.startsWith(sel.replaceAll(' grade', '')) ||
                  sel.startsWith(studentClass.replaceAll(' grade', ''));
            });
          }).toList();
        }

        final sortedStudents = _sortResults(filteredStudents);

        setState(() {
          _searchResults = sortedStudents;
        });

        if (filteredStudents.isEmpty && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No students found in this area'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        print('❌ API Error - Status Code: ${response.statusCode}');
        print('❌ Response Headers: ${response.headers}');
        print('❌ Response Body: ${response.body}');

        final errorData = jsonDecode(response.body);
        final errorMessage = errorData['message'] ?? 'Failed to fetch students';
        print('❌ Error Message: $errorMessage');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $errorMessage'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('❌❌❌ EXCEPTION in _searchNearbyStudents ❌❌❌');
      print('❌ Error Type: ${e.runtimeType}');
      print('❌ Error Message: $e');
      print('❌ Stack Trace:');
      print(stackTrace);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  // Search by subject when subject card is tapped
  // If teacher is logged in, search for students; otherwise search for teachers
  Future<void> _searchBySubject(String subjectName) async {
    if (!mounted) return;
    setState(() {
      _isSearching = true;
      // Switch to search tab and set the subject filter
      _tabController.animateTo(
        1,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      _selectedSubjects = [subjectName]; // Set the selected subject
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please login to search'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // If teacher is logged in, show all students; otherwise search for teachers by subject
      if (_userRole == 'teacher') {
        // Show all students (no subject filtering)
        print('🔍 ========== FETCH ALL STUDENTS ==========');
        print('🔍 User Role: Teacher - Showing all students');
        print('🔍 ========================================');

        // Try to use nearby students endpoint if location is available
        if (_currentLocation != null) {
          final requestBody = {
            'latitude': _currentLocation!.latitude,
            'longitude': _currentLocation!.longitude,
            'radius': _searchRadius,
            'page': 1,
            'limit': 50,
          };

          try {
            final response = await http
                .post(
                  Uri.parse(ApiConfig.nearbyStudents),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                  body: jsonEncode(requestBody),
                )
                .timeout(const Duration(seconds: 15));

            if (response.statusCode == 200 &&
                !response.body.trim().startsWith('<')) {
              final data = jsonDecode(response.body);
              final studentsList = data['students'] ?? [];

              if (mounted) {
                setState(() {
                  _searchResults = _sortResults(
                    List<Map<String, dynamic>>.from(
                      studentsList.cast<Map<String, dynamic>>(),
                    ),
                  );
                });

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Found ${_searchResults.length} students'),
                    backgroundColor: AppTheme.successColor,
                    duration: const Duration(seconds: 2),
                  ),
                );
                return;
              }
            }
          } catch (e) {
            print('⚠️ Nearby students search failed: $e');
          }
        }

        // Fallback: fetch all students
        try {
          final all = await http
              .get(
                Uri.parse(ApiConfig.allStudents),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
              )
              .timeout(const Duration(seconds: 15));

          if (all.statusCode == 200 && !all.body.trim().startsWith('<')) {
            final data = jsonDecode(all.body);
            final list = (data['students'] ?? data) as dynamic;

            if (mounted) {
              setState(() {
                _searchResults = _sortResults(
                  List<Map<String, dynamic>>.from(
                    (list as List).cast<Map<String, dynamic>>(),
                  ),
                );
              });
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Found ${_searchResults.length} students'),
                backgroundColor: AppTheme.successColor,
              ),
            );
          } else {
            throw Exception(
              'Failed to fetch students: status ${all.statusCode}',
            );
          }
        } catch (e) {
          throw Exception('Failed to fetch students: $e');
        }
      } else {
        // Search for teachers by subject (original logic for students)
        final requestBody = {
          'subject': subjectName, // Search by this subject (no location needed)
          if (_selectedGender != null) 'gender': _selectedGender,
          'page': 1,
          'limit': 50, // Get more results since we're not filtering by location
        };

        print('🔍 ========== SEARCH BY SUBJECT ==========');
        print('🔍 Subject: $subjectName');
        print('🔍 Request Body: $requestBody');
        print('🔍 Endpoint: ${ApiConfig.searchBySubject}');
        print('🔍 ========================================');

        final response = await http
            .post(
              Uri.parse(ApiConfig.searchBySubject),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode(requestBody),
            )
            .timeout(
              const Duration(seconds: 15),
              onTimeout: () {
                throw Exception('Request timeout');
              },
            );

        print('✅ Response status: ${response.statusCode}');
        print('📦 Response body: ${response.body}');

        final isHtml = response.body.trim().startsWith('<');
        if (response.statusCode == 200 && !isHtml) {
          final data = jsonDecode(response.body);
          final teachersList = data['teachers'] ?? [];
          print('📦 Found ${teachersList.length} teachers for $subjectName');

          if (mounted) {
            setState(() {
              _searchResults = _sortResults(
                List<Map<String, dynamic>>.from(teachersList),
              );
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Found ${_searchResults.length} $subjectName teachers',
                ),
                backgroundColor: AppTheme.successColor,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        } else {
          // Fallback when dedicated endpoint is unavailable or returns HTML
          print(
            '⚠️ search-by-subject unavailable (status ${response.statusCode}, html=$isHtml). Falling back...',
          );

          // 1) If we have location, use nearbyTeachers with subject filter
          if (_currentLocation != null) {
            final fallbackBody = {
              'latitude': _currentLocation!.latitude,
              'longitude': _currentLocation!.longitude,
              'radius': _searchRadius,
              'subjects': [subjectName],
              if (_selectedGender != null) 'gender': _selectedGender,
              'page': 1,
              'limit': 20,
            };

            final nearby = await http
                .post(
                  Uri.parse(ApiConfig.nearbyTeachers),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                  body: jsonEncode(fallbackBody),
                )
                .timeout(const Duration(seconds: 15));

            if (nearby.statusCode == 200 &&
                !nearby.body.trim().startsWith('<')) {
              final data = jsonDecode(nearby.body);
              final tutors = data['tutors'] ?? data['teachers'] ?? [];
              if (mounted) {
                setState(() {
                  _searchResults = _sortResults(
                    List<Map<String, dynamic>>.from(tutors),
                  );
                });
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Found ${_searchResults.length} $subjectName teachers nearby',
                  ),
                  backgroundColor: AppTheme.successColor,
                ),
              );
              return;
            }
          }

          // 2) Otherwise fetch all and filter client-side by subject name
          try {
            final all = await http
                .get(
                  Uri.parse(ApiConfig.allTeachers),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $token',
                  },
                )
                .timeout(const Duration(seconds: 15));

            if (all.statusCode == 200 && !all.body.trim().startsWith('<')) {
              final data = jsonDecode(all.body);
              final list = (data['teachers'] ?? data) as dynamic;
              final List filtered = (list as List).where((t) {
                // Filter by subject
                final subjects =
                    (t['subjects'] as List?)
                        ?.map((e) => e.toString().toLowerCase())
                        .toList() ??
                    const [];
                final matchesSubject = subjects.contains(
                  subjectName.toLowerCase(),
                );

                // Filter by gender if selected
                if (_selectedGender != null) {
                  final teacherGender = (t['userId']?['gender'] ?? t['gender'])
                      ?.toString();
                  final matchesGender =
                      teacherGender?.toLowerCase() ==
                      _selectedGender!.toLowerCase();
                  return matchesSubject && matchesGender;
                }

                return matchesSubject;
              }).toList();

              if (mounted) {
                setState(() {
                  _searchResults = _sortResults(
                    List<Map<String, dynamic>>.from(
                      filtered.cast<Map<String, dynamic>>(),
                    ),
                  );
                });
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Found ${_searchResults.length} $subjectName teachers',
                  ),
                  backgroundColor: AppTheme.successColor,
                ),
              );
            } else {
              throw Exception(
                'Fallback failed: all-teachers status ${all.statusCode}',
              );
            }
          } catch (_) {
            throw Exception('Failed to search: ${response.statusCode}');
          }
        }
      }
    } catch (e, stackTrace) {
      print('❌ Error in _searchBySubject: $e');
      print(stackTrace);

      if (mounted) {
        final searchType = _userRole == 'teacher' ? 'students' : 'teachers';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error searching for $subjectName $searchType: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // required by AutomaticKeepAliveClientMixin
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: isDarkMode ? _royalNavy : _royalCanvas,
        // Page runs behind the verification card too, so only the green card
        // shows there, not a strip of page background.
        extendBody: true,
        body: SafeArea(
          top: false,
          // Content runs under the floating frosted nav bar; each tab pads its
          // own scroll end instead.
          bottom: false,
          child: NestedScrollView(
            floatHeaderSlivers: false,
            physics: const ClampingScrollPhysics(),
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [SliverToBoxAdapter(child: _buildHeader())];
            },
            // Inside this Scaffold, the bottom inset covers both the floating
            // nav bar and the verification card above it.
            body: Builder(
              builder: (innerContext) {
                final bottomInset = MediaQuery.paddingOf(innerContext).bottom;
                return TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPopularTab(bottomInset),
                    _buildSearchTab(bottomInset),
                  ],
                );
              },
            ),
          ),
        ),
        bottomNavigationBar: _buildTeacherVerificationBanner(),
      ),
    );
  }

  Widget _buildHeader() {
    final statusBarInset = MediaQuery.paddingOf(context).top;
    final firstName = _currentUserName?.trim().split(' ').first;
    final isTeacher = _userRole == 'teacher';
    final searchHints = isTeacher
        ? const [
            'Find students by class or subject',
            'Discover learners near you',
            'Search for your next student',
          ]
        : const [
            'Find a maths tutor near you',
            'Explore science mentors',
            'Meet your next great tutor',
          ];
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_royalNavy, _royalPlum],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(child: _buildSnowfall()),
            ),
          ),
          // Garland sits behind the title so the raised title paints over it.
          Positioned(
            top: -16,
            left: 0,
            right: 0,
            child: AspectRatio(
              aspectRatio: 1800 / 741,
              child: _buildFestiveGarland(),
            ),
          ),
          Padding(
            // Title row raised ~1 cm (38 px); a little overlap with the
            // garland is fine.
            padding: EdgeInsets.fromLTRB(20, statusBarInset + 50, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            firstName == null || firstName.isEmpty
                                ? 'Welcome back'
                                : 'Hi, $firstName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _royalGold.withOpacity(0.92),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text.rich(
                            const TextSpan(
                              children: [
                                TextSpan(text: 'Find My\n'),
                                TextSpan(
                                  text: 'Tutor',
                                  style: TextStyle(
                                    color: _royalGold,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'serif',
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                              height: 0.98,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _indianStates.contains(_selectedStateForBanner)
                      ? _selectedStateForBanner
                      : null,
                  isExpanded: true,
                  dropdownColor: const Color(0xFF4A1219),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  hint: Text(
                    'Choose state for Banners',
                    style: TextStyle(color: Colors.white.withOpacity(0.72)),
                  ),
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _royalGold,
                  ),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      Icons.campaign_outlined,
                      color: _royalGold,
                    ),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.07),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: Colors.white.withOpacity(0.16),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _royalGold),
                    ),
                  ),
                  items: _indianStates
                      .map(
                        (state) => DropdownMenuItem<String>(
                          value: state,
                          child: Text(
                            state,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (state) {
                    if (state == null) return;
                    setState(() {
                      _selectedStateForBanner = state;
                      _liveBanners = [];
                    });
                    _fetchNearbyBanners();
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _submitExploreSearch,
                  cursorColor: _royalPlum,
                  decoration: InputDecoration(
                    hint: _RotatingExploreHint(
                      hints: searchHints,
                      style: TextStyle(
                        color: _royalNavy.withOpacity(0.54),
                        fontSize: 13,
                      ),
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _royalPlum,
                      size: 23,
                    ),
                    suffixIcon: Container(
                      margin: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF2D994), _royalGold],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: IconButton(
                        tooltip: 'More filters',
                        onPressed: _openSearchTab,
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: _royalNavy,
                          size: 20,
                        ),
                      ),
                    ),
                    filled: true,
                    fillColor: _royalCanvas,
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: _royalGold.withOpacity(0.35),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                        color: _royalGold,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                if (_userRole != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openQuickRequestPanel,
                      icon: const Icon(Icons.bolt_rounded),
                      label: Text(_userRole == 'teacher'
                          ? 'Nearby student requests'
                          : 'Post a quick request'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _royalGold,
                        foregroundColor: _royalNavy,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_storedProfileCoordinates != null && _userRole != null)
                  LocationDriftBanner(
                    role: _userRole!,
                    storedCoordinates: _storedProfileCoordinates!,
                  ),
                const SizedBox(height: 14),
                // Cross-fade between loading / no-banner / banners states.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: KeyedSubtree(
                    key: ValueKey(
                      _liveBanners.isNotEmpty
                          ? 'banners'
                          : (_isLoadingBanners ? 'loading' : 'empty'),
                    ),
                    child: _buildPromoBanner(),
                  ),
                ),
                const SizedBox(height: 18),
                _buildTabBar(),
                const SizedBox(height: 14),
              ],
            ),
          ),
          Positioned(
            top: statusBarInset + 59,
            right: 20,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLocationIcon(),
                const SizedBox(width: 8),
                _buildNotificationIcon(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFestiveGarland() {
    return Image.asset(
      'assets/images/explore_garland_user.png',
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.fitWidth,
      alignment: Alignment.topCenter,
    );
  }

  Widget _buildSnowfall() {
    return AnimatedBuilder(
      animation: _lightsController,
      builder: (context, child) => CustomPaint(
        painter: _SnowfallPainter(progress: _lightsController.value),
      ),
    );
  }

  Widget _buildPromoBanner() {
    if (_liveBanners.isEmpty) {
      if (_isLoadingBanners) return _buildBannerLoadingCard();
      return _buildNoBannerAvailableCard(
        _selectedStateForBanner ?? 'your area',
      );
    }

    final int bannerCount = _liveBanners.length;

    return AspectRatio(
      aspectRatio: 16 / 6, // Responsive banner aspect ratio
      child: PageView.builder(
        itemCount: bannerCount,
        controller: _bannerController,
        onPageChanged: (index) {
          setState(() {
            _currentBannerPage = index;
          });
        },
        itemBuilder: (context, index) {
          return GestureDetector(
            onTap: () async {
              final banner = _liveBanners[index];
              final id = banner['_id']?.toString();
              final linkUrl = banner['linkUrl']?.toString() ?? '';
              if (id != null) BannerService.trackClick(id);
              if (linkUrl.isNotEmpty) {
                final uri = Uri.parse(linkUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              }
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey[900]
                    : Colors.grey[100],
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _royalGold, width: 1.3),
                boxShadow: [
                  BoxShadow(
                    color: _royalGold.withOpacity(0.18),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                // Saved on disk, so banners show instantly after the first
                // download (and are pre-downloaded during splash).
                child: CachedNetworkImage(
                  imageUrl: _liveBanners[index]['imageUrl']?.toString() ?? '',
                  fit: BoxFit.fill,
                  width: double.infinity,
                  fadeInDuration: const Duration(milliseconds: 150),
                  progressIndicatorBuilder: (context, url, progress) {
                    return Center(
                      child: CircularProgressIndicator(
                        value: progress.progress,
                        color: _royalGold,
                        strokeWidth: 2,
                      ),
                    );
                  },
                  errorWidget: (context, url, error) {
                    return _buildFallbackBanner();
                  },
                ),
              ),
            ),
          );
        },
      ),
    );

    // Page indicator shown below the banner
  }

  Widget _buildBannerLoadingCard() {
    return AspectRatio(
      aspectRatio: 16 / 6,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: _royalGold.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _royalGold.withOpacity(0.6)),
        ),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(_royalGold),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoBannerAvailableCard(String state) {
    return AspectRatio(
      aspectRatio: 16 / 6,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_royalPlum, _royalNavy],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _royalGold, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _royalGold.withOpacity(0.2),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              top: 7,
              left: 18,
              right: 18,
              child: _buildBannerLightString(),
            ),
            Positioned(
              right: -10,
              bottom: -28,
              child: Icon(
                Icons.campaign_rounded,
                size: 150,
                color: Colors.white.withOpacity(0.08),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'NO BANNER IN $state YET',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.78),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Put your brand in the spotlight',
                          maxLines: 2,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Reach students and families nearby',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '₹499',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        '/ month',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.78),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 32,
                        child: FilledButton(
                          onPressed: () => _contactToAdvertise(state),
                          style: FilledButton.styleFrom(
                            backgroundColor: _royalGold,
                            foregroundColor: _royalNavy,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            textStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('Advertise'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBannerLightString() {
    return AnimatedBuilder(
      animation: _lightsController,
      builder: (context, child) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(9, (index) {
          final pulse =
              (math.sin(_lightsController.value * math.pi * 2 + index) + 1) / 2;
          return Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: Color.lerp(
                _royalGold.withOpacity(0.4),
                const Color(0xFFFFF1BD),
                pulse,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _royalGold.withOpacity(pulse * 0.55),
                  blurRadius: 5 + pulse * 4,
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Future<void> _contactToAdvertise(String state) async {
    final uri = Uri.https('wa.me', '/918798053612', {
      'text':
          'Hi, I want to advertise in $state on FindMyTutor. I saw the ₹499/month banner offer.',
    });
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildBannerIndicator(int bannerCount) {
    if (bannerCount <= 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          bannerCount,
          (dotIndex) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: _currentBannerPage == dotIndex ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: _currentBannerPage == dotIndex
                  ? _royalGold
                  : _royalGold.withOpacity(0.3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackBanner() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_royalPlum, _royalNavy],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.campaign_rounded, color: Colors.white, size: 48),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Advertise Your School, Coaching Institute, Study Hub, PG or Educational Event',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Reach thousands of students',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_royalPlum, _royalNavy],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _royalGold.withOpacity(0.38)),
        boxShadow: [
          BoxShadow(
            color: _royalPlum.withOpacity(0.2),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFF4DFA8), _royalGold],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _royalGold.withOpacity(0.28),
              blurRadius: 9,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: _royalNavy,
        unselectedLabelColor: Colors.white.withOpacity(0.78),
        labelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        tabs: const [
          Tab(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star_rounded, size: 20),
                SizedBox(width: 8),
                Text('Popular'),
              ],
            ),
          ),
          Tab(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_rounded, size: 20),
                SizedBox(width: 8),
                Text('Search'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopularTab(double bottomInset) {
    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: _buildExploreSectionTitle(
              'What do you want to learn?',
              'Pick a subject to find the right match',
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 218,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _subjects.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => SizedBox(
                width: 154,
                child: _AnimatedSubjectCard(
                  subject: _subjects[index],
                  index: index,
                  onTap: () => _searchBySubject(_subjects[index].name),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(child: _buildBestFindsSection()),
        SliverToBoxAdapter(child: _buildStudyShelf()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: StudyNewspaperCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const StudyBookReaderScreen(
                    book: StudyShelfBookData(
                      id: 'free-press-journal-1950-01-26',
                      title: 'The Free Press Journal',
                      detail: 'Republic Day Edition · 26 Jan 1950',
                      pdfUrl:
                          'https://images.assettype.com/freepressjournal/2021-01/9cd28887-359a-41ee-8b22-d8ff2f774de9/Free_Press_Journal___January_26__1950.pdf',
                      color: Color(0xFF3B1017),
                      accent: Color(0xFFE8C66E),
                      icon: Icons.newspaper_rounded,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: StudyPlaylistCarousel()),
        // Room to scroll the last section clear of the floating nav bar,
        // painted the playlist footer's black so it runs on behind the bar.
        SliverToBoxAdapter(
          child: ColoredBox(
            color: const Color(0xFF080808),
            child: SizedBox(height: bottomInset + 12),
          ),
        ),
      ],
    );
  }

  Widget _buildExploreSectionTitle(String title, String subtitle) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: isDarkMode ? Colors.white : _royalNavy,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: isDarkMode ? Colors.white70 : _royalPlum.withOpacity(0.68),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildBestFindsSection() {
    final isTeacher = _userRole == 'teacher';
    final profileType = isTeacher ? 'students' : 'tutors';

    if (_currentLocation == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: _buildExploreSectionCard(
          icon: Icons.workspace_premium_rounded,
          title: 'Best finds for you',
          subtitle: 'Add your location to discover premium $profileType nearby',
          actionLabel: 'Add location',
          onTap: _getCurrentLocation,
        ),
      );
    }

    if (_loadingFeaturedProfiles) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildExploreSectionTitle(
            'Best finds for you',
            isTeacher
                ? 'Premium students looking for the right teacher'
                : 'Premium teachers picked for your area',
          ),
          const SizedBox(height: 14),
          if (_featuredProfiles.isEmpty)
            _buildExploreSectionCard(
              icon: Icons.auto_awesome_rounded,
              title: 'No premium $profileType nearby yet',
              subtitle: 'Try the full search to see more profiles',
              actionLabel: 'Search',
              onTap: _openSearchTab,
            )
          else
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(right: 4),
                itemCount: _featuredProfiles.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) => SizedBox(
                  width: 154,
                  height: 178,
                  child: _buildBestFindProfileCard(
                    _featuredProfiles[index],
                    isTeacher: isTeacher,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBestFindProfileCard(
    Map<String, dynamic> profile, {
    required bool isTeacher,
  }) {
    final user = profile['userId'] is Map
        ? Map<String, dynamic>.from(profile['userId'] as Map)
        : <String, dynamic>{};
    final name = (user['name'] ?? profile['name'] ?? 'Premium profile')
        .toString();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final detail = isTeacher
        ? (profile['classGrade'] ?? profile['class'] ?? 'Student nearby')
              .toString()
        : _premiumTeacherCardDetail(profile);

    return Container(
      height: 178,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDarkMode
              ? const [Color(0xFF3C3216), Color(0xFF211B0D)]
              : const [Color(0xFFFFF6D6), Color(0xFFFFE28A)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8B83F), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD8A521).withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFFFD766),
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF624A0B),
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.workspace_premium_rounded,
                color: Color(0xFFB78100),
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDarkMode ? Colors.white : const Color(0xFF30250A),
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            isTeacher ? 'PREMIUM STUDENT' : 'PREMIUM TEACHER',
            maxLines: 1,
            style: const TextStyle(
              color: Color(0xFF8A6200),
              fontWeight: FontWeight.w800,
              fontSize: 8,
              letterSpacing: 0.55,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDarkMode ? Colors.white70 : const Color(0xFF6F5A25),
              fontSize: 10,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: ElevatedButton.icon(
              onPressed: () => isTeacher
                  ? _handleMessageStudent(profile)
                  : _handleMessageTeacher(profile),
              icon: const Icon(Icons.chat_bubble_rounded, size: 13),
              label: const Text('Message'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9A6A00),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _premiumTeacherCardDetail(Map<String, dynamic> profile) {
    final rawSubjects = profile['subjects'] ?? profile['subject'];
    final subjects = rawSubjects is List
        ? rawSubjects.map((subject) => subject.toString()).take(2).join(', ')
        : rawSubjects?.toString();
    if (subjects != null && subjects.trim().isNotEmpty) return subjects;
    final classes = profile['classes'] ?? profile['preferredClasses'];
    if (classes is List && classes.isNotEmpty) {
      return classes.take(2).map((grade) => grade.toString()).join(', ');
    }
    return profile['qualifications']?.toString() ?? 'Teacher nearby';
  }

  Widget _buildStudyShelf() {
    const books = <StudyShelfBookData>[
      StudyShelfBookData(
        id: 'pre-algebra-algebra-i',
        title: 'Pre-Algebra & Algebra I',
        detail: 'Big Fat Notebook · Math',
        coverAssetPath: 'assets/images/study_math_algebra_cover.jpg',
        color: Color(0xFF264C53),
        accent: Color(0xFFE5C776),
        icon: Icons.functions_rounded,
      ),
      StudyShelfBookData(
        id: 'science-x',
        title: 'Science',
        detail: 'Class X · NCERT',
        pdfUrl: 'https://www.ncert.nic.in/textbook/pdf/jesc1ps.pdf',
        color: Color(0xFF6C352D),
        accent: Color(0xFFE9C986),
        icon: Icons.science_rounded,
      ),
      StudyShelfBookData(
        id: 'first-flight-x',
        title: 'First Flight',
        detail: 'English · Class X',
        pdfUrl: 'https://www.ncert.nic.in/textbook/pdf/jewe2ps.pdf',
        color: Color(0xFF343A62),
        accent: Color(0xFFE7D39D),
        icon: Icons.auto_stories_rounded,
      ),
      StudyShelfBookData(
        id: 'economics-x',
        title: 'Understanding Economic Development',
        detail: 'Economics · Class X',
        pdfUrl: 'https://www.ncert.nic.in/textbook/pdf/jess2ps.pdf',
        color: Color(0xFF3E5745),
        accent: Color(0xFFE5C776),
        icon: Icons.account_balance_rounded,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildExploreSectionTitle(
            'The study shelf',
            'Tap a book to bring it forward, then open it',
          ),
          const SizedBox(height: 14),
          StudyShelfBooks(
            books: books,
            onOpenBook: (book) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StudyBookReaderScreen(book: book),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExploreSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDarkMode ? const Color(0xFF302C4C) : const Color(0xFFFFF5DA),
      borderRadius: BorderRadius.circular(20),
      shadowColor: _royalGold.withOpacity(0.22),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: _royalGold, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDarkMode ? Colors.white : _royalNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: isDarkMode
                            ? Colors.white70
                            : _royalPlum.withOpacity(0.68),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                actionLabel,
                style: const TextStyle(
                  color: _royalGold,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchTab(double bottomInset) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final baseTheme = Theme.of(context);

    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: _royalGold,
          onPrimary: _royalNavy,
          secondary: _royalPlum,
          onSecondary: Colors.white,
        ),
        sliderTheme: baseTheme.sliderTheme.copyWith(
          activeTrackColor: _royalGold,
          inactiveTrackColor: _royalGold.withOpacity(0.24),
          thumbColor: _royalPlum,
          overlayColor: _royalGold.withOpacity(0.14),
          valueIndicatorColor: _royalPlum,
        ),
      ),
      child: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + bottomInset,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 20),

                // Location Status
                if (_currentLocation != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDarkMode
                          ? AppTheme.successColor.withOpacity(0.15)
                          : AppTheme.successColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.successColor.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: AppTheme.successColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Searching near: ${_currentLocation!.latitude.toStringAsFixed(4)}, ${_currentLocation!.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.successColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),

                // Search Radius Slider
                Text(
                  'Search Radius: ${_searchRadius.toStringAsFixed(1)} km',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDarkMode ? Colors.white : AppTheme.textPrimary,
                  ),
                ),
                Slider(
                  value: _searchRadius,
                  min: 1,
                  max: 100,
                  divisions: 99,
                  label: '${_searchRadius.toStringAsFixed(1)} km',
                  activeColor: _royalGold,
                  inactiveColor: _royalGold.withOpacity(0.24),
                  onChanged: (value) {
                    setState(() {
                      _searchRadius = value;
                    });
                  },
                ),
                const SizedBox(height: 16),

                // Filter Section - Show subjects for students, class grades for teachers
                if (_userRole != 'teacher') ...[
                  // Subject Filter (for students)
                  Text(
                    'Filter by Subject',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _subjects.map((subject) {
                          final isSelected = _selectedSubjects.contains(
                            subject.name,
                          );
                          return FilterChip(
                            label: Text(subject.name),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedSubjects.add(subject.name);
                                } else {
                                  _selectedSubjects.remove(subject.name);
                                }
                              });
                            },
                            backgroundColor: isDarkMode
                                ? Colors.grey[800]
                                : Colors.grey[200],
                            selectedColor: _royalGold.withOpacity(0.38),
                            checkmarkColor: _royalPlum,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? _royalPlum
                                  : (isDarkMode
                                        ? Colors.white70
                                        : Colors.black87),
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? _royalGold
                                  : (isDarkMode
                                        ? Colors.grey[700]!
                                        : _royalGold.withOpacity(0.35)),
                              width: isSelected ? 2 : 1,
                            ),
                          );
                        }).toList(),
                      ),
                      if (_selectedSubjects.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: TextButton.icon(
                            onPressed: () {
                              setState(() {
                                _selectedSubjects.clear();
                              });
                            },
                            icon: const Icon(Icons.clear_all, size: 16),
                            label: const Text('Clear All'),
                            style: TextButton.styleFrom(
                              foregroundColor: isDarkMode
                                  ? Colors.white70
                                  : Colors.black87,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],

                // Class/Grade Filter (for both students and teachers)
                const SizedBox(height: 16),
                Text(
                  _userRole == 'teacher'
                      ? 'Filter by Class/Grade'
                      : 'Filter by Preferred Classes',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDarkMode ? Colors.white : AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Builder(
                      builder: (context) {
                        final grades = [
                          'Pre-School',
                          '1st Grade',
                          '2nd Grade',
                          '3rd Grade',
                          '4th Grade',
                          '5th Grade',
                          '6th Grade',
                          '7th Grade',
                          '8th Grade',
                          '9th Grade',
                          '10th Grade',
                          '11th Grade',
                          '12th Grade',
                          'BA',
                          'B.COM',
                          'B.Sc',
                          'Baking Lessons',
                          'Music Lessons',
                        ];

                        return InkWell(
                          onTap: () async {
                            // Make a working copy
                            final selected = Set<String>.from(
                              _selectedPreferredClasses,
                            );

                            await showDialog(
                              context: context,
                              builder: (context) {
                                return StatefulBuilder(
                                  builder: (context, setLocalState) {
                                    return AlertDialog(
                                      title: const Text(
                                        'Select Classes/Grades',
                                      ),
                                      content: SizedBox(
                                        width: double.maxFinite,
                                        child: SingleChildScrollView(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: grades.map((g) {
                                              final isChecked = selected
                                                  .contains(g);
                                              return CheckboxListTile(
                                                value: isChecked,
                                                onChanged: (val) {
                                                  setLocalState(() {
                                                    if (val == true) {
                                                      selected.add(g);
                                                    } else {
                                                      selected.remove(g);
                                                    }
                                                  });
                                                },
                                                title: Text(g),
                                                dense: true,
                                                controlAffinity:
                                                    ListTileControlAffinity
                                                        .leading,
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () {
                                            selected.clear();
                                            Navigator.of(context).pop();
                                            setState(() {
                                              _selectedPreferredClasses.clear();
                                            });
                                          },
                                          child: const Text('Clear'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                            setState(() {
                                              _selectedPreferredClasses =
                                                  selected.toList();
                                            });
                                          },
                                          child: const Text('Apply'),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            );
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: isDarkMode
                                  ? Colors.grey[800]
                                  : Colors.grey[200],
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: isDarkMode
                                      ? Colors.grey[700]!
                                      : Colors.grey[400]!,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _selectedPreferredClasses.isEmpty
                                        ? 'Select classes/grades'
                                        : _selectedPreferredClasses.join(', '),
                                    style: TextStyle(
                                      color: isDarkMode
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_drop_down,
                                  color: isDarkMode
                                      ? Colors.white70
                                      : Colors.black54,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (_selectedPreferredClasses.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedPreferredClasses.clear();
                            });
                          },
                          icon: const Icon(Icons.clear_all, size: 16),
                          label: const Text('Clear'),
                          style: TextButton.styleFrom(
                            foregroundColor: isDarkMode
                                ? Colors.white70
                                : Colors.black87,
                          ),
                        ),
                      ),
                  ],
                ),

                // Fee Range Filter (only for students)
                if (_userRole != 'teacher') ...[
                  const SizedBox(height: 16),
                  Text(
                    'Filter by Fee Range (₹/month)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'lower range',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDarkMode
                                    ? Colors.white38
                                    : Colors.grey.shade500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _minFeeFilterController,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: isDarkMode
                                    ? Colors.white
                                    : AppTheme.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Min',
                                hintStyle: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white30
                                      : Colors.grey.shade400,
                                ),
                                filled: true,
                                fillColor: isDarkMode
                                    ? Colors.white.withOpacity(0.05)
                                    : Colors.grey.shade100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                prefixText: '₹ ',
                                prefixStyle: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white54
                                      : _royalPlum,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'higher range',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDarkMode
                                    ? Colors.white38
                                    : Colors.grey.shade500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _maxFeeFilterController,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: isDarkMode
                                    ? Colors.white
                                    : AppTheme.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Max',
                                hintStyle: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white30
                                      : Colors.grey.shade400,
                                ),
                                filled: true,
                                fillColor: isDarkMode
                                    ? Colors.white.withOpacity(0.05)
                                    : Colors.grey.shade100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                prefixText: '₹ ',
                                prefixStyle: TextStyle(
                                  color: isDarkMode
                                      ? Colors.white54
                                      : _royalPlum,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_minFeeFilterController.text.isNotEmpty ||
                      _maxFeeFilterController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _minFeeFilterController.clear();
                            _maxFeeFilterController.clear();
                          });
                        },
                        icon: const Icon(Icons.clear_all, size: 16),
                        label: const Text('Clear'),
                        style: TextButton.styleFrom(
                          foregroundColor: isDarkMode
                              ? Colors.white70
                              : Colors.black87,
                        ),
                      ),
                    ),
                ],

                // Gender Filter (only for students)
                if (_userRole != 'teacher') ...[
                  const SizedBox(height: 16),
                  Text(
                    'Filter by Gender',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.white : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Male'),
                          selected: _selectedGender == 'Male',
                          onSelected: (selected) {
                            setState(() {
                              _selectedGender = selected ? 'Male' : null;
                            });
                          },
                          backgroundColor: isDarkMode
                              ? Colors.grey[800]
                              : Colors.grey[200],
                          selectedColor: _royalGold.withOpacity(0.38),
                          labelStyle: TextStyle(
                            color: _selectedGender == 'Male'
                                ? _royalPlum
                                : (isDarkMode
                                      ? Colors.white70
                                      : Colors.black87),
                            fontWeight: _selectedGender == 'Male'
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          side: BorderSide(
                            color: _selectedGender == 'Male'
                                ? _royalGold
                                : (isDarkMode
                                      ? Colors.grey[700]!
                                      : _royalGold.withOpacity(0.35)),
                            width: _selectedGender == 'Male' ? 2 : 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Female'),
                          selected: _selectedGender == 'Female',
                          onSelected: (selected) {
                            setState(() {
                              _selectedGender = selected ? 'Female' : null;
                            });
                          },
                          backgroundColor: isDarkMode
                              ? Colors.grey[800]
                              : Colors.grey[200],
                          selectedColor: _royalGold.withOpacity(0.38),
                          labelStyle: TextStyle(
                            color: _selectedGender == 'Female'
                                ? _royalPlum
                                : (isDarkMode
                                      ? Colors.white70
                                      : Colors.black87),
                            fontWeight: _selectedGender == 'Female'
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          side: BorderSide(
                            color: _selectedGender == 'Female'
                                ? _royalGold
                                : (isDarkMode
                                      ? Colors.grey[700]!
                                      : _royalGold.withOpacity(0.35)),
                            width: _selectedGender == 'Female' ? 2 : 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_selectedGender != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _selectedGender = null;
                          });
                        },
                        icon: const Icon(Icons.clear_all, size: 16),
                        label: const Text('Clear'),
                        style: TextButton.styleFrom(
                          foregroundColor: isDarkMode
                              ? Colors.white70
                              : Colors.black87,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 24),

                // Search Button
                Builder(
                  builder: (context) {
                    // Check if at least one filter is selected
                    final bool hasFilters = _userRole == 'teacher'
                        ? _selectedPreferredClasses.isNotEmpty
                        : (_selectedSubjects.isNotEmpty ||
                              _selectedPreferredClasses.isNotEmpty ||
                              _selectedGender != null ||
                              _minFeeFilterController.text.trim().isNotEmpty ||
                              _maxFeeFilterController.text.trim().isNotEmpty);

                    return Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: (_isSearching || !hasFilters)
                                ? null
                                : (_userRole == 'teacher'
                                      ? _searchNearbyStudents
                                      : _searchNearbyTeachers),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              backgroundColor: _royalPlum,
                              foregroundColor: _royalGold,
                              disabledBackgroundColor: _royalPlum.withOpacity(
                                0.45,
                              ),
                              disabledForegroundColor: _royalGold.withOpacity(
                                0.7,
                              ),
                            ),
                            child: _isSearching
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  )
                                : Text(
                                    _userRole == 'teacher'
                                        ? 'Search Students'
                                        : 'Search Teachers',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                        if (!hasFilters)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _userRole == 'teacher'
                                  ? 'Please select at least one class/grade filter'
                                  : 'Please select at least one filter (subject, class, or gender)',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDarkMode
                                    ? Colors.white54
                                    : Colors.grey[600],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Search Results
                if (_searchResults.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _userRole == 'teacher'
                            ? '${_searchResults.length} Students Found'
                            : '${_searchResults.length} Teachers Found',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDarkMode
                              ? Colors.white
                              : AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ..._searchResults
                          .map(
                            (result) => _userRole == 'teacher'
                                ? _buildStudentCard(result)
                                : _buildTeacherCard(result),
                          )
                          .toList(),
                    ],
                  )
                else if (_isSearching)
                  const Center(child: CircularProgressIndicator())
                else if (_searchController.text.isNotEmpty)
                  Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: isDarkMode
                              ? Colors.grey[600]
                              : Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _userRole == 'teacher'
                              ? 'No students found'
                              : 'No teachers found',
                          style: TextStyle(
                            fontSize: 16,
                            color: isDarkMode
                                ? Colors.white70
                                : Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Try adjusting your search radius or filters',
                          style: TextStyle(
                            fontSize: 14,
                            color: isDarkMode
                                ? Colors.grey[500]
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleMessageTeacher(Map<String, dynamic> teacher) async {
    if (_currentUserId == null || _currentUserName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to message teachers'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Check if user has premium subscription
    final isPremium = await SubscriptionService().isPremiumUser();
    if (!isPremium) {
      _showPremiumDialog();
      return;
    }

    final user = teacher['userId'] ?? {};
    final teacherId = user['_id']?.toString();
    final teacherName = user['name']?.toString() ?? 'Teacher';
    final teacherEmail = user['email']?.toString() ?? '';

    if (teacherId == null || teacherId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to message this teacher'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Don't allow messaging yourself
    if (teacherId == _currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot message yourself'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // Get or create chat
      final chatRoom = await _chatService.getOrCreateChat(
        _currentUserId!,
        teacherId,
      );

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Navigate to chat screen
      if (mounted && chatRoom != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              chatId: chatRoom.id,
              currentUserId: _currentUserId!,
              currentUserName: _currentUserName!,
              otherUser: ChatUser(
                id: teacherId,
                name: teacherName,
                email: teacherEmail,
                role: 'teacher',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        final errorMessage = e.toString();

        // Check if it's a premium subscription error
        if (errorMessage.contains('PREMIUM_REQUIRED')) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Premium subscription required to message teachers',
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'Subscribe',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubscriptionScreen(),
                    ),
                  );
                },
              ),
            ),
          );
        } else if (errorMessage.contains('USER_NOT_FOUND')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile not found. Please ensure both you and the teacher have completed profile setup.',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 6),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error: ${errorMessage.replaceAll('Exception: CHAT_ERROR: ', '').replaceAll('Exception: ', '')}',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  int? _parseTeacherFee(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.round();
    return int.tryParse(v.toString());
  }

  /// Shown on search teacher cards instead of subjects.
  String _teacherPriceRangeLabel(Map<String, dynamic> teacher) {
    final minF = _parseTeacherFee(teacher['minFees']);
    final maxF = _parseTeacherFee(teacher['maxFees']);
    final baseFee = _parseTeacherFee(teacher['fees']);

    if (minF != null && maxF != null) {
      if (minF == maxF) return '₹$minF';
      final lo = minF < maxF ? minF : maxF;
      final hi = minF < maxF ? maxF : minF;
      return '₹$lo - ₹$hi';
    }
    if (minF != null) return 'From ₹$minF';
    if (maxF != null) return 'Up to ₹$maxF';
    if (baseFee != null) return '₹$baseFee';
    return 'Rate on request';
  }

  Widget _buildTeacherCard(Map<String, dynamic> teacher) {
    final user = teacher['userId'] ?? {};
    final name = user['name']?.toString() ?? 'Unknown';
    final experience = teacher['experience']?.toString() ?? 'N/A';
    final qualifications = teacher['qualifications']?.toString() ?? 'N/A';
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isPremium = _isUserPremium(teacher);
    final isBoosted = teacher['isBoosted'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isPremium
            ? (isDarkMode ? const Color(0xFF231F14) : const Color(0xFFFFFDF0))
            : (isDarkMode ? Colors.grey[800] : Colors.white),
        gradient: isPremium
            ? LinearGradient(
                colors: isDarkMode
                    ? [
                        const Color(0xFF2E2616),
                        const Color(0xFF1F190D),
                        const Color(0xFF161208),
                      ]
                    : [
                        const Color(0xFFFFFDF5),
                        const Color(0xFFFFF7E6),
                        const Color(0xFFFFF0CC),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: isPremium
            ? Border.all(color: const Color(0xFFFFD700), width: 1.8)
            : Border.all(
                color: isDarkMode ? Colors.white12 : Colors.grey.shade200,
                width: 1,
              ),
        boxShadow: [
          if (isPremium) ...[
            BoxShadow(
              color: const Color(0xFFFFD700).withOpacity(0.35),
              blurRadius: 18,
              spreadRadius: 1,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ] else ...[
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: isPremium
                          ? const Color(0xFFFFD700).withOpacity(0.25)
                          : _royalGold.withOpacity(0.18),
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: isPremium
                              ? const Color(0xFFD4AF37)
                              : _royalPlum,
                        ),
                      ),
                    ),
                    if (isPremium)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified,
                            color: Color(0xFFFFC107),
                            size: 18,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDarkMode
                                    ? Colors.white
                                    : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (isPremium) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified,
                              color: Color(0xFFFFC107),
                              size: 20,
                            ),
                          ],
                        ],
                      ),
                      if (isPremium) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFFD700).withOpacity(0.4),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.workspace_premium,
                                size: 12,
                                color: Colors.black87,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'PREMIUM TUTOR',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black87,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (isBoosted) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD93829),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.rocket_launch_rounded,
                                color: Colors.white,
                                size: 11,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'BOOSTED',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _teacherPriceRangeLabel(teacher),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.school,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    qualifications,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.work,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Text(
                  '$experience years experience',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (isPremium)
              Glossy3DButton(
                label: 'Message',
                icon: Icons.message,
                onTap: () => _handleMessageTeacher(teacher),
              )
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _handleMessageTeacher(teacher),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _royalPlum,
                    foregroundColor: _royalGold,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.message, color: _royalGold, size: 18),
                  label: const Text(
                    'Message',
                    style: TextStyle(color: _royalGold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleMessageStudent(Map<String, dynamic> student) async {
    if (_currentUserId == null || _currentUserName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to message students'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Check if user has premium subscription
    final isPremium = await SubscriptionService().isPremiumUser();
    if (!isPremium) {
      _showPremiumDialog();
      return;
    }

    final user = student['userId'] ?? {};
    final studentId = user['_id']?.toString();
    final studentName = user['name']?.toString() ?? 'Student';
    final studentEmail = user['email']?.toString() ?? '';

    if (studentId == null || studentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to message this student'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Don't allow messaging yourself
    if (studentId == _currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot message yourself'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // Get or create chat
      final chatRoom = await _chatService.getOrCreateChat(
        _currentUserId!,
        studentId,
      );

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Navigate to chat screen
      if (mounted && chatRoom != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              chatId: chatRoom.id,
              currentUserId: _currentUserId!,
              currentUserName: _currentUserName!,
              otherUser: ChatUser(
                id: studentId,
                name: studentName,
                email: studentEmail,
                role: 'student',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        final errorMessage = e.toString();

        // Check if it's a premium subscription error
        if (errorMessage.contains('PREMIUM_REQUIRED')) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Premium subscription required to message students',
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'Subscribe',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubscriptionScreen(),
                    ),
                  );
                },
              ),
            ),
          );
        } else if (errorMessage.contains('USER_NOT_FOUND')) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile not found. Please ensure both you and the student have completed profile setup.',
              ),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 6),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error: ${errorMessage.replaceAll('Exception: CHAT_ERROR: ', '').replaceAll('Exception: ', '')}',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildStudentCard(Map<String, dynamic> student) {
    final user = student['userId'] ?? {};
    final name = user['name']?.toString() ?? 'Unknown';
    final schoolName = student['schoolName']?.toString() ?? 'N/A';
    final learningGoals =
        student['learningGoals']?.toString() ?? 'Not specified';
    final rawAddress =
        student['address'] ??
        student['location'] ??
        student['city'] ??
        student['district'] ??
        user['address'];
    final address = rawAddress?.toString().trim().isNotEmpty == true
        ? rawAddress.toString().trim()
        : 'Not specified';
    final guardianName = student['guardianName']?.toString();
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final isPremium = _isUserPremium(student);

    // Calculate distance if location data is available
    final studentLat = student['latitude'];
    final studentLon = student['longitude'];
    double? distance;
    if (_currentLocation != null && studentLat != null && studentLon != null) {
      distance = LocationService.calculateDistance(
        _currentLocation!.latitude,
        _currentLocation!.longitude,
        studentLat is double ? studentLat : (studentLat as num).toDouble(),
        studentLon is double ? studentLon : (studentLon as num).toDouble(),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isPremium
            ? (isDarkMode ? const Color(0xFF231F14) : const Color(0xFFFFFDF0))
            : (isDarkMode ? Colors.grey[800] : Colors.white),
        gradient: isPremium
            ? LinearGradient(
                colors: isDarkMode
                    ? [
                        const Color(0xFF2E2616),
                        const Color(0xFF1F190D),
                        const Color(0xFF161208),
                      ]
                    : [
                        const Color(0xFFFFFDF5),
                        const Color(0xFFFFF7E6),
                        const Color(0xFFFFF0CC),
                      ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: isPremium
            ? Border.all(color: const Color(0xFFFFD700), width: 1.8)
            : Border.all(
                color: isDarkMode ? Colors.white12 : Colors.grey.shade200,
                width: 1,
              ),
        boxShadow: [
          if (isPremium) ...[
            BoxShadow(
              color: const Color(0xFFFFD700).withOpacity(0.35),
              blurRadius: 18,
              spreadRadius: 1,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ] else ...[
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: isPremium
                          ? const Color(0xFFFFD700).withOpacity(0.25)
                          : _royalGold.withOpacity(0.18),
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: isPremium
                              ? const Color(0xFFD4AF37)
                              : _royalPlum,
                        ),
                      ),
                    ),
                    if (isPremium)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified,
                            color: Color(0xFFFFC107),
                            size: 18,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDarkMode
                                    ? Colors.white
                                    : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (isPremium) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified,
                              color: Color(0xFFFFC107),
                              size: 20,
                            ),
                          ],
                        ],
                      ),
                      if (isPremium) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                            ),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFFD700).withOpacity(0.4),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.workspace_premium,
                                size: 12,
                                color: Colors.black87,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'PREMIUM STUDENT',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black87,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (distance != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppTheme.successColor.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 14,
                          color: AppTheme.successColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${distance.toStringAsFixed(1)} km',
                          style: TextStyle(
                            color: AppTheme.successColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  Icons.location_city,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    schoolName,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
            if (guardianName != null && guardianName.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.family_restroom,
                    size: 16,
                    color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Guardian: $guardianName',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.flag,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Goals: $learningGoals',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.home_outlined,
                  size: 16,
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Address: $address',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDarkMode ? Colors.grey[300] : Colors.grey[700],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (isPremium)
              Glossy3DButton(
                label: 'Message',
                icon: Icons.message,
                onTap: () => _handleMessageStudent(student),
              )
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _handleMessageStudent(student),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _royalPlum,
                    foregroundColor: _royalGold,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.message, color: _royalGold, size: 18),
                  label: const Text(
                    'Message',
                    style: TextStyle(color: _royalGold),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showPremiumDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.lock, color: _royalPlum, size: 28),
            SizedBox(width: 10),
            Flexible(child: Text('Premium Feature')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Messaging is a premium feature. Subscribe to unlock:',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 15),
            _buildPremiumFeature('Unlimited messaging'),
            _buildPremiumFeature('Direct chat access'),
            _buildPremiumFeature('Real-time notifications'),
            _buildPremiumFeature('Priority support'),
            const SizedBox(height: 15),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _royalGold.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Text(
                    '₹49',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _royalPlum,
                    ),
                  ),
                  Text(
                    '/month',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Maybe Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SubscriptionScreen(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _royalPlum,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Subscribe Now',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumFeature(String feature) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: _royalGold, size: 20),
          const SizedBox(width: 8),
          Text(feature),
        ],
      ),
    );
  }
}

class _RotatingExploreHint extends StatefulWidget {
  final List<String> hints;
  final TextStyle style;

  const _RotatingExploreHint({required this.hints, required this.style});

  @override
  State<_RotatingExploreHint> createState() => _RotatingExploreHintState();
}

class _RotatingExploreHintState extends State<_RotatingExploreHint> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || widget.hints.isEmpty) return;
      setState(() => _index = (_index + 1) % widget.hints.length);
    });
  }

  @override
  void didUpdateWidget(covariant _RotatingExploreHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hints != widget.hints) _index = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hints.isEmpty) return const SizedBox.shrink();
    final text = widget.hints[_index % widget.hints.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 480),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => ClipRect(
        child: FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.55),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
      ),
      child: Text(
        text,
        key: ValueKey(text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      ),
    );
  }
}

class _SnowfallPainter extends CustomPainter {
  final double progress;

  const _SnowfallPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    const locations = [
      Offset(0.08, 0.18),
      Offset(0.34, 0.24),
      Offset(0.68, 0.16),
      Offset(0.91, 0.24),
      Offset(0.14, 0.42),
      Offset(0.48, 0.38),
      Offset(0.79, 0.46),
      Offset(0.94, 0.62),
      Offset(0.12, 0.74),
      Offset(0.54, 0.7),
    ];

    for (var index = 0; index < locations.length; index++) {
      final drift = (progress * 0.14 + index * 0.19) % 0.18;
      final point = Offset(
        locations[index].dx * size.width,
        ((locations[index].dy + drift) % 0.86) * size.height,
      );
      final shimmer = (math.sin(progress * math.pi * 2 + index * 1.4) + 1) / 2;
      _drawSnowflake(
        canvas,
        point,
        radius: 4.4 + (index % 3) * 1.3,
        opacity: 0.12 + shimmer * 0.14,
        rotation: progress * math.pi * 2 + index,
      );
    }
  }

  void _drawSnowflake(
    Canvas canvas,
    Offset center, {
    required double radius,
    required double opacity,
    required double rotation,
  }) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(opacity)
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    for (var arm = 0; arm < 6; arm++) {
      canvas.save();
      canvas.rotate(arm * math.pi / 3);
      canvas.drawLine(Offset.zero, Offset(0, -radius), paint);
      canvas.drawLine(
        Offset(0, -radius * 0.52),
        Offset(-radius * 0.22, -radius * 0.76),
        paint,
      );
      canvas.drawLine(
        Offset(0, -radius * 0.52),
        Offset(radius * 0.22, -radius * 0.76),
        paint,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SnowfallPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// Animated 3D Subject Card Widget
class _AnimatedSubjectCard extends StatefulWidget {
  final Subject subject;
  final int index;
  final VoidCallback onTap;

  const _AnimatedSubjectCard({
    required this.subject,
    required this.index,
    required this.onTap,
  });

  @override
  State<_AnimatedSubjectCard> createState() => _AnimatedSubjectCardState();
}

class _AnimatedSubjectCardState extends State<_AnimatedSubjectCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _slideAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: Duration(milliseconds: 380 + (widget.index * 45)),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.96,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _slideAnimation = Tween<double>(
      begin: 18.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    Future.delayed(Duration(milliseconds: widget.index * 45), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _controller.value,
          child: Transform.translate(
            offset: Offset(0, _slideAnimation.value),
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: MouseRegion(
                onEnter: (_) => setState(() => _isHovered = true),
                onExit: (_) => setState(() => _isHovered = false),
                child: GestureDetector(
                  onTap: widget.onTap,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateX(_isHovered ? -0.05 : 0.0)
                      ..rotateY(_isHovered ? 0.05 : 0.0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      transform: Matrix4.translationValues(
                        0,
                        _isHovered ? -8 : 0,
                        0,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFE8C66E,
                            ).withOpacity(_isHovered ? 0.34 : 0.17),
                            blurRadius: _isHovered ? 18 : 11,
                            offset: Offset(0, _isHovered ? 10 : 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: const [
                                Color(0xFFA32A32),
                                Color(0xFF4A1219),
                              ],
                            ),
                          ),
                          child: Stack(
                            children: [
                              // Background pattern
                              Positioned(
                                right: -20,
                                top: -20,
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(
                                      0xFFE8C66E,
                                    ).withOpacity(0.1),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: -30,
                                bottom: -30,
                                child: Container(
                                  width: 120,
                                  height: 120,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(
                                      0xFFE8C66E,
                                    ).withOpacity(0.07),
                                  ),
                                ),
                              ),
                              // Content
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFFE8C66E,
                                            ).withOpacity(0.16),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Icon(
                                            _getSubjectIcon(
                                              widget.subject.name,
                                            ),
                                            color: const Color(0xFFFFD976),
                                            size: 32,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            widget.subject.name,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                            maxLines: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _getSubjectIcon(String subjectName) {
    switch (subjectName.toLowerCase()) {
      case 'mathematics':
        return Icons.calculate_rounded;
      case 'history':
        return Icons.history_edu_rounded;
      case 'science':
        return Icons.science_rounded;
      case 'english':
        return Icons.menu_book_rounded;
      case 'physics':
        return Icons.bolt_rounded;
      case 'chemistry':
        return Icons.biotech_rounded;
      case 'geography':
        return Icons.public_rounded;
      case 'hindi':
        return Icons.translate_rounded;
      case 'political science':
        return Icons.account_balance_rounded;
      case 'business studies':
        return Icons.business_rounded;
      case 'accountancy':
        return Icons.account_balance_wallet_rounded;
      case 'economics':
        return Icons.trending_up_rounded;
      case 'music lessons':
        return Icons.music_note_rounded;
      case 'baking lessons':
        return Icons.cake_rounded;
      default:
        return Icons.school_rounded;
    }
  }
}
