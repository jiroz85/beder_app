import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';

/// PAGE 4: Give Credit Screen (Liqii Kennuu / ብድር መዝገቢያ)
///
/// Features:
/// 1. Fast customer selection with real-time balance indicator.
/// 2. Quick amount adder buttons (+50, +100, +200, +500).
/// 3. 1-tap quick item chips (Bread, Oil, Sugar, Soap, Coffee).
/// 4. Real-time projected balance calculation.
class GiveCreditScreen extends StatefulWidget {
  final Customer? preselectedCustomer;

  const GiveCreditScreen({super.key, this.preselectedCustomer});

  @override
  State<GiveCreditScreen> createState() => _GiveCreditScreenState();
}

class _GiveCreditScreenState extends State<GiveCreditScreen> {
  List<Customer> _customers = [];
  Customer? _selectedCustomer;
  bool _isLoading = true;
  String _language = 'en';

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  double _amount = 0.0;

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

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && _customers.isEmpty) {
      setState(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('language') ?? 'en';
    final customers = await DatabaseHelper.instance.getAllCustomers();

    Customer? selected;
    if (widget.preselectedCustomer != null) {
      selected = customers.firstWhere(
        (c) => c.id == widget.preselectedCustomer!.id,
        orElse: () => widget.preselectedCustomer!,
      );
    } else if (customers.isNotEmpty) {
      selected = customers.first;
    }

    if (!mounted) return;
    setState(() {
      _language = lang;
      _customers = customers;
      _selectedCustomer = selected;
      _isLoading = false;
    });
  }

  void _addQuickAmount(double value) {
    final current = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final updated = current + value;
    _amountController.text = updated == updated.roundToDouble()
        ? updated.toStringAsFixed(0)
        : updated.toStringAsFixed(2);
  }

  void _addQuickItem(String item) {
    final currentNote = _noteController.text.trim();
    if (currentNote.isEmpty) {
      _noteController.text = item;
    } else {
      _noteController.text = '$currentNote, $item';
    }
  }

  void _showQuickAddCustomerDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('quick_add_title'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(hintText: _t('quick_add_name_hint')),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(hintText: _t('quick_add_phone_hint')),
              textInputAction: TextInputAction.done,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('cancel_btn'))),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isNotEmpty) {
                final phone = phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim();
                final newId = await DatabaseHelper.instance.addCustomer(name: name, phone: phone);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                await _loadData(silent: true);
                if (!mounted || _customers.isEmpty) return;
                final newCustomer = _customers.firstWhere((c) => c.id == newId, orElse: () => _customers.first);
                setState(() {
                  _selectedCustomer = newCustomer;
                });
              }
            },
            child: Text(_t('save_short_btn')),
          ),
        ],
      ),
    );
  }

  Future<void> _submitCredit() async {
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

    await DatabaseHelper.instance.recordCreditTransaction(
      customerId: _selectedCustomer!.id!,
      customerName: _selectedCustomer!.name,
      amount: _amount,
      note: note.isEmpty ? null : note,
    );

    if (!mounted) return;

    Navigator.pop(context, true); // Return true to trigger dashboard refresh
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_t('credit_saved_success')}: ${_selectedCustomer!.name} (+${_amount.toStringAsFixed(2)})'),
        backgroundColor: AppTheme.accentGreen,
      ),
    );
  }

  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'en': {
        'title': 'Give Credit',
        'customer_label': 'Select Customer',
        'current_debt': 'Current Debt',
        'amount_label': 'Credit Amount',
        'amount_hint': '0.00',
        'note_label': 'Items / Note (Optional)',
        'note_hint': 'e.g. Oil and Sugar',
        'quick_items_label': 'Quick Item Tags:',
        'item_bread': 'Bread',
        'item_oil': 'Oil',
        'item_sugar': 'Sugar',
        'item_soap': 'Soap',
        'item_coffee': 'Coffee',
        'item_teff': 'Teff / Grain',
        'summary_title': 'Balance Calculation',
        'previous_balance': 'Previous Debt:',
        'new_credit_amount': 'New Credit Added:',
        'new_total_debt': 'New Total Debt:',
        'save_btn': 'Confirm & Save Credit',
        'select_customer_err': 'Please select a customer first',
        'enter_valid_amount_err': 'Please enter a valid credit amount',
        'credit_saved_success': 'Credit recorded successfully',
        'add_new_customer': '+ New Customer',
        'quick_add_title': 'Add New Customer',
        'quick_add_name_hint': 'Customer Full Name *',
        'quick_add_phone_hint': 'Phone Number (Optional)',
        'cancel_btn': 'Cancel',
        'save_short_btn': 'Save',
        'currency': 'ETB',
      },
      'om': {
        'title': 'Liqii Kenni',
        'customer_label': 'Maamila Filadhaa',
        'current_debt': 'Liqii Duraanii',
        'amount_label': 'Hamma Liqii',
        'amount_hint': '0.00',
        'note_label': 'Mi\'a / Yaadannoo (Dirqama Miti)',
        'note_hint': 'Fkn: Zayitii fi Sukkaara',
        'quick_items_label': 'Mi\'oota Yeroo Baay\'ee:',
        'item_bread': 'Daabboo',
        'item_oil': 'Zayitii',
        'item_sugar': 'Sukkaara',
        'item_soap': 'Saamunaa',
        'item_coffee': 'Buna',
        'item_teff': 'Xaafii',
        'summary_title': 'Herrega Liqii',
        'previous_balance': 'Liqii Duraanii:',
        'new_credit_amount': 'Liqii Haaraa:',
        'new_total_debt': 'Liqii Walii-gala Haaraa:',
        'save_btn': 'Liqii Mirkaneessi Galchi',
        'select_customer_err': 'Mee dura maamila filadhaa',
        'enter_valid_amount_err': 'Hamma liqii sirrii galchaa',
        'credit_saved_success': 'Liqiin milkaa\'inaan galmaa\'eera',
        'add_new_customer': '+ Maamila Haaraa',
        'quick_add_title': 'Maamila Haaraa Dabali',
        'quick_add_name_hint': 'Maqaa Guutuu Maamilaa *',
        'quick_add_phone_hint': 'Lakk Bilbilaa (Dirqama Miti)',
        'cancel_btn': 'Dhiisi',
        'save_short_btn': 'Galchi',
        'currency': 'Qr',
      },
      'am': {
        'title': 'ብድር መዝግብ',
        'customer_label': 'ደንበኛ ይምረጡ',
        'current_debt': 'የነበረው ቀሪ ዕዳ',
        'amount_label': 'የተሰጠው ብድር መጠን',
        'amount_hint': '0.00',
        'note_label': 'የእቃዎች ዝርዝር / ማስታወሻ',
        'note_hint': 'ለምሳሌ፦ ዘይት እና ስኳር',
        'quick_items_label': 'በብዛት የሚወሰዱ እቃዎች:',
        'item_bread': 'ዳቦ',
        'item_oil': 'ዘይት',
        'item_sugar': 'ስኳር',
        'item_soap': 'ሳሙና',
        'item_coffee': 'ቡና',
        'item_teff': 'ጤፍ / እህል',
        'summary_title': 'የሂሳብ ማጠቃለያ',
        'previous_balance': 'የነበረው ዕዳ:',
        'new_credit_amount': 'አዲስ የተሰጠ ብድር:',
        'new_total_debt': 'አዲሱ አጠቃላይ ዕዳ:',
        'save_btn': 'ብድሩን መዝግብ',
        'select_customer_err': 'እባክዎ መጀመሪያ ደንበኛ ይምረጡ',
        'enter_valid_amount_err': 'እባክዎ ትክክለኛ የብር መጠን ያስገቡ',
        'credit_saved_success': 'ብድሩ በተሳካ ሁኔታ ተመዝግቧል',
        'add_new_customer': '+ አዲስ ደንበኛ',
        'quick_add_title': 'አዲስ ደንበኛ መዝግብ',
        'quick_add_name_hint': 'የደንበኛው ሙሉ ስም *',
        'quick_add_phone_hint': 'ስልክ ቁጥር (አስገዳጅ አይደለም)',
        'cancel_btn': 'ተመለስ',
        'save_short_btn': 'መዝግብ',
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
    final projectedTotal = prevBalance + _amount;

    return Scaffold(
      appBar: AppBar(
        title: Text(_t('title')),
        backgroundColor: AppTheme.accentRed,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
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
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.accentRed,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                        label: Text(_t('add_new_customer'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        onPressed: _showQuickAddCustomerDialog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  _customers.isEmpty
                      ? InkWell(
                          onTap: _showQuickAddCustomerDialog,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_circle_outline, color: AppTheme.accentRed),
                                const SizedBox(width: 8),
                                Text(_t('add_new_customer'), style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        )
                      : Container(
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
                                      Expanded(
                                        child: Text(
                                          c.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${c.currentBalance.toStringAsFixed(0)} $currency',
                                        style: const TextStyle(
                                          color: AppTheme.accentRed,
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
                      color: AppTheme.accentRed,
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
                  const SizedBox(height: 12),

                  // QUICK ADD BUTTONS (+50, +100, +200, +500)
                  Row(
                    children: [
                      _buildQuickAddButton(50, currency),
                      const SizedBox(width: 8),
                      _buildQuickAddButton(100, currency),
                      const SizedBox(width: 8),
                      _buildQuickAddButton(200, currency),
                      const SizedBox(width: 8),
                      _buildQuickAddButton(500, currency),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // 3. ITEM DESCRIPTION & QUICK CHIPS
                  Text(
                    _t('note_label'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      hintText: _t('note_hint'),
                      prefixIcon: const Icon(Icons.edit_note_rounded, color: AppTheme.primaryNavy),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Quick Item Tag Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildItemChip('🍞 ${_t('item_bread')}'),
                      _buildItemChip('🛢️ ${_t('item_oil')}'),
                      _buildItemChip('🧂 ${_t('item_sugar')}'),
                      _buildItemChip('🧼 ${_t('item_soap')}'),
                      _buildItemChip('☕ ${_t('item_coffee')}'),
                      _buildItemChip('🌾 ${_t('item_teff')}'),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // 4. CALCULATION SUMMARY CARD
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('summary_title'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.red.shade900,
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
                            Text(_t('new_credit_amount'), style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                            Text('+${_amount.toStringAsFixed(2)} $currency', style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _t('new_total_debt'),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppTheme.accentRed),
                            ),
                            Text(
                              '${projectedTotal.toStringAsFixed(2)} $currency',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: AppTheme.accentRed),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 5. CONFIRM BUTTON
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentRed,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: _submitCredit,
                    child: Text(_t('save_btn')),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildQuickAddButton(double value, String currency) {
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          side: const BorderSide(color: AppTheme.cardBorder),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () => _addQuickAmount(value),
        child: Text(
          '+${value.toStringAsFixed(0)}',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.accentRed,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildItemChip(String label) {
    return ActionChip(
      backgroundColor: Colors.white,
      side: const BorderSide(color: AppTheme.cardBorder),
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      onPressed: () => _addQuickItem(label),
    );
  }
}
