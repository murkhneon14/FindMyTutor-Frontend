import 'package:flutter/material.dart';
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
    super.dispose();
  }

  late final List<Widget> _screens = [
    const MessagesScreen(),
    const ExploreScreen(),
    SpacesScreen(
      onEditingChanged: (editing) {
        if (mounted) setState(() => _spacesEditing = editing);
      },
      onOpenMessages: () => _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
      ),
    ),
    const AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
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
      bottomNavigationBar: Consumer<ThemeNotifier>(
        builder: (context, themeNotifier, _) {
          final isDarkMode = themeNotifier.isDarkMode;
          return Container(
            decoration: BoxDecoration(
              color: isDarkMode ? AppTheme.darkCardColor : Colors.white,
              boxShadow: [
                BoxShadow(
                  color: isDarkMode
                      ? Colors.black.withOpacity(0.3)
                      : Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      icon: Icons.chat_bubble_outline_rounded,
                      activeIcon: Icons.chat_bubble_rounded,
                      label: 'Messages',
                      index: 0,
                      isDarkMode: isDarkMode,
                      enabled: !_spacesEditing,
                    ),
                    _buildNavItem(
                      icon: Icons.explore_outlined,
                      activeIcon: Icons.explore,
                      label: 'Explore',
                      index: 1,
                      isDarkMode: isDarkMode,
                      enabled: !_spacesEditing,
                    ),
                    _buildNavItem(
                      icon: Icons.auto_awesome_mosaic_outlined,
                      activeIcon: Icons.auto_awesome_mosaic_rounded,
                      label: 'Spaces',
                      index: 2,
                      isDarkMode: isDarkMode,
                      enabled: !_spacesEditing,
                    ),
                    _buildNavItem(
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      label: 'Account',
                      index: 3,
                      isDarkMode: isDarkMode,
                      enabled: !_spacesEditing,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
    required bool isDarkMode,
    bool enabled = true,
  }) {
    final isActive = _currentIndex == index;

    return GestureDetector(
      onTap: enabled
          ? () {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
              );
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? AppTheme.primaryColor.withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isActive ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: Icon(
                isActive ? activeIcon : icon,
                color: isActive
                    ? AppTheme.primaryColor
                    : isDarkMode
                    ? Colors.white70
                    : AppTheme.textSecondary,
                size: 26,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive
                    ? AppTheme.primaryColor
                    : isDarkMode
                    ? Colors.white70
                    : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
