import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';
import 'pin_lock_screen.dart';

/// PAGE 1: Shop Welcome & Quick Setup Screen (የመጀመሪያ ማስተካከያ)
/// 
/// Why this screen is built this way:
/// 1. ZERO FRICTION: No email, no password, no OTP.
/// 2. LANGUAGE FIRST: Shopkeeper picks their language in 1 tap.
/// 3. INSTANT PERSISTENCE: Data saves locally into the phone's storage.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // 1. Text Controllers: These capture whatever the user types on the screen.
  final TextEditingController _shopNameController = TextEditingController();
  final TextEditingController _ownerNameController = TextEditingController();
  final TextEditingController _ownerPhoneController = TextEditingController();

  // 2. Active Language: 'en' = English (default), 'om' = Afaan Oromo, 'am' = Amharic.
  String _selectedLanguage = 'en';

  bool _hasExistingShop = false;

  @override
  void initState() {
    super.initState();
    _loadExistingShopProfile();
  }

  Future<void> _loadExistingShopProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final shopName = prefs.getString('shop_name');
    final ownerName = prefs.getString('owner_name') ?? '';
    final ownerPhone = prefs.getString('owner_phone') ?? '';
    final lang = prefs.getString('language') ?? 'en';

    if (!mounted) return;
    if (shopName != null && shopName.isNotEmpty) {
      setState(() {
        _shopNameController.text = shopName;
        _ownerNameController.text = ownerName;
        _ownerPhoneController.text = ownerPhone;
        _selectedLanguage = (lang == 'om' || lang == 'am') ? lang : 'en';
        _hasExistingShop = true;
      });
    }
  }

  // 3. Simple in-memory translation dictionary for Page 1
  final Map<String, Map<String, String>> _localizedStrings = {
    'am': {
      'title': 'የሱቅ ደብተር',
      'subtitle': 'የእርስዎ ፈጣን እና የግል የብድር መዝገቢያ',
      'language_label': 'ቋንቋ ይምረጡ / Choose Language',
      'shop_name_label': 'የሱቅዎ ስም *',
      'shop_name_hint': 'ለምሳሌ፦ አበበ ሱቅ ወይም ቦሌ ሚኒማርኬት',
      'shop_name_error': 'እባክዎ የሱቅዎን ስም ያስገቡ',
      'owner_name_label': 'የባለቤቱ ስም (አስገዳጅ አይደለም)',
      'owner_name_hint': 'ለምሳሌ፦ አበበ ከበደ',
      'owner_phone_label': 'የባለቤቱ ስልክ ቁጥር (አስገዳጅ አይደለም)',
      'owner_phone_hint': 'ለምሳሌ፦ 0911234567 ወይም 0712345678',
      'start_button': 'ጀምር (Start Using)',
      'open_shop_btn': 'ወደ ሱቅ ደብተር ግባ (Open Ledger)',
      'footer_note': '100% ነፃ • ኢንተርኔት አይፈልግም • መረጃዎ በስልክዎ ብቻ ይቀመጣል',
    },
    'om': {
      'title': 'Suuqi Debter',
      'subtitle': 'Galmee liqii suuqi keessanii kan saffisaa fi amansiisaa',
      'language_label': 'Afaan Filadhaa',
      'shop_name_label': 'Maqaa Suuqi *',
      'shop_name_hint': 'Fkn: Suuqi Caalaa',
      'shop_name_error': 'Mee maqaa suuqi keessanii galchaa',
      'owner_name_label': 'Maqaa Abbaa Suuqi (Dirqama miti)',
      'owner_name_hint': 'Fkn: Caalaa Tolasaa',
      'owner_phone_label': 'Lakkoofsa Bilbila Abbaa Suuqi (Dirqama miti)',
      'owner_phone_hint': 'Fkn: 0911234567 ykn 0712345678',
      'start_button': 'Jalqabi',
      'open_shop_btn': 'Gara Debter Suuqi Seeni',
      'footer_note': '100% Bilisa • Intarneetii hin barbaadu • Bilbila keessan qofarratti taa\'a',
    },
    'en': {
      'title': 'Beder Debter',
      'subtitle': 'Your fast, private, offline shop credit ledger',
      'language_label': 'Choose Language',
      'shop_name_label': 'Shop Name *',
      'shop_name_hint': 'e.g. Abebe Kiosk or Bole Minimarket',
      'shop_name_error': 'Please enter your shop name',
      'owner_name_label': 'Owner Name (Optional)',
      'owner_name_hint': 'e.g. Abebe Kebede',
      'owner_phone_label': 'Owner Phone Number (Optional)',
      'owner_phone_hint': 'e.g. 0911234567 or 0712345678',
      'start_button': 'Start Using',
      'open_shop_btn': 'Open Shop Ledger',
      'footer_note': '100% Free • Works Offline • Your data stays on your phone',
    },
  };

  String _t(String key) {
    return _localizedStrings[_selectedLanguage]?[key] ?? key;
  }

  // 4. Save shop setup to phone's local storage and proceed
  Future<void> _saveAndProceed() async {
    final shopName = _shopNameController.text.trim();

    if (shopName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('shop_name_error')),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }

    final ownerName = _ownerNameController.text.trim();
    final ownerPhone = _ownerPhoneController.text.trim();

    // SharedPreferences writes to the phone's local storage
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('shop_name', shopName);
    await prefs.setString('owner_name', ownerName);
    await prefs.setString('owner_phone', ownerPhone);
    if ((prefs.getString('telebirr_account') ?? '').isEmpty && ownerPhone.isNotEmpty) {
      await prefs.setString('telebirr_account', ownerPhone);
    }
    await prefs.setString('language', _selectedLanguage);
    await prefs.setBool('is_onboarded', true);

    if (!mounted) return;

    final pinEnabled = prefs.getBool('pin_enabled') ?? false;

    // If PIN lock is enabled, go to PIN verification screen first
    if (pinEnabled) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const PinLockScreen(),
        ),
      );
    } else {
      // Navigate directly to Page 2 (Main Dashboard)
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const DashboardScreen(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _ownerNameController.dispose();
    _ownerPhoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              
              // Top Icon & App Branding
              Center(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryNavy.withValues(alpha: 0.18),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 90,
                      height: 90,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                _t('title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 6),

              Text(
                _t('subtitle'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 32),

              // Language Selector Segment
              Text(
                _t('language_label'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  _buildLanguageButton(code: 'en', label: 'English'),
                  const SizedBox(width: 8),
                  _buildLanguageButton(code: 'om', label: 'Oromoo'),
                  const SizedBox(width: 8),
                  _buildLanguageButton(code: 'am', label: 'አማርኛ'),
                ],
              ),
              const SizedBox(height: 28),

              // Shop Name Input Field
              Text(
                _t('shop_name_label'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _shopNameController,
                decoration: InputDecoration(
                  hintText: _t('shop_name_hint'),
                  prefixIcon: const Icon(Icons.storefront_rounded, color: AppTheme.primaryBlue),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),

              // Owner Name Input Field (Optional)
              Text(
                _t('owner_name_label'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _ownerNameController,
                decoration: InputDecoration(
                  hintText: _t('owner_name_hint'),
                  prefixIcon: const Icon(Icons.person_rounded, color: Colors.grey),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),

              // Owner Phone Number Input Field (Optional)
              Text(
                _t('owner_phone_label'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _ownerPhoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: _t('owner_phone_hint'),
                  prefixIcon: const Icon(Icons.phone_rounded, color: AppTheme.accentGreen),
                ),
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 36),

              // Start Using / Open Ledger Button
              ElevatedButton(
                onPressed: _saveAndProceed,
                child: Text(_hasExistingShop ? _t('open_shop_btn') : _t('start_button')),
              ),
              const SizedBox(height: 24),

              // Privacy & Offline Trust Note
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: Text(
                  '🛡️ ${_t('footer_note')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // Helper widget to build the language toggle buttons
  Widget _buildLanguageButton({required String code, required String label}) {
    final bool isSelected = _selectedLanguage == code;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedLanguage = code;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryNavy : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.primaryNavy : AppTheme.cardBorder,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
