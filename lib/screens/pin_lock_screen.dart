import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';

/// PIN Lock Screen: Guards the app if PIN security is enabled
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _enteredPin = '';
  String _actualPin = '';
  String _shopName = 'Beder Debter';
  String _language = 'en';
  String _errorMsg = '';

  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  Future<void> _loadPin() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final lang = prefs.getString('language') ?? 'en';
    setState(() {
      _actualPin = prefs.getString('pin_code') ?? '1234';
      _shopName = prefs.getString('shop_name') ?? 'Beder Debter';
      _language = (lang == 'am' || lang == 'om') ? lang : 'en';
    });
  }

  String _t(String key) {
    const dict = {
      'en': {
        'prompt': 'Enter 4-Digit Security PIN',
        'incorrect': 'Incorrect PIN. Please try again.',
      },
      'om': {
        'prompt': 'Koodii PIN Nageenyaa Digit 4 Galchaa',
        'incorrect': 'Koodiin dogoggora. Irra deebi\'ii yaali.',
      },
      'am': {
        'prompt': 'ባለ 4-አሃዝ የደህንነት ፒን ያስገቡ',
        'incorrect': 'የተሳሳተ ፒን ነው። እባክዎ እንደገና ይሞክሩ።',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  void _onNumberTap(String number) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += number;
        _errorMsg = '';
      });

      if (_enteredPin.length == 4) {
        _verifyPin();
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMsg = '';
      });
    }
  }

  void _verifyPin() {
    if (_enteredPin == _actualPin) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
      );
    } else {
      setState(() {
        _enteredPin = '';
        _errorMsg = _t('incorrect');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40).clamp(0.0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 12),
                        const Icon(Icons.lock_rounded, size: 56, color: AppTheme.primaryNavy),
                        const SizedBox(height: 12),
                        Text(
                          _shopName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _t('prompt'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        const SizedBox(height: 24),

                        // PIN Indicator Dots
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (index) {
                            final filled = index < _enteredPin.length;
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 10),
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: filled ? AppTheme.primaryNavy : Colors.grey.shade300,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 12),

                        if (_errorMsg.isNotEmpty)
                          Text(
                            _errorMsg,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.accentRed,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Custom Keypad
                    Column(
                      children: [
                        _buildKeypad(),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['1', '2', '3'].map((n) => _buildKey(n)).toList(),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['4', '5', '6'].map((n) => _buildKey(n)).toList(),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['7', '8', '9'].map((n) => _buildKey(n)).toList(),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: 72, height: 72),
            _buildKey('0'),
            SizedBox(
              width: 72,
              height: 72,
              child: IconButton(
                icon: const Icon(Icons.backspace_outlined, size: 28),
                onPressed: _onBackspace,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKey(String text) {
    return SizedBox(
      width: 72,
      height: 72,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          shape: const CircleBorder(),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 1,
          side: const BorderSide(color: AppTheme.cardBorder),
        ),
        onPressed: () => _onNumberTap(text),
        child: Text(
          text,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
