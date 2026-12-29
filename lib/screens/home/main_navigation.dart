import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/features.dart';
import '../../services/apple_purchase_service.dart';
import '../../services/moderation_service.dart';
import '../../config/theme.dart';
import '../../services/global_notification_manager.dart';
import '../../services/fcm_service.dart';
import '../../services/app_update_service.dart';
import 'explore_screen.dart';
import 'messages_screen.dart';
import 'account_screen.dart';
import 'quick_request_screen.dart';
// Spaces is hidden from the nav bar for now; see _screens below.
// import 'spaces_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key, this.initialIndex = 1});

  final int initialIndex; // 0=Messages, 1=Explore, 2=Quick Request, 3=Account

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with TickerProviderStateMixin {
  late int _currentIndex;
  bool _spacesEditing = false;
  final GlobalNotificationManager _notificationManager =
      GlobalNotificationManager();
  late PageController _pageController;
  // Fade-through on tab taps: page visibility (1 = fully shown).
  late final AnimationController _pageFade = AnimationController(
    vsync: this,
    value: 1,
  );
  bool _fadingIn = false; // false: old page leaving, true: new page arriving
  double _direction = 1; // +1 moving to a tab on the right, -1 to the left
  int _transitionId = 0;
  late int _targetIndex;


  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _pageController = PageController(initialPage: _currentIndex);
    _targetIndex = _currentIndex;
    print('🔔 MainNavigation initState - setting up notification manager');
    // Initialize global notification manager after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        print(
          '🔔 MainNavigation: Initializing notification manager with context',
        );
        _notificationManager.initialize(context);

        // Ask users on an older Play Store version to update.
        AppUpdateService.checkForUpdate(context);

        // Confirm any Apple payment left over from an earlier session.
        if (useApplePurchases) ApplePurchaseService.instance.start();
        ModerationService.instance.loadBlocked();

        // Handle pending initial message from terminated state
        // Wait a bit more to ensure navigator is fully ready
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) {
          await FCMService().handlePendingInitialMessage();
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Update context when widget rebuilds
    if (mounted) {
      _notificationManager.updateContext(context);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pageFade.dispose();
    _quickRequestOpen.dispose();
    super.dispose();
  }

  late final List<Widget> _screens = [
    const MessagesScreen(),
    ExploreScreen(onOpenQuickRequests: _openQuickRequests),
    // Spaces is hidden for now. To bring it back, restore this entry (and its
    // import and nav item) in place of the Quick Request tab:
    // SpacesScreen(
    //   onEditingChanged: (editing) {
    //     if (mounted) setState(() => _spacesEditing = editing);
    //   },
    //   onOpenMessages: () => _goToTab(0),
    // ),
    _QuickRequestTab(
      requests: _quickRequestOpen,
      onOpenAccount: () => _goToTab(3),
    ),
    const AccountScreen(),
  ];

  /// Each Explore tap bumps the serial so a repeat tap still reaches the tab.
  final ValueNotifier<QuickRequestOpen?> _quickRequestOpen =
      ValueNotifier<QuickRequestOpen?>(null);

  /// Explore's quick request button: jump to the Quick Request tab, on the
  /// section that fits the role (teachers: nearby requests, students: post).
  void _openQuickRequests(String role) {
    _quickRequestOpen.value = QuickRequestOpen(
      role: role,
      innerTab: role == 'teacher' ? 0 : 1,
      serial: (_quickRequestOpen.value?.serial ?? 0) + 1,
    );
    _goToTab(2);
  }

  /// Shared-axis switch for every tab tap: the old page fades out drifting
  /// away, the new one fades in drifting into place from the side of the tab
  /// you picked. A new tap mid-transition redirects from wherever the fade is.
  Future<void> _goToTab(int index) async {
    if (index == _targetIndex) return;
    HapticFeedback.selectionClick();
    _targetIndex = index;
    final id = ++_transitionId;
    setState(() {
      _direction = index > _currentIndex ? 1 : -1;
      _currentIndex = index;
      _fadingIn = false;
    });
    try {
      await _pageFade
          .animateTo(
            0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeIn,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || id != _transitionId) return;
    _pageController.jumpToPage(index);
    setState(() => _fadingIn = true);
    try {
      await _pageFade
          .animateTo(
            1,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted && id == _transitionId) setState(() => _fadingIn = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Let the pages scroll underneath the floating frosted bar.
      extendBody: true,
      body: AnimatedBuilder(
        animation: _pageFade,
        builder: (context, child) {
          // Old page drifts out away from the new tab; the new one drifts in
          // from that side. Short 30 px shift keeps it light and smooth.
          final hidden = 1 - _pageFade.value;
          final dx = (_fadingIn ? 30.0 : -30.0) * _direction * hidden;
          return Opacity(
            opacity: _pageFade.value,
            child: Transform.translate(offset: Offset(dx, 0), child: child),
          );
        },
        child: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          // Finger swipes (and the jump inside a fade-through) land here.
          _targetIndex = index;
          setState(() {
            _currentIndex = index;
          });
        },
        physics: _spacesEditing
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        children: _screens,
        ),
      ),
      bottomNavigationBar: Consumer<ThemeNotifier>(
        builder: (context, themeNotifier, _) =>
            _buildFrostedNavBar(themeNotifier.isDarkMode),
      ),
    );
  }

  static const List<(IconData, IconData, String)> _navItems = [
    (
      Icons.chat_bubble_outline_rounded,
      Icons.chat_bubble_rounded,
      'Messages',
    ),
    (Icons.explore_outlined, Icons.explore, 'Explore'),
    // Spaces (hidden for now): Icons.auto_awesome_mosaic_outlined /
    // Icons.auto_awesome_mosaic_rounded.
    (Icons.bolt_outlined, Icons.bolt_rounded, 'Quick Request'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
  ];

  /// Floating frosted-glass pill with a highlight that slides to the active
  /// tab (Apple-style).
  Widget _buildFrostedNavBar(bool isDarkMode) {
    const radius = 34.0;
    final enabled = !_spacesEditing;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 4),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: enabled ? 1 : 0.5,
          child: DecoratedBox(
            // Soft shadow outside the clip so it isn't cut off.
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDarkMode ? 0.45 : 0.12),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 66,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDarkMode
                          ? [
                              Colors.white.withOpacity(0.10),
                              Colors.white.withOpacity(0.03),
                            ]
                          : [
                              // Clear glass: the page shows through.
                              Colors.white.withOpacity(0.34),
                              Colors.white.withOpacity(0.16),
                            ],
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(isDarkMode ? 0.18 : 0.55),
                      width: 1,
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slotWidth =
                          constraints.maxWidth / _navItems.length;
                      return Stack(
                        children: [
                          // Sliding highlight behind the active icon.
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeOutCubic,
                            left: slotWidth * _currentIndex,
                            top: 0,
                            bottom: 0,
                            width: slotWidth,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(radius - 6),
                                color: isDarkMode
                                    ? Colors.white.withOpacity(0.16)
                                    : Colors.white.withOpacity(0.55),
                                border: Border.all(
                                  color: Colors.white.withOpacity(
                                    isDarkMode ? 0.12 : 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (var i = 0; i < _navItems.length; i++)
                                Expanded(
                                  child: _buildNavItem(
                                    index: i,
                                    isDarkMode: isDarkMode,
                                    enabled: enabled,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required bool isDarkMode,
    bool enabled = true,
  }) {
    final (icon, activeIcon, label) = _navItems[index];
    final isActive = _currentIndex == index;
    final color = isActive
        ? (isDarkMode ? Colors.white : AppTheme.primaryColor)
        : (isDarkMode ? Colors.white70 : Colors.black54);

    return Semantics(
      label: label,
      selected: isActive,
      button: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => _goToTab(index) : null,
          child: Center(
            child: AnimatedScale(
              scale: isActive ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  isActive ? activeIcon : icon,
                  key: ValueKey(isActive),
                  color: color,
                  size: 26,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quick Request Panel as a nav tab. The panel needs the user's role up front
/// (it decides the teacher vs student tabs), so read it before building.
class _QuickRequestTab extends StatefulWidget {
  const _QuickRequestTab({required this.requests, required this.onOpenAccount});

  final ValueListenable<QuickRequestOpen?> requests;
  final VoidCallback onOpenAccount;

  @override
  State<_QuickRequestTab> createState() => _QuickRequestTabState();
}

class _QuickRequestTabState extends State<_QuickRequestTab>
    with AutomaticKeepAliveClientMixin {
  String? _role;
  bool _loaded = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.requests.addListener(_onOpenRequest);
    _loadRole();
  }

  @override
  void dispose() {
    widget.requests.removeListener(_onOpenRequest);
    super.dispose();
  }

  // Explore already knows the role; use it if prefs had none when we loaded.
  void _onOpenRequest() {
    final role = widget.requests.value?.role;
    if (role != null && role != _role && mounted) {
      setState(() {
        _role = role;
        _loaded = true;
      });
    }
  }

  Future<void> _loadRole() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _role ??= prefs.getString('user_role');
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final role = _role;
    if (role == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to use Quick Requests.')),
      );
    }
    return QuickRequestScreen(
      key: ValueKey(role),
      userRole: role,
      initialTab: widget.requests.value?.innerTab ?? (role == 'teacher' ? 0 : 1),
      embedded: true,
      openRequests: widget.requests,
      onOpenAccount: widget.onOpenAccount,
    );
  }
}