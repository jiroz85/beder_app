import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/onboarding_screen.dart';
import 'screens/dashboard_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  // Ensure Flutter engine bindings are initialized before calling async code
  WidgetsFlutterBinding.ensureInitialized();

  // Check if the shop owner has already completed the initial setup
  final prefs = await SharedPreferences.getInstance();
  final bool isOnboarded = prefs.getBool('is_onboarded') ?? false;
  final String shopName = prefs.getString('shop_name') ?? 'የሱቅ ደብተር';

  runApp(BederApp(isOnboarded: isOnboarded, shopName: shopName));
}

class BederApp extends StatelessWidget {
  final bool isOnboarded;
  final String shopName;

  const BederApp({
    super.key,
    required this.isOnboarded,
    required this.shopName,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'የሱቅ ደብተር (Beder)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // If already onboarded, goes straight to Page 2 (Dashboard); otherwise opens Page 1
      home: isOnboarded ? const DashboardScreen() : const OnboardingScreen(),
    );
  }
}
