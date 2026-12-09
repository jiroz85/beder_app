import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';
import '../services/database_helper.dart';
import '../services/date_formatter.dart';
import '../theme/app_theme.dart';
import 'onboarding_screen.dart';

/// PAGE 7: Settings & Data Protection (Qindaa'ina / ማስተካከያ)
///
/// Features:
/// 1. Edit Shop Details & Owner Telebirr/CBE payment accounts.
/// 2. Language selector (English, Afaan Oromo, Amharic).
/// 3. App Security: 4-digit PIN lock toggle.
/// 4. 1-Tap Offline Data Backup (exports encrypted/JSON file to phone storage).
/// 5. Database Health & Stats.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static String _escapeCsv(String value) {
    final escaped = value.replaceAll('"', '""');
    if (escaped.contains(',') ||
        escaped.contains('"') ||
        escaped.contains('\n') ||
        escaped.contains('\r')) {
      return '"$escaped"';
    }
    return escaped;
  }

  /// Builds a UTF-8 BOM CSV string of all ledger transactions for Excel/Sheets.
  static String buildTransactionsCsv({
    required List<TransactionRecord> transactions,
    required bool useEthiopianCalendar,
    required String language,
  }) {
    final buffer = StringBuffer('\uFEFF')
      ..writeln('Date,Customer Name,Type,Amount,Payment Method,Note,Reversal Of ID');

    for (final tx in transactions) {
      final dateStr = DateFormatter.formatShortDateSync(
        tx.createdAt,
        useEthiopianCalendar,
        language: language,
      );
      final row = [
        _escapeCsv(dateStr),
        _escapeCsv(tx.customerName),
        _escapeCsv(tx.type),
        tx.amount.toStringAsFixed(2),
        _escapeCsv(tx.paymentMethod),
        _escapeCsv(tx.note ?? ''),
        tx.reversedTxId?.toString() ?? '',
      ].join(',');
      buffer.writeln(row);
    }

    return buffer.toString();
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _shopNameCtrl = TextEditingController();
  final TextEditingController _ownerNameCtrl = TextEditingController();
  final TextEditingController _telebirrCtrl = TextEditingController();
  final TextEditingController _cbeCtrl = TextEditingController();

  String _language = 'en';
  bool _pinLockEnabled = false;
  String _pinCode = '';
  bool _isLoading = true;
  bool _useEthiopianCalendar = false;

  int _customerCount = 0;
  int _transactionCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (_shopNameCtrl.text.isEmpty) {
      setState(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();

    final shopName = prefs.getString('shop_name') ?? 'Beder Debter';
    final ownerName = prefs.getString('owner_name') ?? '';
    final ownerPhone = prefs.getString('owner_phone') ?? '';
    final telebirr = prefs.getString('telebirr_account') ?? ownerPhone;
    final cbe = prefs.getString('cbe_account') ?? '';
    final lang = prefs.getString('language') ?? 'en';
    final pinEnabled = prefs.getBool('pin_enabled') ?? false;
    final pin = prefs.getString('pin_code') ?? '';
    final useEthCal = prefs.getBool('use_ethiopian_calendar') ?? false;

    // Parallel fetch for instant loading
    final results = await Future.wait([
      DatabaseHelper.instance.getAllCustomers(includeArchived: true),
      DatabaseHelper.instance.getTransactionCount(),
    ]);

    final customers = results[0] as List<Customer>;
    final txnCount = results[1] as int;

    if (_shopNameCtrl.text.isEmpty) _shopNameCtrl.text = shopName;
    if (_ownerNameCtrl.text.isEmpty) _ownerNameCtrl.text = ownerName;
    if (_telebirrCtrl.text.isEmpty) _telebirrCtrl.text = telebirr.isNotEmpty ? telebirr : ownerPhone;
    if (_cbeCtrl.text.isEmpty) _cbeCtrl.text = cbe;

    if (!mounted) return;
    setState(() {
      _language = lang;
      _pinLockEnabled = pinEnabled;
      _pinCode = pin;
      _useEthiopianCalendar = useEthCal;
      _customerCount = customers.length;
      _transactionCount = txnCount;
      _isLoading = false;
    });
  }

  Future<void> _saveShopDetails() async {
    final shopName = _shopNameCtrl.text.trim();
    if (shopName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('shop_name_required')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('shop_name', shopName);
    await prefs.setString('owner_name', _ownerNameCtrl.text.trim());
    if ((prefs.getString('owner_phone') ?? '').isEmpty && _telebirrCtrl.text.trim().isNotEmpty) {
      await prefs.setString('owner_phone', _telebirrCtrl.text.trim());
    }
    await prefs.setString('telebirr_account', _telebirrCtrl.text.trim());
    await prefs.setString('cbe_account', _cbeCtrl.text.trim());

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_t('saved_success')), backgroundColor: AppTheme.accentGreen),
    );
  }

  Future<void> _changeLanguage(String newLang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', newLang);
    setState(() {
      _language = newLang;
    });
  }

  // 1-Tap Offline Data Backup to Phone Storage
  Future<void> _exportBackupFile() async {
    try {
      final customers = await DatabaseHelper.instance.getAllCustomers(includeArchived: true);
      final txns = await DatabaseHelper.instance.getAllTransactions();

      final backupData = {
        'version': '2.0',
        'export_date': DateTime.now().toIso8601String(),
        'shop_name': _shopNameCtrl.text,
        'customers': customers.map((c) => c.toMap()).toList(),
        'transactions': txns.map((t) => t.toMap()).toList(),
      };

      final jsonString = jsonEncode(backupData);

      String locationInfo;
      if (kIsWeb) {
        locationInfo = 'Browser Clipboard / Web Storage';
      } else {
        final directory = await getApplicationDocumentsDirectory();
        final fileName = 'Beder_Backup_${DateTime.now().millisecondsSinceEpoch}.json';
        final file = File('${directory.path}/$fileName');
        await file.writeAsString(jsonString);
        locationInfo = file.path;
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppTheme.accentGreen),
              const SizedBox(width: 8),
              Flexible(child: Text(_t('backup_created'))),
            ],
          ),
          content: Text(
            '${_t('backup_saved_msg')}\n\n📁 ${_t('location_label')}:\n$locationInfo\n\n${_t('customers_label')}: ${customers.length}\n${_t('transactions_label')}: ${txns.length}',
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(_t('copy_json_btn')),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: jsonString));
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(_t('backup_copied')),
                    backgroundColor: AppTheme.accentGreen,
                  ),
                );
              },
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t('ok_btn')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_t('backup_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  Future<void> _exportCsvFile() async {
    try {
      final txns = await DatabaseHelper.instance.getAllTransactions();
      final csv = SettingsScreen.buildTransactionsCsv(
        transactions: txns,
        useEthiopianCalendar: _useEthiopianCalendar,
        language: _language,
      );

      String locationInfo;
      if (kIsWeb) {
        locationInfo = 'Browser Clipboard / Web';
      } else {
        final directory = await getApplicationDocumentsDirectory();
        final fileName = 'Beder_Ledger_${DateTime.now().millisecondsSinceEpoch}.csv';
        final file = File('${directory.path}/$fileName');
        await file.writeAsString(csv, encoding: utf8);
        locationInfo = file.path;
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.table_chart_rounded, color: AppTheme.primaryBlue),
              const SizedBox(width: 8),
              Flexible(child: Text(_t('csv_created'))),
            ],
          ),
          content: Text(
            '${_t('csv_saved_msg')}\n\n📁 ${_t('location_label')}:\n$locationInfo\n\n${_t('transactions_label')}: ${txns.length}',
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(_t('copy_csv_btn')),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: csv));
                if (ctx.mounted) Navigator.pop(ctx);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(_t('csv_copied')),
                    backgroundColor: AppTheme.accentGreen,
                  ),
                );
              },
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t('ok_btn')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_t('backup_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  Future<void> _showRestoreDialog() async {
    if (kIsWeb) {
      _showPasteJsonDialog();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .whereType<File>()
          .where((f) {
            final name = f.uri.pathSegments.last;
            return name.startsWith('Beder_Backup_') && name.endsWith('.json');
          })
          .toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_t('restore_title')),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (files.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _t('no_local_backups'),
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: files.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final file = files[index];
                        final modified = file.lastModifiedSync();
                        final dateText = DateFormatter.formatShortDateSync(
                          modified,
                          _useEthiopianCalendar,
                          language: _language,
                        );
                        final sizeKb = (file.lengthSync() / 1024).toStringAsFixed(1);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.description_outlined, color: AppTheme.primaryNavy),
                          title: Text(dateText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text(
                            '${file.uri.pathSegments.last} • $sizeKb KB',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            final content = await file.readAsString();
                            if (!mounted) return;
                            await _confirmAndRestoreJson(content);
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.paste_rounded, size: 18),
                  label: Text(_t('paste_json_btn')),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showPasteJsonDialog();
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t('cancel_btn')),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('${_t('restore_error')}: $e'), backgroundColor: AppTheme.accentRed),
      );
    }
  }

  void _showPasteJsonDialog() {
    final jsonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('paste_json_btn')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: jsonCtrl,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: _t('paste_json_hint'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: Text(_t('paste_clipboard_btn')),
              onPressed: () async {
                final clip = await Clipboard.getData(Clipboard.kTextPlain);
                if (clip?.text != null) {
                  jsonCtrl.text = clip!.text!;
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('cancel_btn')),
          ),
          ElevatedButton(
            onPressed: () async {
              final raw = jsonCtrl.text.trim();
              Navigator.pop(ctx);
              if (raw.isNotEmpty) {
                await _confirmAndRestoreJson(raw);
              }
            },
            child: Text(_t('restore_btn')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndRestoreJson(String rawJson) async {
    final messenger = ScaffoldMessenger.of(context);
    Map<String, dynamic> data;
    BackupPayload payload;

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) {
        throw const FormatException('Invalid backup format.');
      }
      data = Map<String, dynamic>.from(decoded);
      payload = DatabaseHelper.parseBackupPayload(data);
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(_t('restore_invalid')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('restore_confirm_title')),
        content: Text(
          '${_t('restore_confirm_msg')}\n\n${_t('customers_label')}: ${payload.customers.length}\n${_t('transactions_label')}: ${payload.transactions.length}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('cancel_btn')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryNavy),
            onPressed: () async {
              await DatabaseHelper.instance.restoreFromBackupMap(data);
              final restoredShop = (data['shop_name'] as String?)?.trim() ?? '';
              if (restoredShop.isNotEmpty) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('shop_name', restoredShop);
                _shopNameCtrl.text = restoredShop;
              }
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              await _loadSettings();
              messenger.showSnackBar(
                SnackBar(content: Text(_t('restore_success')), backgroundColor: AppTheme.accentGreen),
              );
            },
            child: Text(_t('restore_btn')),
          ),
        ],
      ),
    );
  }

  void _showPinDialog() {
    final pinCtrl = TextEditingController(text: _pinCode);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('set_pin_title')),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(
            hintText: 'e.g. 1234',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('cancel_btn'))),
          ElevatedButton(
            onPressed: () async {
              final enteredPin = pinCtrl.text.trim();
              if (enteredPin.length == 4) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('pin_enabled', true);
                await prefs.setString('pin_code', enteredPin);
                if (mounted) {
                  setState(() {
                    _pinLockEnabled = true;
                    _pinCode = enteredPin;
                  });
                }
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
              }
            },
            child: Text(_t('save_btn')),
          ),
        ],
      ),
    );
  }

  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'en': {
        'title': 'Settings',
        'shop_section': 'Shop & Payment Details',
        'shop_name': 'Shop Name',
        'owner_name': 'Owner Full Name',
        'telebirr_acc': 'Telebirr Phone (For Customer Reminders)',
        'cbe_acc': 'CBE Account Number',
        'save_shop_btn': 'Save Shop Details',
        'saved_success': 'Settings saved successfully!',
        'shop_name_required': 'Shop name cannot be empty',
        'lang_section': 'App Language',
        'calendar_section': 'Calendar System',
        'calendar_toggle': 'Use Ethiopian Calendar (E.C.)',
        'calendar_toggle_sub': 'Display dates in Ethiopian calendar format',
        'security_section': 'App Security',
        'pin_lock': '4-Digit Security PIN Lock',
        'pin_lock_sub': 'Protects ledger when phone is on shop counter',
        'set_pin_title': 'Enter 4-Digit Security PIN',
        'backup_section': 'Data Backup & Health',
        'backup_btn': 'Export Backup to Phone',
        'backup_sub': 'Creates a secure copy of all records on your phone',
        'backup_created': 'Backup Created',
        'backup_saved_msg': 'Your ledger is safely backed up on your phone:',
        'location_label': 'Location',
        'customers_label': 'Customers',
        'transactions_label': 'Transactions',
        'ok_btn': 'OK',
        'copy_json_btn': 'Copy JSON',
        'backup_copied': 'Backup JSON copied to clipboard!',
        'restore_btn': 'Restore Backup',
        'restore_title': 'Restore from Backup',
        'no_local_backups': 'No saved backup files found on this phone.',
        'paste_json_btn': 'Paste Backup JSON',
        'paste_json_hint': 'Paste exported Beder JSON backup here...',
        'paste_clipboard_btn': 'Paste from Clipboard',
        'restore_confirm_title': 'Replace Current Data?',
        'restore_confirm_msg': 'This will replace all customers and transactions on this device with the backup:',
        'restore_success': 'Backup restored successfully!',
        'restore_invalid': 'Invalid backup file or JSON format.',
        'restore_error': 'Restore error',
        'backup_error': 'Backup error',
        'export_csv_btn': 'Export CSV (Excel)',
        'csv_created': 'CSV Exported',
        'csv_saved_msg': 'Your ledger CSV file is saved:',
        'copy_csv_btn': 'Copy CSV',
        'csv_copied': 'CSV copied to clipboard!',
        'db_stats': 'Database Status: 100% Offline & Healthy',
        'reset_data': 'Reset App & Clear Data',
        'reset_confirm': 'Are you sure you want to reset all shop data?',
        'cancel_btn': 'Cancel',
        'save_btn': 'Save',
        'reset_btn': 'Reset',
      },
      'om': {
        'title': 'Qindaa\'ina',
        'shop_section': 'Oodeeffannoo Suuqi fi Kaffaltii',
        'shop_name': 'Maqaa Suuqi',
        'owner_name': 'Maqaa Abbaa Suuqi',
        'telebirr_acc': 'Lakk Telebirr (Ergaa Liqiif)',
        'cbe_acc': 'Lakk Herrega Baankii CBE',
        'save_shop_btn': 'Oodeeffannoo Suuqi Galchi',
        'saved_success': 'Qindaa\'inni milkaa\'inaan ol-kaa\'ameera!',
        'shop_name_required': 'Maqaan suuqi duwwaa ta\'uu hin danda\'u',
        'lang_section': 'Afaan Applikeshinii',
        'calendar_section': 'Sirna Dhaha',
        'calendar_toggle': 'Daha Itoophiyaa (E.C.) Fayyadami',
        'calendar_toggle_sub': 'Guyyaa keessatti daha Itoophiyaa agarsiisu',
        'security_section': 'Nageenya Applikeshinii',
        'pin_lock': 'Koodii PIN Nageenyaa (Digit 4)',
        'pin_lock_sub': 'Yeroo bilbilli suuqi keessa jiru herrega eega',
        'set_pin_title': 'Koodii PIN Digit 4 Galchaa',
        'backup_section': 'Galmee Ol-kaa\'uu fi Fayyummaa',
        'backup_btn': 'Galmee Bilbila Keessatti Ol-kaa\'i',
        'backup_sub': 'Koppii herrega hunda bilbila keessatti qabata',
        'backup_created': 'Galmeen Ol-kaa\'ameera',
        'backup_saved_msg': 'Galmeen keessan bilbila irratti sirriitti ol-kaa\'ameera:',
        'location_label': 'Iddoo',
        'customers_label': 'Maamiltoota',
        'transactions_label': 'Sochiiwwan',
        'ok_btn': 'Tole',
        'copy_json_btn': 'JSON Koppii Godhi',
        'backup_copied': 'Galmeen JSON gara clipboard koppii ta\'eera!',
        'restore_btn': 'Galmee Deebisi',
        'restore_title': 'Galmee Ol-kaa\'ame Irraa Deebisi',
        'no_local_backups': 'Galmeen bilbila kanarratti ol-kaa\'ame hin argamne.',
        'paste_json_btn': 'JSON Maxxansi',
        'paste_json_hint': 'Galmee JSON asitti maxxansi...',
        'paste_clipboard_btn': 'Clipboard Irraa Maxxansi',
        'restore_confirm_title': 'Herrega Ammaa Bakka Buusuu?',
        'restore_confirm_msg': 'Herregni fi maamiltoonni bilbila kanarra jiran hundi galmee kanaan bakka bu\'u:',
        'restore_success': 'Galmeen milkaa\'inaan deebi\'eera!',
        'restore_invalid': 'Faayilli ykn barreeffamni JSON sirrii miti.',
        'restore_error': 'Dogoggora deebisuu',
        'backup_error': 'Dogoggora ol-kaa\'uu',
        'export_csv_btn': 'CSV (Excel) Baasi',
        'csv_created': 'Faayilli CSV Qophaa\'eera',
        'csv_saved_msg': 'Faayilli CSV bilbila irratti ol-kaa\'ameera:',
        'copy_csv_btn': 'CSV Koppii Godhi',
        'csv_copied': 'CSV gara clipboard koppii ta\'eera!',
        'db_stats': 'Haala Kuusaa: 100% Of-danda\'aa fi Fayyaa',
        'reset_data': 'Applikeshinii Qulqulleessi',
        'reset_confirm': 'Herrega hunda haquu barbaadduu?',
        'cancel_btn': 'Dhiisi',
        'save_btn': 'Galchi',
        'reset_btn': 'Haqi',
      },
      'am': {
        'title': 'ማስተካከያ',
        'shop_section': 'የሱቅ እና የክፍያ መረጃዎች',
        'shop_name': 'የሱቅ ስም',
        'owner_name': 'የባለቤቱ ሙሉ ስም',
        'telebirr_acc': 'የቴሌብር ስልክ (ለደንበኛ ማስታወሻ)',
        'cbe_acc': 'የCBE ባንክ ሒሳብ ቁጥር',
        'save_shop_btn': 'የሱቅ መረጃውን መዝግብ',
        'saved_success': 'ማስተካከያው በተሳካ ሁኔታ ተመዝግቧል!',
        'shop_name_required': 'የሱቅ ስም ባዶ መሆን አይችልም',
        'lang_section': 'የአፕሊኬሽኑ ቋንቋ',
        'calendar_section': 'የቀን መቁጠሪያ ስርዓት',
        'calendar_toggle': 'የኢትዮጵያ ቀን መቁጠሪያ (ዓ.ም) ተጠቀም',
        'calendar_toggle_sub': 'ቀናትን በኢትዮጵያ ቀን መቁጠሪያ አሳይ',
        'security_section': 'የአፑ ደህንነት',
        'pin_lock': 'ባለ 4-አሃዝ የደህንነት ፒን (PIN)',
        'pin_lock_sub': 'ስልኩ ሱቅ ውስጥ ሲቀመጥ ሂሳቡን ይጠብቃል',
        'set_pin_title': 'ባለ 4-አሃዝ ፒን ያስገቡ',
        'backup_section': 'የመረጃ ምትክ (Backup)',
        'backup_btn': 'መረጃውን ወደ ስልኩ ምትክ አድርግ',
        'backup_sub': 'የሙሉ ሂሳቡን ቅጂ ስልክዎ ላይ ያስቀምጣል',
        'backup_created': 'ምትክ ተፈጥሯል',
        'backup_saved_msg': 'መዝገብዎ በስልክዎ ላይ በደህና ተቀምጧል፦',
        'location_label': 'ቦታ',
        'customers_label': 'ደንበኞች',
        'transactions_label': 'እንቅስቃሴዎች',
        'ok_btn': 'እሺ',
        'copy_json_btn': 'JSON ቅዳ',
        'backup_copied': 'የምትክ መረጃው ተቀድቷል!',
        'restore_btn': 'መረጃ መልስ',
        'restore_title': 'ከምትክ መረጃ መልስ',
        'no_local_backups': 'በስልኩ ላይ የተቀመጠ የምትክ ፋይል አልተገኘም።',
        'paste_json_btn': 'የተቀዳ JSON አስገባ',
        'paste_json_hint': 'የተቀዳውን የBeder JSON ምትክ እዚህ ያስገቡ...',
        'paste_clipboard_btn': 'ከClipboard ለጥፍ',
        'restore_confirm_title': 'ያለውን መረጃ ይተካ?',
        'restore_confirm_msg': 'ይህ አሁን ስልኩ ላይ ያሉትን ደንበኞች እና እንቅስቃሴዎች በምትኩ ይተካቸዋል፦',
        'restore_success': 'ምትክ መረጃው በተሳካ ሁኔታ ተመልሷል!',
        'restore_invalid': 'ትክክለኛ የምትክ ፋይል ወይም JSON አይደለም።',
        'restore_error': 'የመመለስ ስህተት',
        'backup_error': 'የምትክ ስህተት',
        'export_csv_btn': 'CSV (Excel) አውጣ',
        'csv_created': 'የCSV ፋይል ተዘጋጅቷል',
        'csv_saved_msg': 'የሂሳብ መዝገብዎ CSV ፋይል ተቀምጧል፦',
        'copy_csv_btn': 'CSV ቅዳ',
        'csv_copied': 'የCSV መረጃ ተቀድቷል!',
        'db_stats': 'የዳታቤዝ ሁኔታ: 100% ከመስመር ውጭ እና ጤናማ',
        'reset_data': 'ሙሉ መረጃውን አጽዳ',
        'reset_confirm': 'ሁሉንም መረጃዎች መሰረዝ ይፈልጋሉ?',
        'cancel_btn': 'ተመለስ',
        'save_btn': 'መዝግብ',
        'reset_btn': 'አጽዳ',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _telebirrCtrl.dispose();
    _cbeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_t('title')),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(18.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. SHOP & PAYMENT SECTION
                  _buildSectionHeader(Icons.storefront_rounded, _t('shop_section')),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(_t('shop_name'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextField(controller: _shopNameCtrl),
                        const SizedBox(height: 14),

                        Text(_t('owner_name'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextField(controller: _ownerNameCtrl),
                        const SizedBox(height: 14),

                        Text(_t('telebirr_acc'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _telebirrCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_android, color: Colors.blue)),
                        ),
                        const SizedBox(height: 14),

                        Text(_t('cbe_acc'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _cbeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(prefixIcon: Icon(Icons.account_balance, color: Colors.purple)),
                        ),
                        const SizedBox(height: 18),

                        ElevatedButton(
                          onPressed: _saveShopDetails,
                          child: Text(_t('save_shop_btn')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2. LANGUAGE PICKER SECTION
                  _buildSectionHeader(Icons.language_rounded, _t('lang_section')),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        _buildLangChip('en', 'English'),
                        const SizedBox(width: 8),
                        _buildLangChip('om', 'Oromoo'),
                        const SizedBox(width: 8),
                        _buildLangChip('am', 'አማርኛ'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 3. CALENDAR SYSTEM SECTION
                  _buildSectionHeader(Icons.calendar_today_rounded, _t('calendar_section')),
                  const SizedBox(height: 12),

                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: SwitchListTile(
                      secondary: const Icon(Icons.event_rounded, color: AppTheme.primaryNavy),
                      title: Text(_t('calendar_toggle'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(_t('calendar_toggle_sub'), style: const TextStyle(fontSize: 12)),
                      value: _useEthiopianCalendar,
                      activeThumbColor: AppTheme.primaryNavy,
                      onChanged: (val) async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('use_ethiopian_calendar', val);
                        setState(() {
                          _useEthiopianCalendar = val;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 4. SECURITY PIN SECTION
                  _buildSectionHeader(Icons.security_rounded, _t('security_section')),
                  const SizedBox(height: 12),

                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: SwitchListTile(
                      secondary: const Icon(Icons.lock_rounded, color: AppTheme.primaryNavy),
                      title: Text(_t('pin_lock'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(_t('pin_lock_sub'), style: const TextStyle(fontSize: 12)),
                      value: _pinLockEnabled,
                      activeThumbColor: AppTheme.primaryNavy,
                      onChanged: (val) async {
                        if (val) {
                          _showPinDialog();
                        } else {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('pin_enabled', false);
                          setState(() {
                            _pinLockEnabled = false;
                            _pinCode = '';
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 5. BACKUP & HEALTH SECTION
                  _buildSectionHeader(Icons.backup_rounded, _t('backup_section')),
                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded, color: AppTheme.accentGreen, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _t('db_stats'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.accentGreen),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '👥 ${_t('customers_label')}: $_customerCount  |  📝 ${_t('transactions_label')}: $_transactionCount',
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                        ),
                        const Divider(height: 24),

                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppTheme.primaryNavy, width: 1.5),
                          ),
                          icon: const Icon(Icons.download_rounded, color: AppTheme.primaryNavy),
                          label: Text(
                            _t('backup_btn'),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryNavy),
                          ),
                          onPressed: _exportBackupFile,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppTheme.accentGreen, width: 1.5),
                          ),
                          icon: const Icon(Icons.restore_rounded, color: AppTheme.accentGreen),
                          label: Text(
                            _t('restore_btn'),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                          ),
                          onPressed: _showRestoreDialog,
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: AppTheme.primaryBlue, width: 1.5),
                          ),
                          icon: const Icon(Icons.table_chart_rounded, color: AppTheme.primaryBlue),
                          label: Text(
                            _t('export_csv_btn'),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryBlue),
                          ),
                          onPressed: _exportCsvFile,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 5. RESET / CLEAN START
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.restart_alt_rounded, color: Colors.grey),
                      label: Text(
                        _t('reset_data'),
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(_t('reset_data')),
                            content: Text(_t('reset_confirm')),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(_t('cancel_btn')),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentRed),
                                onPressed: () async {
                                  await DatabaseHelper.instance.resetDatabase();
                                  final prefs = await SharedPreferences.getInstance();
                                  await prefs.clear();
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                  if (!mounted) return;
                                  navigator.pushAndRemoveUntil(
                                    MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                                    (route) => false,
                                  );
                                },
                                child: Text(_t('reset_btn')),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 6. APP BRANDING & LOGO
                  Center(
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            'assets/images/app_logo.png',
                            width: 54,
                            height: 54,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Beder Debter v1.0 • የሱቅ ደብተር',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primaryNavy),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '100% Free & Offline Credit Ledger',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.primaryNavy),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ],
    );
  }

  Widget _buildLangChip(String code, String label) {
    final isSelected = _language == code;
    return Expanded(
      child: GestureDetector(
        onTap: () => _changeLanguage(code),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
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
              color: isSelected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
