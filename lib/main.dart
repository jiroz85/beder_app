import 'package:flutter/foundation.dart';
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
      builder: (context, child) {
        if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
        return wrapInMobileFrame(child);
      },
      home: initialScreen,
    );
  }

  /// Wraps the app in a 4-sided realistic smartphone frame on wide web viewports.
  static Widget wrapInMobileFrame(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 480) return child;

        const double phoneWidth = 390;
        const double phoneHeight = 812;
        const double bezel = 11;
        const double sideButtonWidth = 3;
        final mq = MediaQuery.of(context);

        return ColoredBox(
          color: const Color(0xFF0B1120),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: phoneWidth + (bezel * 2) + (sideButtonWidth * 2),
                  height: phoneHeight + (bezel * 2),
                  child: Stack(
                    children: [
                      // Left side hardware buttons (Action + Volume Up / Down)
                      Positioned(
                        left: 0,
                        top: 116,
                        child: _sideHardwareButton(sideButtonWidth, 26),
                      ),
                      Positioned(
                        left: 0,
                        top: 158,
                        child: _sideHardwareButton(sideButtonWidth, 48),
                      ),
                      Positioned(
                        left: 0,
                        top: 216,
                        child: _sideHardwareButton(sideButtonWidth, 48),
                      ),

                      // Right side hardware button (Power)
                      Positioned(
                        right: 0,
                        top: 170,
                        child: _sideHardwareButton(sideButtonWidth, 68),
                      ),

                      // Main 4-sided phone chassis
                      Positioned.fill(
                        left: sideButtonWidth,
                        right: sideButtonWidth,
                        child: Container(
                          padding: const EdgeInsets.all(bezel),
                          decoration: BoxDecoration(
                            color: const Color(0xFF090D16),
                            borderRadius: BorderRadius.circular(46),
                            border: Border.all(
                              color: const Color(0xFF475569),
                              width: 2.5,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black87,
                                blurRadius: 40,
                                offset: Offset(0, 20),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(35),
                            child: Stack(
                              children: [
                                // App viewport constrained to mobile dimensions
                                MediaQuery(
                                  data: mq.copyWith(
                                    size: const Size(phoneWidth, phoneHeight),
                                    padding: const EdgeInsets.only(top: 34, bottom: 16),
                                    viewPadding: const EdgeInsets.only(top: 34, bottom: 16),
                                  ),
                                  child: SizedBox(
                                    width: phoneWidth,
                                    height: phoneHeight,
                                    child: child,
                                  ),
                                ),

                                // Top status bar + Dynamic Island camera cutout
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  height: 34,
                                  child: IgnorePointer(
                                    child: Container(
                                      color: const Color(0xFF090D16),
                                      padding: const EdgeInsets.symmetric(horizontal: 20),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            '9:41',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                          Container(
                                            width: 96,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              color: Colors.black,
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(
                                                color: const Color(0xFF1E293B),
                                                width: 1,
                                              ),
                                            ),
                                            child: Align(
                                              alignment: const Alignment(0.65, 0),
                                              child: Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: const Color(0xFF0F172A),
                                                  border: Border.all(
                                                    color: const Color(0xFF3B82F6).withValues(alpha: 0.45),
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.signal_cellular_alt_rounded, color: Colors.white, size: 13),
                                              SizedBox(width: 4),
                                              Icon(Icons.wifi_rounded, color: Colors.white, size: 13),
                                              SizedBox(width: 4),
                                              Icon(Icons.battery_full_rounded, color: Colors.white, size: 14),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // Bottom phone gesture home indicator
                                Positioned(
                                  bottom: 5,
                                  left: 0,
                                  right: 0,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Container(
                                        width: 118,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: const Color(0x66334155),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _sideHardwareButton(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF64748B),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
