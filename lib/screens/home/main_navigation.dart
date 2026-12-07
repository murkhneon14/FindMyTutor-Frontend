import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../services/global_notification_manager.dart';
import '../../services/fcm_service.dart';
import 'explore_screen.dart';
import 'messages_screen.dart';
import 'account_screen.dart';
import 'spaces_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key, this.initialIndex = 1});

  final int initialIndex; // 0=Messages, 1=Explore, 2=Spaces, 3=Account

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  bool _spacesEditing = false;
  final GlobalNotificationManager _notificationManager =
      GlobalNotificationManager();
  late PageController _pageController;
  // Drives the quick fade-through used when jumping between far-apart tabs.
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final Animation<double> _tabFadeCurve = CurvedAnimation(
    parent: _tabFade,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _pageController = PageController(initialPage: _currentIndex);
    print('🔔 MainNavigation initState - setting up notification manager');
    // Initialize global notification manager after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        print(
          '🔔 MainNavigation: Initializing notification manager with context',
        );
        _notificationManager.initialize(context);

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
    _tabFade.dispose();
    super.dispose();
  }

  late final List<Widget> _screens = [
    const MessagesScreen(),
    const ExploreScreen(),
    SpacesScreen(
      onEditingChanged: (editing) {
        if (mounted) setState(() => _spacesEditing = editing);
      },
      onOpenMessages: () => _goToTab(0),
    ),
    const AccountScreen(),
  ];

  /// Neighbouring tabs slide across; tabs further apart fade through, so the
  /// tab in between never flashes past.
  void _goToTab(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    final distance = (index - _currentIndex).abs();
    if (distance == 1) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _pageController.jumpToPage(index);
      _tabFade.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Let the pages scroll underneath the floating frosted bar.
      extendBody: true,
      body: AnimatedBuilder(
        animation: _tabFadeCurve,
        builder: (context, child) => Opacity(
          opacity: _tabFadeCurve.value,
          child: Transform.scale(
            scale: 0.98 + 0.02 * _tabFadeCurve.value,
            child: child,
          ),
        ),
        child: PageView(
        controller: _pageController,
        onPageChanged: (index) {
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
    (
      Icons.auto_awesome_mosaic_outlined,
      Icons.auto_awesome_mosaic_rounded,
      'Spaces',
    ),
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
