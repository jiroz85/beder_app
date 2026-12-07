import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/dashboard_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  // Ensure Flutter engine bindings are initialized before calling async code
  WidgetsFlutterBinding.ensureInitialized();

  // Check if the shop owner has already completed the initial setup
  final prefs = await SharedPreferences.getInstance();
  final bool isOnboarded = prefs.getBool('is_onboarded') ?? false;
  final bool pinEnabled = prefs.getBool('pin_enabled') ?? false;
  final String shopName = prefs.getString('shop_name') ?? 'የሱቅ ደብተር';

  runApp(
    BederApp(
      isOnboarded: isOnboarded,
      pinEnabled: pinEnabled,
      shopName: shopName,
    ),
  );
}

class BederApp extends StatelessWidget {
  final bool isOnboarded;
  final bool pinEnabled;
  final String shopName;

  const BederApp({
    super.key,
    required this.isOnboarded,
    this.pinEnabled = false,
    required this.shopName,
  });

  @override
  Widget build(BuildContext context) {
    final Widget initialScreen = !isOnboarded
        ? const OnboardingScreen()
        : (pinEnabled ? const PinLockScreen() : const DashboardScreen());

    return MaterialApp(
      title: 'Beder Debter',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: initialScreen,
    );
  }
}
