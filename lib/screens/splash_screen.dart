import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'onboarding/onboarding_screen.dart';
import 'auth/auth_choice_screen.dart';
import 'auth/signup_step2_screen.dart';
import 'home/main_navigation.dart';
import '../services/app_cache.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkOnboardingStatus();
  }

  Future<void> _checkOnboardingStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final hasCompletedOnboarding = prefs.getBool('hasCompletedOnboarding') ?? false;
    final authToken = prefs.getString('auth_token');
    final isLoggedIn = authToken != null && authToken.isNotEmpty;
    print('🟦 Splash -> hasCompletedOnboarding=$hasCompletedOnboarding isLoggedIn=$isLoggedIn');
    
    // Start loading what the main tabs need (profile, location, banners,
    // Spaces) while the logo is showing, instead of a fixed delay.
    final preload = AppCache.instance.preload(isLoggedIn ? authToken : null);

    if (mounted) {
      Widget nextScreen;
      
      if (!hasCompletedOnboarding) {
        // First time - show onboarding
        nextScreen = const OnboardingScreen();
        print('➡️ Navigating to Onboarding');
      } else if (isLoggedIn) {
        // Check if profile is complete before going to main app
        nextScreen = await _getNextScreenForLoggedInUser(authToken!);
        // Give the preload a moment to finish so Explore opens with its
        // banners ready. Anything slower keeps loading in the background.
        try {
          await preload.timeout(const Duration(milliseconds: 2500));
        } catch (_) {}
      } else {
        // Onboarding done but not logged in - show auth screen
        nextScreen = const AuthChoiceScreen();
        print('➡️ Navigating to AuthChoiceScreen');
      }
      
      if (!mounted) return;
      // Cross-fade from the logo into the app instead of a hard cut.
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
    }
  }

  /// Check if the logged-in user has completed their profile.
  /// If not, redirect them to SignupStep2Screen to finish setup.
  Future<Widget> _getNextScreenForLoggedInUser(String token) async {
    try {
      // Shared with Explore/Account/Spaces through AppCache, so the profile
      // is fetched once at startup instead of once per screen.
      final response = await AppCache.instance.getMe(
        token,
        timeout: const Duration(seconds: 5),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>?;

        if (user != null) {
          final role = user['role']?.toString() ?? 'student';
          final hasTeacherProfile = user['teacherProfile'] != null;
          final hasStudentProfile = user['studentProfile'] != null;

          final isProfileComplete =
              (role == 'teacher' && hasTeacherProfile) ||
              (role == 'student' && hasStudentProfile);

          if (!isProfileComplete) {
            print('⚠️ Profile incomplete — redirecting to SignupStep2');
            return SignupStep2Screen(
              name: user['name']?.toString() ?? '',
              phone: user['phone']?.toString() ?? '',
              userType: role,
            );
          }
        }
      } else if (response.statusCode == 401) {
        // Token expired/invalid — clear it and go to auth
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('auth_token');
        print('🔑 Token invalid — redirecting to AuthChoiceScreen');
        return const AuthChoiceScreen();
      }
    } catch (e) {
      print('❌ Profile check failed: $e — proceeding to MainNavigation');
    }

    // Default: profile is complete or check failed, go to main app
    print('➡️ Navigating to MainNavigation');
    return const MainNavigation();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/logo.png',
                width: screenWidth * 0.6,
              ),
              SizedBox(height: screenHeight * 0.03),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
