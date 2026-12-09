import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import '../services/database_helper.dart';
import '../services/amharic_normalizer.dart';
import '../theme/app_theme.dart';
import 'customer_detail_screen.dart';

/// PAGE 3: Customer Debt List (Tarree Maamiltootaa / የደንበኞች ዝርዝር)
///
/// Features:
/// 1. Instant search by name, phone, or nickname/area.
/// 2. Filter chips: All, Owing Only, Settled, Archived.
/// 3. Sort modes: Highest Debt, Recently Active, Oldest Unpaid, Name A-Z.
/// 4. Add Customer bottom sheet with optional existing paper debt migration.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  /// Sorts customers according to the selected sort mode.
  static List<Customer> sortCustomers(
    List<Customer> input,
    String sortBy,
    Map<int, DateTime> lastActivity,
  ) {
    final sorted = List<Customer>.from(input);
    DateTime activityFor(Customer c) =>
        (c.id != null ? lastActivity[c.id!] : null) ?? c.createdAt;

    sorted.sort((a, b) {
      switch (sortBy) {
        case 'recent':
          final cmp = activityFor(b).compareTo(activityFor(a));
          return cmp != 0 ? cmp : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'oldest_unpaid':
          final aOwing = a.currentBalance > 0;
          final bOwing = b.currentBalance > 0;
          if (aOwing != bOwing) return aOwing ? -1 : 1;
          if (aOwing) {
            final cmp = activityFor(a).compareTo(activityFor(b));
            if (cmp != 0) return cmp;
          }
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'name':
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'highest_debt':
        default:
          final cmp = b.currentBalance.compareTo(a.currentBalance);
          return cmp != 0 ? cmp : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });
    return sorted;
  }

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Customer> _allCustomers = [];
  List<Customer> _filteredCustomers = [];
  Map<int, DateTime> _lastActivity = {};
  bool _isLoading = true;
  String _language = 'en';

  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all'; // 'all', 'owing', 'settled', 'archived'
  String _selectedSort = 'highest_debt'; // 'highest_debt', 'recent', 'oldest_unpaid', 'name'

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(_applyFilterAndSearch);
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && _allCustomers.isEmpty) {
      setState(() => _isLoading = true);
    }
    final prefs = await SharedPreferences.getInstance();
    String lang = prefs.getString('language') ?? 'en';
    if (lang != 'en' && lang != 'om' && lang != 'am') {
      lang = 'en';
    }
    final results = await Future.wait([
      DatabaseHelper.instance.getAllCustomers(includeArchived: true),
      DatabaseHelper.instance.getCustomerLastActivityMap(),
    ]);
    final customers = results[0] as List<Customer>;
    final lastActivity = results[1] as Map<int, DateTime>;

    if (!mounted) return;
    setState(() {
      _language = lang;
      _allCustomers = customers;
      _lastActivity = lastActivity;
      _isLoading = false;
    });
    _applyFilterAndSearch();
  }

  Future<void> _toggleLanguage() async {
    final nextLang = _language == 'en' ? 'om' : (_language == 'om' ? 'am' : 'en');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', nextLang);
    setState(() {
      _language = nextLang;
    });
  }

  void _applyFilterAndSearch() {
    final query = _searchController.text.trim().toLowerCase();

    List<Customer> list = _allCustomers;

    // Apply Filter Tab
    if (_selectedFilter == 'archived') {
      list = list.where((c) => c.isArchived).toList();
    } else if (_selectedFilter == 'owing') {
      list = list.where((c) => !c.isArchived && c.currentBalance > 0).toList();
    } else if (_selectedFilter == 'settled') {
      list = list.where((c) => !c.isArchived && c.currentBalance <= 0).toList();
    } else {
      list = list.where((c) => !c.isArchived).toList();
    }

    // Apply Search Query with Amharic Fidel Normalization
    if (query.isNotEmpty) {
      // Normalize the query for fuzzy matching
      final normalizedQuery = AmharicNormalizer.normalize(query);
      
      list = list.where((c) {
        final name = c.name.toLowerCase();
        final phone = (c.phone ?? '').toLowerCase();
        final nickname = (c.nickname ?? '').toLowerCase();
        
        // Apply Amharic normalization to search fields
        final normalizedName = AmharicNormalizer.normalize(name);
        final normalizedNickname = AmharicNormalizer.normalize(nickname);
        
        // Check for matches in normalized or original fields
        return normalizedName.contains(normalizedQuery) || 
               name.contains(query) || 
               phone.contains(query) || 
               normalizedNickname.contains(normalizedQuery) || 
               nickname.contains(query);
      }).toList();
    }

    list = CustomersScreen.sortCustomers(list, _selectedSort, _lastActivity);

    setState(() {
      _filteredCustomers = list;
    });
  }

  String _t(String key) {
    final Map<String, Map<String, String>> dict = {
      'en': {
        'title': 'Customers Ledger',
        'search_hint': 'Search customer name or phone...',
        'filter_all': 'All',
        'filter_owing': 'Owing Only',
        'filter_settled': 'Settled (0)',
        'filter_archived': 'Archived',
        'sort_tooltip': 'Sort Customers',
        'sort_highest_debt': 'Highest Debt',
        'sort_recent': 'Recently Active',
        'sort_oldest_unpaid': 'Oldest Unpaid',
        'sort_name': 'Name (A–Z)',
        'status_archived': 'Archived',
        'no_customers_found': 'No customers found',
        'add_customer_btn': 'Add Customer',
        'new_customer_title': 'Add New Customer',
        'name_label': 'Customer Full Name *',
        'name_hint': 'e.g. Abebe Kebede',
        'phone_label': 'Phone Number (Optional)',
        'phone_hint': '09xxxxxxxx',
        'nickname_label': 'Area / Nickname (Optional)',
        'nickname_hint': 'e.g. Taxi driver or Woreda 03',
        'initial_debt_label': 'Existing Paper Debt (Optional)',
        'initial_debt_hint': '0.00 ETB',
        'save_btn': 'Save Customer',
        'cancel_btn': 'Cancel',
        'name_required': 'Customer name is required',
        'customer_added': 'Customer added successfully!',
        'status_debt': 'Debt',
        'status_settled': 'Settled',
        'currency': 'ETB',
      },
      'om': {
        'title': 'Galmee Maamiltootaa',
        'search_hint': 'Maqaa ykn lakk bilbilaa barbaadaa...',
        'filter_all': 'Hunda',
        'filter_owing': 'Kan Liqaa Qaban',
        'filter_settled': 'Kan Kaffalan (0)',
        'filter_archived': 'Kuufame',
        'sort_tooltip': 'Tartiiba Jijjiiri',
        'sort_highest_debt': 'Liqii Guddaa',
        'sort_recent': 'Sochii Dhihoo',
        'sort_oldest_unpaid': 'Kan Ture (Hin Kaffalamne)',
        'sort_name': 'Maqaa (A–Z)',
        'status_archived': 'Kuufame',
        'no_customers_found': 'Maamilichi hin argamne',
        'add_customer_btn': 'Maamila Dabali',
        'new_customer_title': 'Maamila Haaraa Galchi',
        'name_label': 'Maqaa Guutuu Maamilaa *',
        'name_hint': 'Fkn: Caalaa Tolasaa',
        'phone_label': 'Lakk Bilbilaa (Dirqama Miti)',
        'phone_hint': '09xxxxxxxx',
        'nickname_label': 'Iddoo / Maqaa Dabalataa (Dirqama Miti)',
        'nickname_hint': 'Fkn: Konkolaachisaa ykn Ganda 03',
        'initial_debt_label': 'Liqii Waraqaa Kan Duraanii (Dirqama Miti)',
        'initial_debt_hint': '0.00 Qr',
        'save_btn': 'Maamila Galchi',
        'cancel_btn': 'Dhiisi',
        'name_required': 'Maqaan maamilaa barbaachisaadha',
        'customer_added': 'Maamilichi milkaa\'inaan galmaa\'eera!',
        'status_debt': 'Liqii',
        'status_settled': 'Kaffalame',
        'currency': 'Qr',
      },
      'am': {
        'title': 'የደንበኞች መዝገብ',
        'search_hint': 'በስም ወይም በስልክ ይፈልጉ...',
        'filter_all': 'ሁሉም',
        'filter_owing': 'ባለዕዳዎች ብቻ',
        'filter_settled': 'የከፈሉ (0)',
        'filter_archived': 'የተቀመጡ (Archived)',
        'sort_tooltip': 'ደርድር',
        'sort_highest_debt': 'ከፍተኛ ዕዳ',
        'sort_recent': 'የቅርብ ጊዜ እንቅስቃሴ',
        'sort_oldest_unpaid': 'ብዙ ጊዜ ያልተከፈለ',
        'sort_name': 'በስም (A–Z)',
        'status_archived': 'የተቀመጠ',
        'no_customers_found': 'ምንም ደንበኛ አልተገኘም',
        'add_customer_btn': 'ደንበኛ መዝግብ',
        'new_customer_title': 'አዲስ ደንበኛ መመዝገቢያ',
        'name_label': 'የደንበኛው ሙሉ ስም *',
        'name_hint': 'ለምሳሌ፦ አበበ ከበደ',
        'phone_label': 'ስልክ ቁጥር (አስገዳጅ አይደለም)',
        'phone_hint': '09xxxxxxxx',
        'nickname_label': 'ሰፈር / መጠሪያ (አስገዳጅ አይደለም)',
        'nickname_hint': 'ለምሳሌ፦ ባለታክሲው ወይም ወረዳ 03',
        'initial_debt_label': 'የቀድሞ የወረቀት ብድር (ካለ)',
        'initial_debt_hint': '0.00 ብር',
        'save_btn': 'ደንበኛውን መዝግብ',
        'cancel_btn': 'ተመለስ',
        'name_required': 'እባክዎ የደንበኛውን ስም ያስገቡ',
        'customer_added': 'ደንበኛው በተሳካ ሁኔታ ተመዝግቧል!',
        'status_debt': 'ዕዳ',
        'status_settled': 'የተከፈለ',
        'currency': 'ብር',
      },
    };
    return dict[_language]?[key] ?? key;
  }

  // Bottom Sheet Modal to Add Customer
  void _showAddCustomerBottomSheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final nicknameCtrl = TextEditingController();
    final debtCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            top: 24,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _t('new_customer_title'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 12),

                // Full Name
                Text(_t('name_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(hintText: _t('name_hint')),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // Phone Number
                Text(_t('phone_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(hintText: _t('phone_hint')),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // Nickname / Area
                Text(_t('nickname_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: nicknameCtrl,
                  decoration: InputDecoration(hintText: _t('nickname_hint')),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),

                // Existing Paper Debt Migration
                Text(_t('initial_debt_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextField(
                  controller: debtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: _t('initial_debt_hint'),
                    prefixIcon: const Icon(Icons.receipt_long_rounded, color: AppTheme.accentRed),
                  ),
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 24),

                // Submit Button
                ElevatedButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(_t('name_required')), backgroundColor: AppTheme.accentRed),
                      );
                      return;
                    }

                    final phone = phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim();
                    final nickname = nicknameCtrl.text.trim().isEmpty ? null : nicknameCtrl.text.trim();
                    final parsedDebt = double.tryParse(debtCtrl.text.trim()) ?? 0.0;
                    final initialDebt = parsedDebt < 0 ? 0.0 : parsedDebt;

                    await DatabaseHelper.instance.addCustomer(
                      name: name,
                      phone: phone,
                      nickname: nickname,
                      initialDebt: initialDebt,
                    );

                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(_t('customer_added')), backgroundColor: AppTheme.accentGreen),
                    );
                    _loadData(silent: true); // Refresh list seamlessly
                  },
                  child: Text(_t('save_btn')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = _t('currency');

    return Scaffold(
      appBar: AppBar(
        title: Text(_t('title')),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded, color: Colors.white),
            tooltip: _t('sort_tooltip'),
            onSelected: (value) {
              setState(() => _selectedSort = value);
              _applyFilterAndSearch();
            },
            itemBuilder: (context) => [
              _buildSortMenuItem('highest_debt', _t('sort_highest_debt')),
              _buildSortMenuItem('recent', _t('sort_recent')),
              _buildSortMenuItem('oldest_unpaid', _t('sort_oldest_unpaid')),
              _buildSortMenuItem('name', _t('sort_name')),
            ],
          ),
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
          const SizedBox(width: 12),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(_t('add_customer_btn'), style: const TextStyle(fontWeight: FontWeight.bold)),
        onPressed: _showAddCustomerBottomSheet,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // SEARCH BAR
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: _t('search_hint'),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryNavy),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),

                // FILTER CHIPS (All, Owing Only, Settled)
                Container(
                  width: double.infinity,
                  color: Colors.white,
                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildFilterChip('all', _t('filter_all')),
                      _buildFilterChip('owing', _t('filter_owing')),
                      _buildFilterChip('settled', _t('filter_settled')),
                      _buildFilterChip('archived', _t('filter_archived')),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1),

                // CUSTOMERS LIST
                Expanded(
                  child: _filteredCustomers.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.people_outline_rounded, size: 64, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              Text(
                                _t('no_customers_found'),
                                style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _loadData(silent: true),
                          child: ListView.separated(
                            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            itemCount: _filteredCustomers.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final customer = _filteredCustomers[index];
                              return _buildCustomerCard(customer, currency);
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  PopupMenuItem<String> _buildSortMenuItem(String value, String label) {
    final isSelected = _selectedSort == value;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(
            isSelected ? Icons.check_rounded : Icons.sort_rounded,
            size: 18,
            color: isSelected ? AppTheme.primaryNavy : Colors.grey,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? AppTheme.primaryNavy : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppTheme.primaryNavy,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 13,
      ),
      side: BorderSide(color: isSelected ? AppTheme.primaryNavy : AppTheme.cardBorder),
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedFilter = value;
          });
          _applyFilterAndSearch();
        }
      },
    );
  }

  Widget _buildCustomerCard(Customer customer, String currency) {
    final hasDebt = customer.currentBalance > 0;
    final initials = customer.name.isNotEmpty ? customer.name.substring(0, 1).toUpperCase() : '?';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: hasDebt ? AppTheme.accentRed.withValues(alpha: 0.12) : Colors.grey.shade200,
          child: Text(
            initials,
            style: TextStyle(
              color: hasDebt ? AppTheme.accentRed : Colors.grey.shade700,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        title: Text(
          customer.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (customer.nickname != null && customer.nickname!.isNotEmpty)
              Text(
                customer.nickname!,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            if (customer.phone != null && customer.phone!.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 13, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    customer.phone!,
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                  ),
                ],
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${customer.currentBalance.toStringAsFixed(2)} $currency',
              style: TextStyle(
                color: hasDebt ? AppTheme.accentRed : AppTheme.accentGreen,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            Text(
              customer.isArchived
                  ? _t('status_archived')
                  : (hasDebt ? _t('status_debt') : _t('status_settled')),
              style: TextStyle(
                fontSize: 11,
                color: customer.isArchived
                    ? Colors.grey.shade600
                    : (hasDebt ? AppTheme.accentRed : AppTheme.accentGreen),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => CustomerDetailScreen(customer: customer),
            ),
          ).then((_) => _loadData(silent: true));
        },
      ),
    );
  }
}
