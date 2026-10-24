import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';

/// PAGE 5: Record Payment Screen (Kaffaltii Fuudhuu / ክፍያ መቀበያ)
///
/// Features:
/// 1. 1-Tap "Pay Full Balance" button for fast full debt clearance.
/// 2. Payment Method Selector: Cash, Telebirr, CBE Birr, Bank Transfer.
/// 3. Real-time projected remaining balance calculation.
/// 4. Updates "Collected Today" and customer balance in SQLite.
class RecordPaymentScreen extends StatefulWidget {
  final Customer? preselectedCustomer;

  const RecordPaymentScreen({super.key, this.preselectedCustomer});

  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  List<Customer> _customers = [];
  Customer? _selectedCustomer;
  bool _isLoading = true;
  String _language = 'en';

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  double _amount = 0.0;
  String _paymentMethod = 'cash'; // 'cash', 'telebirr', 'cbe_birr', 'bank'

  @override
  void initState() {
    super.initState();
    _loadData();
    _amountController.addListener(() {
      final val = double.tryParse(_amountController.text.trim()) ?? 0.0;
      setState(() {
        _amount = val;
      });
    });
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('language') ?? 'en';
    final customers = await DatabaseHelper.instance.getAllCustomers();

    // Prefer customers who actually owe money
    final debtors = customers.where((c) => c.currentBalance > 0).toList();
    Customer? selected = widget.preselectedCustomer;
    if (selected == null && debtors.isNotEmpty) {
      selected = debtors.first;
    } else if (selected == null && customers.isNotEmpty) {
      selected = customers.first;
    }

    setState(() {
      _language = lang;
      _customers = customers;
      _selectedCustomer = selected;
      _isLoading = false;
    });
  }

  void _payFullBalance() {
    if (_selectedCustomer != null && _selectedCustomer!.currentBalance > 0) {
      _amountController.text = _selectedCustomer!.currentBalance.toStringAsFixed(0);
    }
  }

