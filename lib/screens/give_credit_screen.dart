import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';

/// Lightweight line item used in itemized credit entry mode.
class CreditLineItem {
  final String name;
  final double quantity;
  final double unitPrice;

  const CreditLineItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  double get lineTotal => quantity * unitPrice;
}

/// PAGE 4: Give Credit Screen (Liqii Kennuu / ብድር መዝገቢያ)
///
/// Features:
/// 1. Fast customer selection with real-time balance indicator.
/// 2. Quick Total mode with quick +/- math buttons (+50, +100, +200, +500, -10, -50).
/// 3. Optional Itemized mode (item name, quantity, unit price -> auto-total).
/// 4. Real-time projected balance calculation.
class GiveCreditScreen extends StatefulWidget {
  final Customer? preselectedCustomer;

  const GiveCreditScreen({super.key, this.preselectedCustomer});

  static double calculateItemsTotal(List<CreditLineItem> items) {
    return items.fold(0.0, (sum, item) => sum + item.lineTotal);
  }

  static String formatItemsNote(List<CreditLineItem> items) {
    return items.map((item) {
      final qtyStr = item.quantity == item.quantity.roundToDouble()
          ? item.quantity.toStringAsFixed(0)
          : item.quantity.toStringAsFixed(2);
      final totalStr = item.lineTotal == item.lineTotal.roundToDouble()
          ? item.lineTotal.toStringAsFixed(0)
          : item.lineTotal.toStringAsFixed(2);
      return '${item.name} x$qtyStr ($totalStr)';
    }).join(', ');
  }

  @override
  State<GiveCreditScreen> createState() => _GiveCreditScreenState();
}

class _GiveCreditScreenState extends State<GiveCreditScreen> {
  List<Customer> _customers = [];
  Customer? _selectedCustomer;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isItemizedMode = false;
  String _language = 'en';

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _itemNameController = TextEditingController();
  final TextEditingController _itemQtyController = TextEditingController(text: '1');
  final TextEditingController _itemPriceController = TextEditingController();

  final List<CreditLineItem> _items = [];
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
      final idx = customers.indexWhere((c) => c.id == widget.preselectedCustomer!.id);
      if (idx != -1) {
        selected = customers[idx];
      } else {
        customers.insert(0, widget.preselectedCustomer!);
        selected = widget.preselectedCustomer!;
      }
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

  void _adjustQuickAmount(double delta) {
    final current = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final updated = (current + delta) < 0 ? 0.0 : (current + delta);
    _amountController.text = updated == 0
        ? ''
        : (updated == updated.roundToDouble()
            ? updated.toStringAsFixed(0)
            : updated.toStringAsFixed(2));
  }

  void _addLineItem() {
    final name = _itemNameController.text.trim();
    final qty = double.tryParse(_itemQtyController.text.trim()) ?? 0.0;
    final price = double.tryParse(_itemPriceController.text.trim()) ?? 0.0;

    if (name.isEmpty || qty <= 0 || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('invalid_item_err')),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }

