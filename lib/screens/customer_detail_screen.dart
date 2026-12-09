import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';
import '../services/database_helper.dart';
import '../services/date_formatter.dart';
import '../theme/app_theme.dart';
import 'give_credit_screen.dart';
import 'record_payment_screen.dart';

/// PAGE 6: Customer Statement & 1-Tap SMS Reminder (የደንበኛ ዝርዝር መረጃ እና ማስታወሻ)
///
/// Features:
/// 1. Complete ledger history with chronological running timeline.
/// 2. 1-Tap respectful SMS reminder dispatched via native SMS composer.
/// 3. Direct Phone Call launcher.
/// 4. Direct "+ Give Credit" and "+ Receive Pay" actions for this customer.
class CustomerDetailScreen extends StatefulWidget {
  final Customer customer;

  const CustomerDetailScreen({super.key, required this.customer});

  /// Builds a clean, shareable text ledger statement for dispute resolution.
  static String buildStatementText({
    required String shopName,
    required Customer customer,
    required CustomerLedgerSummary summary,
    required List<TransactionRecord> transactions,
    required bool useEthiopianCalendar,
    required String language,
    String telebirrAccount = '',
    String cbeAccount = '',
  }) {
    final currency = language == 'am' ? 'ብር' : (language == 'om' ? 'Qr' : 'ETB');
    final header = language == 'am'
        ? 'የደንበኛ ሂሳብ መግለጫ'
        : (language == 'om' ? 'Waraqaa Herregaa Maamilaa' : 'Customer Statement');
    final totalCreditLabel = language == 'am'
        ? 'ጠቅላላ ብድር'
        : (language == 'om' ? 'Liqii Walii-galaa' : 'Total Credit');
    final totalRepaidLabel = language == 'am'
        ? 'ጠቅላላ የተከፈለ'
        : (language == 'om' ? 'Kaffaltii Walii-galaa' : 'Total Repaid');
    final balanceLabel = language == 'am'
        ? 'ቀሪ ዕዳ'
        : (language == 'om' ? 'Liqii Hafe' : 'Outstanding Balance');

    final buffer = StringBuffer()
      ..writeln('$shopName — $header')
      ..writeln('${customer.name}${customer.phone != null && customer.phone!.isNotEmpty ? ' (${customer.phone})' : ''}')
      ..writeln('--------------------')
      ..writeln('$totalCreditLabel: ${summary.totalCredit.toStringAsFixed(2)} $currency')
      ..writeln('$totalRepaidLabel: ${summary.totalRepaid.toStringAsFixed(2)} $currency')
      ..writeln('$balanceLabel: ${customer.currentBalance.toStringAsFixed(2)} $currency');

    if (transactions.isNotEmpty) {
      buffer.writeln('--------------------');
      for (final tx in transactions.take(25)) {
        final sign = tx.type == 'credit' ? '+' : '-';
        final dateStr = DateFormatter.formatShortDateSync(
          tx.createdAt,
          useEthiopianCalendar,
          language: language,
        );
        final note = (tx.note != null && tx.note!.trim().isNotEmpty)
            ? ' (${tx.note!.trim()})'
            : '';
        buffer.writeln('• $sign${tx.amount.toStringAsFixed(2)} $currency$note — $dateStr');
      }
    }

    if (telebirrAccount.isNotEmpty || cbeAccount.isNotEmpty) {
      buffer.writeln('--------------------');
      if (telebirrAccount.isNotEmpty) buffer.writeln('Telebirr: $telebirrAccount');
      if (cbeAccount.isNotEmpty) buffer.writeln('CBE: $cbeAccount');
    }

    return buffer.toString().trimRight();
  }

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late Customer _customer;
  List<TransactionRecord> _transactions = [];
  CustomerLedgerSummary _summary =
      const CustomerLedgerSummary(totalCredit: 0, totalRepaid: 0);
  bool _isLoading = true;
  String _language = 'en';
  String _shopName = 'Beder Debter';
  String _telebirrAccount = '';
  String _cbeAccount = '';
  bool _useEthiopianCalendar = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
    _loadData();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && _transactions.isEmpty) {
      setState(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('language') ?? 'en';
    final shop = prefs.getString('shop_name') ?? 'Beder Debter';
    final telebirr = prefs.getString('telebirr_account') ?? '';
    final cbe = prefs.getString('cbe_account') ?? '';
    final useEthCal = prefs.getBool('use_ethiopian_calendar') ?? false;

    // Parallel fetch for instant loading
    final results = await Future.wait([
      DatabaseHelper.instance.getCustomerById(_customer.id!),
      DatabaseHelper.instance.getCustomerTransactions(_customer.id!),
      DatabaseHelper.instance.getCustomerLedgerSummary(_customer.id!),
    ]);

    final freshCustomer = results[0] as Customer?;
    final txns = results[1] as List<TransactionRecord>;
    final summary = results[2] as CustomerLedgerSummary;

    if (!mounted) return;
    setState(() {
      _language = lang;
      _shopName = shop;
      _telebirrAccount = telebirr;
      _cbeAccount = cbe;
      _useEthiopianCalendar = useEthCal;
      if (freshCustomer != null) _customer = freshCustomer;
      _transactions = txns;
      _summary = summary;
      _isLoading = false;
    });
  }

  // 1-Tap Native SMS Reminder
  Future<void> _sendSmsReminder() async {
    if (_customer.phone == null || _customer.phone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('no_phone_error')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final message = _buildReminderMessage();
    final phoneClean = _customer.phone!.replaceAll(' ', '').replaceAll('-', '');
    final uri = Uri.parse('sms:$phoneClean?body=${Uri.encodeComponent(message)}');

    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched) {
        await _markReminderSent();
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('sms_error')), backgroundColor: AppTheme.accentRed),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_t('sms_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  // Share to Telegram
  Future<void> _shareToTelegram([String? customText]) async {
    final message = customText ?? _buildReminderMessage();
    final uri = Uri.parse('tg://msg?text=${Uri.encodeComponent(message)}');

    try {
      if (await canLaunchUrl(uri)) {
        final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (launched && customText == null) {
          await _markReminderSent();
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('telegram_not_installed')), backgroundColor: AppTheme.accentRed),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_t('telegram_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  // Share to WhatsApp
  Future<void> _shareToWhatsApp([String? customText]) async {
    if (_customer.phone == null || _customer.phone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('no_phone_error')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final message = customText ?? _buildReminderMessage();
    String phoneClean = _customer.phone!.replaceAll(RegExp(r'[\s\-\+]'), '');
    // Convert Ethiopian local 09.../07... numbers to 251... for wa.me links
    if (phoneClean.startsWith('0') && phoneClean.length == 10) {
      phoneClean = '251${phoneClean.substring(1)}';
    }
    final uri = Uri.parse('https://wa.me/$phoneClean?text=${Uri.encodeComponent(message)}');

    try {
      if (await canLaunchUrl(uri)) {
        final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (launched && customText == null) {
          await _markReminderSent();
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('whatsapp_not_installed')), backgroundColor: AppTheme.accentRed),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_t('whatsapp_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  void _showStatementDialog() {
    final statement = CustomerDetailScreen.buildStatementText(
      shopName: _shopName,
      customer: _customer,
      summary: _summary,
      transactions: _transactions,
      useEthiopianCalendar: _useEthiopianCalendar,
      language: _language,
      telebirrAccount: _telebirrAccount,
      cbeAccount: _cbeAccount,
    );
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('statement_title')),
        content: SingleChildScrollView(
          child: SelectableText(
            statement,
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(_t('copy_btn')),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: statement));
              if (ctx.mounted) Navigator.pop(ctx);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(_t('statement_copied')),
                  backgroundColor: AppTheme.accentGreen,
                ),
              );
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.send_rounded, size: 18, color: Color(0xFF0088cc)),
            label: const Text('Telegram'),
            onPressed: () async {
              Navigator.pop(ctx);
              await _shareToTelegram(statement);
            },
          ),
          if (_customer.phone != null && _customer.phone!.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF25D366)),
              label: const Text('WhatsApp'),
              onPressed: () async {
                Navigator.pop(ctx);
                await _shareToWhatsApp(statement);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _markReminderSent() async {
    if (_customer.id == null) return;
    await DatabaseHelper.instance.recordCustomerReminder(_customer.id!);
    await _loadData(silent: true);
  }

  Future<void> _toggleArchive() async {
    if (_customer.id == null) return;
    final nextArchived = !_customer.isArchived;
    await DatabaseHelper.instance.setCustomerArchived(_customer.id!, nextArchived);
    await _loadData(silent: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nextArchived ? _t('archived_success') : _t('unarchived_success')),
        backgroundColor: AppTheme.primaryNavy,
      ),
    );
  }

  // Direct Phone Call
  Future<void> _makePhoneCall() async {
    if (_customer.phone == null || _customer.phone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('no_phone_error')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final phoneClean = _customer.phone!.replaceAll(' ', '').replaceAll('-', '');
    final uri = Uri.parse('tel:$phoneClean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  String _buildReminderMessage() {
    final balanceStr = _customer.currentBalance.toStringAsFixed(0);
    String paymentInfo = '';
    if (_telebirrAccount.isNotEmpty && _cbeAccount.isNotEmpty) {
      paymentInfo = ' (Telebirr: $_telebirrAccount, CBE: $_cbeAccount)';
    } else if (_telebirrAccount.isNotEmpty) {
      paymentInfo = ' (Telebirr: $_telebirrAccount)';
    } else if (_cbeAccount.isNotEmpty) {
      paymentInfo = ' (CBE: $_cbeAccount)';
    }

    if (_language == 'om') {
      return 'Nagaa ${_customer.name}, Suuqi $_shopName irraa. Liqiin keessan hafe Qr $balanceStr dha.$paymentInfo Kaffaluuf yoo mijate galatoomaa!';
    } else if (_language == 'am') {
      return 'ሰላም ${_customer.name}፣ ከ$_shopName የወዳጅነት ማስታወሻ ነው። ቀሪ የብድር ሂሳብዎ $balanceStr ብር ነው።$paymentInfo ሲመችዎት መክፈል ይችላሉ። እናመሰግናለን!';
    }
    // English default
    return 'Hello ${_customer.name}, friendly reminder from $_shopName. Your outstanding balance is $balanceStr ETB.$paymentInfo Please pay when convenient. Thank you!';
  }

  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'en': {
        'title': 'Customer Statement',
        'outstanding_debt': 'Outstanding Balance',
        'settled': 'Settled (No Debt)',
        'send_sms_btn': 'Send SMS Reminder',
        'share_telegram_btn': 'Share to Telegram',
        'share_whatsapp_btn': 'Share to WhatsApp',
        'call_btn': 'Call',
        'give_credit': '+ Give Credit',
        'receive_pay': '+ Receive Pay',
        'history_title': 'Transaction History',
        'no_history': 'No transactions for this customer yet.',
        'no_phone_error': 'This customer does not have a phone number saved.',
        'delete_customer': 'Delete Customer',
        'delete_confirm_msg': 'Are you sure you want to delete this customer and their transactions?',
        'delete_btn': 'Delete',
        'cancel_btn': 'Cancel',
        'sms_error': 'Could not open SMS app',
        'telegram_not_installed': 'Telegram app is not installed',
        'telegram_error': 'Could not open Telegram',
        'whatsapp_not_installed': 'WhatsApp is not installed',
        'whatsapp_error': 'Could not open WhatsApp',
        'credit_label': 'Credit',
        'payment_label': 'Payment',
        'reverse_tx': 'Reverse Entry',
        'reverse_title': 'Reverse Transaction',
        'reverse_confirm_msg': 'Record an offsetting correction for this entry? Nothing is deleted.',
        'reverse_reason_hint': 'Reason (e.g. Wrong amount)',
        'reverse_confirm_btn': 'Reverse',
        'reverse_success': 'Correction recorded successfully',
        'reversed_badge': 'Reversed',
        'correction_badge': 'Correction',
        'total_credit': 'Total Credit',
        'total_repaid': 'Total Repaid',
        'last_reminded': 'Last reminded',
        'archive_customer': 'Archive Customer',
        'unarchive_customer': 'Restore Customer',
        'archived_success': 'Customer moved to archive',
        'unarchived_success': 'Customer restored from archive',
        'share_statement': 'Share Statement',
        'statement_title': 'Customer Statement',
        'copy_btn': 'Copy',
        'statement_copied': 'Statement copied to clipboard!',
        'currency': 'ETB',
      },
      'om': {
        'title': 'Waraqaa Herregaa',
        'outstanding_debt': 'Liqii Hafe',
        'settled': 'Kan Kaffalame (Liqii Hin Qabu)',
        'send_sms_btn': 'Ergaa SMS Ergi',
        'share_telegram_btn': 'Telegram irratti Qoodhi',
        'share_whatsapp_btn': 'WhatsApp irratti Qoodhi',
        'call_btn': 'Bilbili',
        'give_credit': '+ Liqii Kenni',
        'receive_pay': '+ Kaffaltii Fuudhi',
        'history_title': 'Seenaa Sochii Liqii fi Kaffaltii',
        'no_history': 'Sochiin maamila kanaa hin jiru.',
        'no_phone_error': 'Maamilichi lakk bilbilaa hin qabu.',
        'delete_customer': 'Maamila Haqaa',
        'delete_confirm_msg': 'Maamila kana fi seenaa isaa hunda haquu barbaadduu?',
        'delete_btn': 'Haqi',
        'cancel_btn': 'Dhiisi',
        'sms_error': 'Appii SMS banuun hin danda\'amne',
        'telegram_not_installed': 'Appiin Telegram hin fe\'amne',
        'telegram_error': 'Telegram banuun hin danda\'amne',
        'whatsapp_not_installed': 'Appiin WhatsApp hin fe\'amne',
        'whatsapp_error': 'WhatsApp banuun hin danda\'amne',
        'credit_label': 'Liqii',
        'payment_label': 'Kaffaltii',
        'reverse_tx': 'Sirreessi / Deebisi',
        'reverse_title': 'Sochii Sirreessi',
        'reverse_confirm_msg': 'Dogoggora kana sirreessuuf galmee deebii uumuu? Seenaan hin haqamu.',
        'reverse_reason_hint': 'Sababa (Fkn: Hamma dogoggoraa)',
        'reverse_confirm_btn': 'Sirreessi',
        'reverse_success': 'Sirreeffamni milkaa\'inaan galmaa\'eera',
        'reversed_badge': 'Deebi\'eera',
        'correction_badge': 'Sirreeffama',
        'total_credit': 'Liqii Walii-galaa',
        'total_repaid': 'Kaffaltii Walii-galaa',
        'last_reminded': 'Ergaan dhihoo',
        'archive_customer': 'Maamila Kuusi',
        'unarchive_customer': 'Maamila Deebisi',
        'archived_success': 'Maamilichi gara kuusaatti darbeera',
        'unarchived_success': 'Maamilichi kuusaa irraa deebi\'eera',
        'share_statement': 'Waraqaa Herregaa Qoodhi',
        'statement_title': 'Waraqaa Herregaa Maamilaa',
        'copy_btn': 'Koppii Godhi',
        'statement_copied': 'Waraqaan herregaa koppii ta\'eera!',
        'currency': 'Qr',
      },
      'am': {
        'title': 'የደንበኛ ሂሳብ መግለጫ',
        'outstanding_debt': 'ቀሪ ዕዳ',
        'settled': 'የተከፈለ (ዕዳ የለም)',
        'send_sms_btn': 'የSMS ማስታወሻ ላክ',
        'share_telegram_btn': 'ወደ Telegram አጋራ',
        'share_whatsapp_btn': 'ወደ WhatsApp አጋራ',
        'call_btn': 'ደውል',
        'give_credit': '+ ብድር ስጥ',
        'receive_pay': '+ ክፍያ ተቀበል',
        'history_title': 'የብድር እና ክፍያ ታሪክ',
        'no_history': 'ለዚህ ደንበኛ የተመዘገበ እንቅስቃሴ የለም።',
        'no_phone_error': 'ይህ ደንበኛ የተመዘገበ ስልክ ቁጥር የለውም።',
        'delete_customer': 'ደንበኛውን ሰርዝ',
        'delete_confirm_msg': 'ይህን ደንበኛ እና ሙሉ የሂሳብ ታሪኩን መሰረዝ ይፈልጋሉ?',
        'delete_btn': 'ሰርዝ',
        'cancel_btn': 'ተመለስ',
        'sms_error': 'የSMS መላኪያ አፑን መክፈት አልተቻለም',
        'telegram_not_installed': 'Telegram አፕ አልተጫነም',
        'telegram_error': 'Telegram መክፈት አልተቻለም',
        'whatsapp_not_installed': 'WhatsApp አፕ አልተጫነም',
        'whatsapp_error': 'WhatsApp መክፈት አልተቻለም',
        'credit_label': 'ብድር',
        'payment_label': 'ክፍያ',
        'reverse_tx': 'አስተካክል / መልስ',
        'reverse_title': 'እንቅስቃሴውን አስተካክል',
        'reverse_confirm_msg': 'ይህን ስህተት ለማስተካከል ተቃራኒ መዝገብ ይጨምሩ? ታሪኩ አይጠፋም።',
        'reverse_reason_hint': 'ምክንያት (ለምሳሌ፦ የቁጥር ስህተት)',
        'reverse_confirm_btn': 'አስተካክል',
        'reverse_success': 'ማስተካከያው በተሳካ ሁኔታ ተመዝግቧል',
        'reversed_badge': 'ተመልሷል',
        'correction_badge': 'ማስተካከያ',
        'total_credit': 'ጠቅላላ ብድር',
        'total_repaid': 'ጠቅላላ የተከፈለ',
        'last_reminded': 'የመጨረሻ ማስታወሻ',
        'archive_customer': 'ደንበኛውን አስቀምጥ (Archive)',
        'unarchive_customer': 'ከማስቀመጫ መልስ',
        'archived_success': 'ደንበኛው ወደ ማስቀመጫ ተዛውሯል',
        'unarchived_success': 'ደንበኛው ከማስቀመጫ ተመልሷል',
        'share_statement': 'መግለጫ አጋራ',
        'statement_title': 'የደንበኛ ሂሳብ መግለጫ',
        'copy_btn': 'ቅዳ',
        'statement_copied': 'የሂሳብ መግለጫው ተቀድቷል!',
        'currency': 'ብር',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  void _showReverseDialog(TransactionRecord tx) {
    final reasonCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final currency = _t('currency');
    final prefix = tx.type == 'credit' ? '+' : '-';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('reverse_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${_t('reverse_confirm_msg')}\n\n$prefix${tx.amount.toStringAsFixed(2)} $currency',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: InputDecoration(
                hintText: _t('reverse_reason_hint'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('cancel_btn')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706)),
            onPressed: () async {
              await DatabaseHelper.instance.reverseTransaction(
                tx,
                reason: reasonCtrl.text.trim(),
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              await _loadData(silent: true);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(_t('reverse_success')),
                  backgroundColor: AppTheme.accentGreen,
                ),
              );
            },
            child: Text(_t('reverse_confirm_btn')),
          ),
        ],
      ),
    );
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('delete_customer')),
        content: Text(_t('delete_confirm_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('cancel_btn')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
            onPressed: () async {
              await DatabaseHelper.instance.deleteCustomer(_customer.id!);
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              if (!mounted) return;
              Navigator.pop(context, true); // Return to Customers list
            },
            child: Text(_t('delete_btn')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = _t('currency');
    final hasDebt = _customer.currentBalance > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_customer.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_rounded),
            tooltip: _t('share_statement'),
            onPressed: _showStatementDialog,
          ),
          IconButton(
            icon: Icon(
              _customer.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
            ),
            tooltip: _customer.isArchived
                ? _t('unarchive_customer')
                : _t('archive_customer'),
            onPressed: _toggleArchive,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: _t('delete_customer'),
            onPressed: _confirmDelete,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadData(silent: true),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. HERO CUSTOMER PROFILE CARD
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: hasDebt
                                ? AppTheme.accentRed.withValues(alpha: 0.12)
                                : AppTheme.accentGreen.withValues(alpha: 0.12),
                            child: Text(
                              _customer.name.isNotEmpty ? _customer.name.substring(0, 1).toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _customer.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                          ),
                          if (_customer.nickname != null && _customer.nickname!.isNotEmpty)
                            Text(
                              _customer.nickname!,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                            ),
                          const SizedBox(height: 14),

                          // Outstanding Debt Box
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            decoration: BoxDecoration(
                              color: hasDebt ? Colors.red.shade50 : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: hasDebt ? Colors.red.shade200 : Colors.green.shade200,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  hasDebt ? _t('outstanding_debt') : _t('settled'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_customer.currentBalance.toStringAsFixed(2)} $currency',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    color: hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Total Historical Credit & Total Repayments strip
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatMiniBox(
                                  label: _t('total_credit'),
                                  value: '${_summary.totalCredit.toStringAsFixed(2)} $currency',
                                  color: AppTheme.accentRed,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildStatMiniBox(
                                  label: _t('total_repaid'),
                                  value: '${_summary.totalRepaid.toStringAsFixed(2)} $currency',
                                  color: AppTheme.accentGreen,
                                ),
                              ),
                            ],
                          ),

                          if (_customer.lastRemindedAt != null) ...[
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.notifications_active_outlined,
                                    size: 14, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  '${_t('last_reminded')}: ${DateFormatter.formatShortDateSync(_customer.lastRemindedAt!, _useEthiopianCalendar, language: _language)}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),

                          // PHONE & CALL BUTTON
                          if (_customer.phone != null && _customer.phone!.isNotEmpty)
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                Text(
                                  _customer.phone!,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  ),
                                  icon: const Icon(Icons.call, size: 16, color: AppTheme.primaryBlue),
                                  label: Text(_t('call_btn')),
                                  onPressed: _makePhoneCall,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. MULTI-CHANNEL REMINDER BUTTONS (If has debt)
                    if (hasDebt && _customer.phone != null && _customer.phone!.isNotEmpty) ...[
                      // SMS Button
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.message_rounded, color: Colors.white),
                        label: Text(
                          _t('send_sms_btn'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                        ),
                        onPressed: _sendSmsReminder,
                      ),
                      const SizedBox(height: 12),

                      // Telegram & WhatsApp Share Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                side: const BorderSide(color: Color(0xFF0088cc), width: 1.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.send_rounded, color: Color(0xFF0088cc), size: 18),
                              label: Text(
                                _t('share_telegram_btn'),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0088cc)),
                              ),
                              onPressed: _shareToTelegram,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                side: const BorderSide(color: Color(0xFF25D366), width: 1.5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 18),
                              label: Text(
                                _t('share_whatsapp_btn'),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF25D366)),
                              ),
                              onPressed: _shareToWhatsApp,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 3. FAST ACTION BUTTONS (+ Give Credit, + Receive Pay)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentRed,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.white, size: 18),
                            label: Text(
                              _t('give_credit'),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => GiveCreditScreen(preselectedCustomer: _customer),
                                ),
                              ).then((_) => _loadData(silent: true));
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 18),
                            label: Text(
                              _t('receive_pay'),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => RecordPaymentScreen(preselectedCustomer: _customer),
                                ),
                              ).then((_) => _loadData(silent: true));
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 4. TRANSACTION HISTORY HEADER
                    Text(
                      _t('history_title'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    const SizedBox(height: 12),

                    // 5. TIMELINE LIST
                    if (_transactions.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Center(
                          child: Text(
                            _t('no_history'),
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ),
                      )
                    else ...[
                      ...() {
                        final reversedIds = _transactions
                            .where((t) => t.reversedTxId != null)
                            .map((t) => t.reversedTxId!)
                            .toSet();

                        return _transactions.map((tx) {
                          final isCredit = tx.type == 'credit';
                          final isReversal = tx.isReversal;
                          final isAlreadyReversed = tx.id != null && reversedIds.contains(tx.id);
                          final canReverse = !isReversal && !isAlreadyReversed && tx.id != null;
                          final color = isReversal
                              ? const Color(0xFFD97706)
                              : (isCredit ? AppTheme.accentRed : AppTheme.accentGreen);
                          final prefix = isCredit ? '+' : '-';
                          final displayDate = DateFormatter.formatDateSync(
                            tx.createdAt,
                            _useEthiopianCalendar,
                            language: _language,
                          );

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isReversal ? Colors.amber.shade50 : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isReversal ? Colors.amber.shade200 : AppTheme.cardBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: color.withValues(alpha: 0.12),
                                  child: Icon(
                                    isReversal
                                        ? Icons.replay_rounded
                                        : (isCredit ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded),
                                    color: color,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tx.note ?? (isCredit ? _t('credit_label') : '${_t('payment_label')} (${tx.paymentMethod.toUpperCase()})'),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            displayDate,
                                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                                          ),
                                          if (isReversal)
                                            _buildStatusTag(_t('correction_badge'), const Color(0xFFD97706)),
                                          if (isAlreadyReversed)
                                            _buildStatusTag(_t('reversed_badge'), Colors.grey.shade600),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '$prefix${tx.amount.toStringAsFixed(2)} $currency',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        color: isAlreadyReversed ? Colors.grey : color,
                                        decoration: isAlreadyReversed ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                    if (canReverse)
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                                        tooltip: _t('reverse_tx'),
                                        icon: const Icon(Icons.undo_rounded, size: 18, color: Colors.grey),
                                        onPressed: () => _showReverseDialog(tx),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        });
                      }(),
                    ],
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatMiniBox({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
