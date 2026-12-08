import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/database_helper.dart';
import '../services/date_formatter.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';
import '../theme/app_theme.dart';
import 'customers_screen.dart';
import 'give_credit_screen.dart';
import 'record_payment_screen.dart';
import 'settings_screen.dart';
import 'customer_detail_screen.dart';

/// PAGE 2: Main Dashboard Screen (ዋና ዳሽቦርድ)
/// 
/// Why this screen is built this way:
/// 1. INSTANT CLARITY: The shopkeeper sees their total outstanding credit in 1 second.
/// 2. DAILY CASHFLOW: Clear separation between Credit Given vs Cash Collected today.
/// 3. ACTION-ORIENTED: Two massive buttons for [+ Give Credit] and [+ Receive Payment].
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _shopName = 'Beder Debter';
  String _language = 'en';
  bool _useEthiopianCalendar = false;

  double _totalDebt = 0.0;
  double _todayCollected = 0.0;
  double _todayCredit = 0.0;
  int _debtorsCount = 0;
  List<TransactionRecord> _recentTransactions = [];
  List<Customer> _highRiskCustomers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData({bool silent = false}) async {
    // Only show full-screen loader on initial cold start if we don't have data
    if (!silent && _recentTransactions.isEmpty && _totalDebt == 0.0) {
      setState(() => _isLoading = true);
    }

    final prefs = await SharedPreferences.getInstance();
    final shopName = prefs.getString('shop_name') ?? 'Beder Debter';
    final useEthiopian = prefs.getBool('use_ethiopian_calendar') ?? false;
    // Default to 'en' (English)
    String language = prefs.getString('language') ?? 'en';
    // If it was still stored as 'am' from the first launch, set it to 'en'
    if (language != 'en' && language != 'om' && language != 'am') {
      language = 'en';
    }

    // High performance consolidated parallel query
    final metrics = await DatabaseHelper.instance.getDashboardMetrics();
    final highRiskCustomers = await DatabaseHelper.instance.getHighRiskCustomers();

    if (!mounted) return;
    setState(() {
      _shopName = shopName;
      _language = language;
      _useEthiopianCalendar = useEthiopian;
      _totalDebt = metrics['totalDebt'] as double;
      _todayCollected = metrics['todayCollected'] as double;
      _todayCredit = metrics['todayCredit'] as double;
      _debtorsCount = metrics['debtorsCount'] as int;
      _recentTransactions = metrics['recentTransactions'] as List<TransactionRecord>;
      _highRiskCustomers = highRiskCustomers;
      _isLoading = false;
    });
  }

  Future<void> _toggleLanguage() async {
    final nextLang = _language == 'en' ? 'om' : (_language == 'om' ? 'am' : 'en');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', nextLang);
    setState(() {
      _language = nextLang;
    });
  }

  // Localized texts
  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'am': {
        'total_debt_title': 'የሚሰበሰብ ጠቅላላ ብድር',
        'debtors_suffix': 'ባለዕዳ ደንበኞች',
        'today_collected': 'ዛሬ የተሰበሰበ',
        'today_credit': 'ዛሬ የተሰጠ',
        'give_credit_btn': '+ ብድር ስጥ',
        'receive_pay_btn': '+ ክፍያ ተቀበል',
        'recent_title': 'የቅርብ ጊዜ እንቅስቃሴዎች',
        'no_transactions': 'እስካሁን የተመዘገበ እንቅስቃሴ የለም',
        'high_risk_title': 'ያልተከፈሉ ከ 30 ቀናት በላይ',
        'high_risk_subtitle': 'የእነዚህ ደንበኞች ብድር ለ30 ቀናት ካለፈ ጊዜ ወደ ኋላ ቀርቷል',
        'no_high_risk': 'ምንም የኃላፊነት የለም',
        'nav_dashboard': 'ዋና ገጽ',
        'nav_customers': 'ደንበኞች',
        'nav_settings': 'ማስተካከያ',
        'offline_badge': '100% ከመስመር ውጭ • ስልክዎ ላይ ይቀመጣል',
        'currency': 'ብር',
      },
      'om': {
        'total_debt_title': 'Liqii Walii-galaa Kan Hafe',
        'debtors_suffix': 'Maamiltoota liqaa qaban',
        'today_collected': 'Har\'a kan kaffalame',
        'today_credit': 'Har\'a kan liqeeffame',
        'give_credit_btn': '+ Liqii kenni',
        'receive_pay_btn': '+ Kaffaltii fuudhi',
        'recent_title': 'Sochii dhihoo',
        'no_transactions': 'Sochiin galmaa\'e hin jiru',
        'high_risk_title': 'Liqii Guyyaa 30 Ol Ture',
        'high_risk_subtitle': 'Maamiltoonni kunniin guyyaa 30 oliif kaffaltii hin raawwanne',
        'no_high_risk': 'Jalqabaa hin jiru',
        'nav_dashboard': 'Gabatee',
        'nav_customers': 'Maamiltoota',
        'nav_settings': 'Qindaa\'ina',
        'offline_badge': '100% Of-danda\'aa • Bilbila Irra Ol-kaa\'ama',
        'currency': 'Qr',
      },
      'en': {
        'total_debt_title': 'Total Outstanding Credit',
        'debtors_suffix': 'Debtors Owing',
        'today_collected': 'Collected Today',
        'today_credit': 'Given Today',
        'give_credit_btn': '+ Give Credit',
        'receive_pay_btn': '+ Receive Pay',
        'recent_title': 'Recent Transactions',
        'no_transactions': 'No transactions recorded yet',
        'high_risk_title': 'Unpaid for 30+ Days',
        'high_risk_subtitle': 'These customers have not made payments in over 30 days',
        'no_high_risk': 'No high-risk customers',
        'nav_dashboard': 'Dashboard',
        'nav_customers': 'Customers',
        'nav_settings': 'Settings',
        'offline_badge': '100% Offline • Saved on Device',
        'currency': 'ETB',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  @override
  Widget build(BuildContext context) {
    final currency = _t('currency');

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const Icon(Icons.storefront_rounded, color: Colors.white),
        title: Text(
          _shopName,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(Icons.language_rounded, color: Colors.white, size: 16),
            label: Text(
              _language == 'en' ? 'EN' : (_language == 'om' ? 'OM' : 'AM'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
            onPressed: _toggleLanguage,
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: () => _loadDashboardData(silent: true),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadDashboardData(silent: true),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // OFFLINE TRUST INDICATOR
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppTheme.accentGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.accentGreen.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.offline_pin_rounded,
                            color: AppTheme.accentGreen,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _t('offline_badge'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.accentGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // HERO CARD: Total Outstanding Debt
                    _buildHeroDebtCard(currency),
                    const SizedBox(height: 16),

                    // 2 SUMMARY METRICS: Collected Today & Credit Given Today
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricMiniCard(
                            title: _t('today_collected'),
                            amount: '${_todayCollected.toStringAsFixed(2)} $currency',
                            color: AppTheme.accentGreen,
                            icon: Icons.arrow_downward_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMetricMiniCard(
                            title: _t('today_credit'),
                            amount: '${_todayCredit.toStringAsFixed(2)} $currency',
                            color: const Color(0xFFD97706), // Amber
                            icon: Icons.arrow_upward_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // TWO PRIMARY ACTION BUTTONS
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentRed,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.white),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _t('give_credit_btn'),
                                maxLines: 1,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (context) => const GiveCreditScreen()),
                              ).then((val) {
                                if (val == true) {
                                  _loadDashboardData(silent: true);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _t('receive_pay_btn'),
                                maxLines: 1,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (context) => const RecordPaymentScreen()),
                              ).then((val) {
                                if (val == true) {
                                  _loadDashboardData(silent: true);
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // RECENT TRANSACTIONS HEADER
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _t('recent_title'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const Icon(Icons.history_rounded, color: Colors.grey, size: 20),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // HIGH-RISK LIST (30+ days unpaid)
                    if (_highRiskCustomers.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.warning_rounded, color: Colors.orange.shade700, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _t('high_risk_title'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orange.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _t('high_risk_subtitle'),
                              style: TextStyle(fontSize: 11, color: Colors.orange.shade700),
                            ),
                            const SizedBox(height: 10),
                            ..._highRiskCustomers.take(3).map((customer) => InkWell(
                              onTap: () async {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => CustomerDetailScreen(customer: customer),
                                  ),
                                ).then((_) => _loadDashboardData(silent: true));
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.orange.shade100),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        customer.name,
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                    ),
                                    Text(
                                      '${customer.currentBalance.toStringAsFixed(0)} $currency',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: Colors.orange.shade800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // RECENT TRANSACTIONS LIST
                    if (_recentTransactions.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Center(
                          child: Text(
                            _t('no_transactions'),
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ),
                      )
                    else
                      ..._recentTransactions.map((tx) => _buildTransactionCard(tx, currency)),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        selectedItemColor: AppTheme.primaryNavy,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (index == 1) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const CustomersScreen()),
            ).then((_) => _loadDashboardData(silent: true));
          } else if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const SettingsScreen()),
            ).then((_) => _loadDashboardData(silent: true));
          }
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.dashboard_rounded),
            label: _t('nav_dashboard'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.people_alt_rounded),
            label: _t('nav_customers'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.settings_rounded),
            label: _t('nav_settings'),
          ),
        ],
      ),
    );
  }

  // WIDGET: Hero Total Debt Card
  Widget _buildHeroDebtCard(String currency) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryNavy, Color(0xFF1E293B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryNavy.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  _t('total_debt_title'),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => const CustomersScreen()),
                    ).then((_) => _loadDashboardData(silent: true));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.people_alt_outlined, color: Colors.white, size: 14),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '$_debtorsCount ${_t('debtors_suffix')}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${_totalDebt.toStringAsFixed(2)} $currency',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // WIDGET: Daily Mini Metric Card
  Widget _buildMetricMiniCard({
    required String title,
    required String amount,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // WIDGET: Transaction Item Card
  Widget _buildTransactionCard(TransactionRecord tx, String currency) {
    final isCredit = tx.type == 'credit';
    final isReversal = tx.isReversal;
    final amountColor = isReversal
        ? const Color(0xFFD97706)
        : (isCredit ? AppTheme.accentRed : AppTheme.accentGreen);
    final prefix = isCredit ? '+' : '-';
    final displayDate = DateFormatter.formatDateSync(
      tx.createdAt,
      _useEthiopianCalendar,
      language: _language,
    );

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final customer = await DatabaseHelper.instance.getCustomerById(tx.customerId);
        if (customer != null && mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => CustomerDetailScreen(customer: customer),
            ),
          ).then((_) => _loadDashboardData(silent: true));
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: amountColor.withValues(alpha: 0.1),
              child: Icon(
                isReversal
                    ? Icons.replay_rounded
                    : (isCredit ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                color: amountColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.customerName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Row(
                    children: [
                      if (tx.note != null && tx.note!.isNotEmpty) ...[
                        Flexible(
                          child: Text(
                            tx.note!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text('•', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        displayDate,
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '$prefix${tx.amount.toStringAsFixed(2)} $currency',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: amountColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