  Future<void> _submitPayment() async {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('select_customer_err')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    if (_amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('enter_valid_amount_err')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final note = _noteController.text.trim();

    await DatabaseHelper.instance.recordPaymentTransaction(
      customerId: _selectedCustomer!.id!,
      customerName: _selectedCustomer!.name,
      amount: _amount,
      note: note.isEmpty ? null : note,
      paymentMethod: _paymentMethod,
    );

    if (!mounted) return;

    Navigator.pop(context, true); // Return true to trigger dashboard refresh
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_t('payment_saved_success')}: ${_selectedCustomer!.name} (-${_amount.toStringAsFixed(2)})'),
        backgroundColor: AppTheme.accentGreen,
      ),
    );
  }

  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'en': {
        'title': 'Receive Payment',
        'customer_label': 'Select Customer',
        'current_debt': 'Current Debt',
        'pay_full_btn': 'Pay Full Debt',
        'amount_label': 'Payment Received Amount',
        'amount_hint': '0.00',
        'payment_method_label': 'Payment Method',
        'method_cash': 'Cash',
        'method_telebirr': 'Telebirr',
        'method_cbe': 'CBE Birr',
        'method_bank': 'Bank Transfer',
        'note_label': 'Receipt / Transaction Ref (Optional)',
        'note_hint': 'e.g. Telebirr Txn ID or notes',
        'summary_title': 'Balance Calculation',
        'previous_balance': 'Previous Debt:',
        'payment_deducted': 'Payment Received:',
        'remaining_debt': 'Remaining Debt:',
        'save_btn': 'Confirm & Save Payment',
        'select_customer_err': 'Please select a customer first',
        'enter_valid_amount_err': 'Please enter a valid payment amount',
        'payment_saved_success': 'Payment recorded successfully',
        'currency': 'ETB',
      },
      'om': {
        'title': 'Kaffaltii Fuudhi',
        'customer_label': 'Maamila Filadhaa',
        'current_debt': 'Liqii Duraanii',
        'pay_full_btn': 'Liqii Hunda Kaffali',
        'amount_label': 'Hamma Kaffaltii Fuudhamee',
        'amount_hint': '0.00',
        'payment_method_label': 'Karaa Kaffaltii',
        'method_cash': 'Qallaaduu (Cash)',
        'method_telebirr': 'Telebirr',
        'method_cbe': 'CBE Birr',
        'method_bank': 'Baankii',
        'note_label': 'Lakk Nagahee / Yaadannoo (Dirqama Miti)',
        'note_hint': 'Fkn: Lakk Nagahee Telebirr',
        'summary_title': 'Herrega Liqii',
        'previous_balance': 'Liqii Duraanii:',
        'payment_deducted': 'Kaffaltii Kaffalame:',
        'remaining_debt': 'Liqii Hafe:',
        'save_btn': 'Kaffaltii Mirkaneessi Galchi',
        'select_customer_err': 'Mee dura maamila filadhaa',
        'enter_valid_amount_err': 'Hamma kaffaltii sirrii galchaa',
        'payment_saved_success': 'Kaffaltiin milkaa\'inaan galmaa\'eera',
        'currency': 'Qr',
      },
      'am': {
        'title': 'ክፍያ ተቀበል',
        'customer_label': 'ደንበኛ ይምረጡ',
        'current_debt': 'የነበረው ቀሪ ዕዳ',
        'pay_full_btn': 'ሙሉውን ዕዳ ክፈል',
        'amount_label': 'የተቀበሉት የገንዘብ መጠን',
        'amount_hint': '0.00',
        'payment_method_label': 'የክፍያ ዘዴ',
        'method_cash': 'በጥሬ ገንዘብ',
        'method_telebirr': 'በቴሌብር',
        'method_cbe': 'በሲቢኢ ብር',
        'method_bank': 'በባንክ ሂሳብ',
        'note_label': 'የደረሰኝ ቁጥር / ማስታወሻ',
        'note_hint': 'ለምሳሌ፦ የቴሌብር ቁጥር',
        'summary_title': 'የሂሳብ ማጠቃለያ',
        'previous_balance': 'የነበረው ዕዳ:',
        'payment_deducted': 'የተከፈለ ገንዘብ:',
        'remaining_debt': 'ቀሪ ዕዳ:',
        'save_btn': 'ክፍያውን መዝግብ',
        'select_customer_err': 'እባክዎ መጀመሪያ ደንበኛ ይምረጡ',
        'enter_valid_amount_err': 'እባክዎ ትክክለኛ የብር መጠን ያስገቡ',
        'payment_saved_success': 'ክፍያው በተሳካ ሁኔታ ተመዝግቧል',
        'currency': 'ብር',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = _t('currency');
    final prevBalance = _selectedCustomer?.currentBalance ?? 0.0;
    final remainingBalance = (prevBalance - _amount) < 0 ? 0.0 : (prevBalance - _amount);

    return Scaffold(
      appBar: AppBar(
        title: Text(_t('title')),
        backgroundColor: AppTheme.accentGreen,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. CUSTOMER SELECTION CARD
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _t('customer_label'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      if (prevBalance > 0)
                        GestureDetector(
                          onTap: _payFullBalance,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.accentGreen.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '⚡ ${_t('pay_full_btn')}',
                              style: const TextStyle(
                                color: AppTheme.accentGreen,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Customer>(
                        isExpanded: true,
                        value: _selectedCustomer,
                        items: _customers.map((c) {
                          return DropdownMenuItem<Customer>(
                            value: c,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  c.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                Text(
                                  '${c.currentBalance.toStringAsFixed(0)} $currency',
                                  style: TextStyle(
                                    color: c.currentBalance > 0 ? AppTheme.accentRed : AppTheme.accentGreen,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (c) {
                          setState(() {
                            _selectedCustomer = c;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. AMOUNT INPUT FIELD
                  Text(
                    _t('amount_label'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.accentGreen,
                    ),
                    decoration: InputDecoration(
                      prefixText: '$currency ',
                      prefixStyle: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                      ),
                      hintText: _t('amount_hint'),
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 3. PAYMENT METHOD SELECTOR
                  Text(
                    _t('payment_method_label'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      _buildMethodChip('cash', '💵 ${_t('method_cash')}'),
                      const SizedBox(width: 8),
                      _buildMethodChip('telebirr', '📱 ${_t('method_telebirr')}'),
                      const SizedBox(width: 8),
                      _buildMethodChip('cbe_birr', '🏦 ${_t('method_cbe')}'),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 4. TRANSACTION REFERENCE NOTE
                  Text(
                    _t('note_label'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      hintText: _t('note_hint'),
                      prefixIcon: const Icon(Icons.receipt_rounded, color: AppTheme.accentGreen),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 5. CALCULATION SUMMARY CARD
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('summary_title'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.green.shade900,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_t('previous_balance'), style: const TextStyle(color: Colors.black87)),
                            Text('${prevBalance.toStringAsFixed(2)} $currency', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_t('payment_deducted'), style: const TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold)),
                            Text('-${_amount.toStringAsFixed(2)} $currency', style: const TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _t('remaining_debt'),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.black87),
                            ),
                            Text(
                              '${remainingBalance.toStringAsFixed(2)} $currency',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                                color: remainingBalance > 0 ? AppTheme.accentRed : AppTheme.accentGreen,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 6. CONFIRM BUTTON
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentGreen,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _submitPayment,
                    child: Text(_t('save_btn')),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildMethodChip(String method, String label) {
    final isSelected = _paymentMethod == method;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _paymentMethod = method;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.accentGreen : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.accentGreen : AppTheme.cardBorder,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