    setState(() {
      _items.add(CreditLineItem(name: name, quantity: qty, unitPrice: price));
      _itemNameController.clear();
      _itemQtyController.text = '1';
      _itemPriceController.clear();
    });
  }

  void _removeLineItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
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
    if (_isSubmitting) return;

    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('select_customer_err')), backgroundColor: AppTheme.accentRed),
      );
      return;
    }

    final double submitAmount =
        _isItemizedMode ? GiveCreditScreen.calculateItemsTotal(_items) : _amount;
    if (submitAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isItemizedMode ? _t('add_item_err') : _t('enter_valid_amount_err')),
          backgroundColor: AppTheme.accentRed,
        ),
      );
      return;
    }

    final manualNote = _noteController.text.trim();
    final String? finalNote = _isItemizedMode
        ? (manualNote.isEmpty
            ? GiveCreditScreen.formatItemsNote(_items)
            : '${GiveCreditScreen.formatItemsNote(_items)} • $manualNote')
        : (manualNote.isEmpty ? null : manualNote);

    setState(() => _isSubmitting = true);
    try {
      await DatabaseHelper.instance.recordCreditTransaction(
        customerId: _selectedCustomer!.id!,
        customerName: _selectedCustomer!.name,
        amount: submitAmount,
        note: finalNote,
      );

      if (!mounted) return;

      Navigator.pop(context, true); // Return true to trigger dashboard refresh
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_t('credit_saved_success')}: ${_selectedCustomer!.name} (+${submitAmount.toStringAsFixed(2)})'),
          backgroundColor: AppTheme.accentGreen,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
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
        'mode_quick': 'Quick Total',
        'mode_items': 'Itemized List',
        'item_name_hint': 'Item name (e.g. Oil)',
        'qty_hint': 'Qty',
        'price_hint': 'Unit price',
        'add_item_btn': '+ Add Item',
        'invalid_item_err': 'Enter item name, quantity, and unit price',
        'add_item_err': 'Please add at least one item',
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
        'mode_quick': 'Ida\'ama Saffisaa',
        'mode_items': 'Tarree Mi\'aa',
        'item_name_hint': 'Maqaa mi\'aa (Fkn: Zayitii)',
        'qty_hint': 'Baay\'ina',
        'price_hint': 'Gatii tokkoo',
        'add_item_btn': '+ Mi\'a Dabali',
        'invalid_item_err': 'Maqaa mi\'aa, baay\'ina fi gatii sirrii galchaa',
        'add_item_err': 'Mee yoo xiqqaate mi\'a tokko dabalaa',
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
        'mode_quick': 'ፈጣን ድምር',
        'mode_items': 'የእቃ ዝርዝር',
        'item_name_hint': 'የእቃ ስም (ለምሳሌ፦ ዘይት)',
        'qty_hint': 'ብዛት',
        'price_hint': 'የአንዱ ዋጋ',
        'add_item_btn': '+ እቃ ጨምር',
        'invalid_item_err': 'እባክዎ የእቃ ስም፣ ብዛት እና ዋጋ ያስገቡ',
        'add_item_err': 'እባክዎ ቢያንስ አንድ እቃ ይጨምሩ',
        'currency': 'ብር',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _itemNameController.dispose();
    _itemQtyController.dispose();
    _itemPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = _t('currency');
    final effectiveAmount =
        _isItemizedMode ? GiveCreditScreen.calculateItemsTotal(_items) : _amount;
    final prevBalance = _selectedCustomer?.currentBalance ?? 0.0;
    final projectedTotal = prevBalance + effectiveAmount;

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
                  const SizedBox(height: 16),

                  // ENTRY MODE SWITCH (Quick Total vs Itemized List)
                  Row(
                    children: [
                      _buildModeTab(false, _t('mode_quick')),
                      const SizedBox(width: 8),
                      _buildModeTab(true, _t('mode_items')),
                    ],
                  ),
                  const SizedBox(height: 18),

                  if (!_isItemizedMode) ...[
                    // 2A. QUICK TOTAL AMOUNT INPUT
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
                    const SizedBox(height: 10),

                    // QUICK ARITHMETIC BUTTONS (+50, +100, +200, +500, -10, -50)
                    Row(
                      children: [
                        _buildQuickAdjustButton(50, '+50'),
                        const SizedBox(width: 6),
                        _buildQuickAdjustButton(100, '+100'),
                        const SizedBox(width: 6),
                        _buildQuickAdjustButton(200, '+200'),
                        const SizedBox(width: 6),
                        _buildQuickAdjustButton(500, '+500'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildQuickAdjustButton(-10, '-10'),
                        const SizedBox(width: 8),
                        _buildQuickAdjustButton(-50, '-50'),
                      ],
                    ),
                  ] else ...[
                    // 2B. ITEMIZED MULTI-ITEM ENTRY
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _itemNameController,
                            decoration: InputDecoration(
                              hintText: _t('item_name_hint'),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _itemQtyController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: InputDecoration(
                                    hintText: _t('qty_hint'),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  ),
                                  textInputAction: TextInputAction.next,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: _itemPriceController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: InputDecoration(
                                    hintText: _t('price_hint'),
                                    prefixText: '$currency ',
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  ),
                                  textInputAction: TextInputAction.done,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppTheme.accentRed),
                              foregroundColor: AppTheme.accentRed,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                            label: Text(_t('add_item_btn'), style: const TextStyle(fontWeight: FontWeight.bold)),
                            onPressed: _addLineItem,
                          ),
                          if (_items.isNotEmpty) ...[
                            const Divider(height: 20),
                            ..._items.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final item = entry.value;
                              final qtyStr = item.quantity == item.quantity.roundToDouble()
                                  ? item.quantity.toStringAsFixed(0)
                                  : item.quantity.toStringAsFixed(2);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${item.name} ($qtyStr × ${item.unitPrice.toStringAsFixed(0)})',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                    ),
                                    Text(
                                      '${item.lineTotal.toStringAsFixed(2)} $currency',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.accentRed,
                                        fontSize: 13,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18, color: Colors.grey),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                                      onPressed: () => _removeLineItem(idx),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  ],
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
                            Text('+${effectiveAmount.toStringAsFixed(2)} $currency', style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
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
                    onPressed: _isSubmitting ? null : _submitCredit,
                    child: Text(_t('save_btn')),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildModeTab(bool itemized, String label) {
    final isSelected = _isItemizedMode == itemized;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _isItemizedMode = itemized),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.accentRed : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.accentRed : AppTheme.cardBorder,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAdjustButton(double delta, String label) {
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          side: const BorderSide(color: AppTheme.cardBorder),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () => _adjustQuickAmount(delta),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: delta >= 0 ? AppTheme.accentRed : AppTheme.primaryNavy,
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
