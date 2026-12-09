import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:beder_app/main.dart';
import 'package:beder_app/models/customer.dart';
import 'package:beder_app/models/transaction_record.dart';
import 'package:beder_app/screens/customer_detail_screen.dart';
import 'package:beder_app/screens/customers_screen.dart';
import 'package:beder_app/screens/give_credit_screen.dart';
import 'package:beder_app/screens/onboarding_screen.dart';
import 'package:beder_app/screens/pin_lock_screen.dart';
import 'package:beder_app/screens/settings_screen.dart';
import 'package:beder_app/services/amharic_normalizer.dart';
import 'package:beder_app/services/database_helper.dart';
import 'package:beder_app/services/date_formatter.dart';
import 'package:beder_app/services/ethiopian_calendar.dart';
import 'package:beder_app/services/web_ledger_store.dart';

void main() {
  group('AmharicNormalizer', () {
    test('normalizes interchangeable Fidel characters across all vowel orders', () {
      expect(AmharicNormalizer.fuzzyMatch('አበበ', 'ዐበበ'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ሁሉ', 'ሑሉ'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ኃይል', 'ሀይል'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ኃይል', 'ሃይል'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ሥራ', 'ስራ'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ዓለም', 'አለም'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ፅሁፍ', 'ጽሑፍ'), isTrue);
      expect(AmharicNormalizer.fuzzyMatch('ሰላም', 'ሳላም'), isFalse);
    });
  });

  group('EthiopianCalendar', () {
    test('converts Gregorian dates around Pagume and New Year accurately', () {
      // 2015 E.C. was an Ethiopian leap year (2015 % 4 == 3 -> Pagume has 6 days)
      expect(EthiopianCalendar.toEthiopian(DateTime(2023, 9, 11)), [13, 6, 2015]);
      expect(EthiopianCalendar.toEthiopian(DateTime(2023, 9, 12)), [1, 1, 2016]);

      // 2016 E.C. was a common Ethiopian year (Pagume has 5 days)
      expect(EthiopianCalendar.toEthiopian(DateTime(2024, 9, 10)), [13, 5, 2016]);
      expect(EthiopianCalendar.toEthiopian(DateTime(2024, 9, 11)), [1, 1, 2017]);

      // December 7, 2026 G.C. == Hidar 28, 2019 E.C.
      expect(EthiopianCalendar.toEthiopian(DateTime(2026, 12, 7)), [3, 28, 2019]);
    });

    test('round-trips from Ethiopian to Gregorian accurately', () {
      final dates = [
        DateTime(2023, 9, 11),
        DateTime(2023, 9, 12),
        DateTime(2024, 9, 10),
        DateTime(2024, 9, 11),
        DateTime(2026, 12, 7),
        DateTime(2027, 9, 11),
        DateTime(2027, 9, 12),
      ];

      for (final gDate in dates) {
        final eth = EthiopianCalendar.toEthiopian(gDate);
        final roundTrip = EthiopianCalendar.fromEthiopian(eth[0], eth[1], eth[2]);
        expect(roundTrip, gDate);
      }
    });

    test('formats short dates safely for all languages including 2-char Amharic months', () {
      // Tir 1, 2018 E.C. (Amharic month 'ጥር' has length 2)
      final tirDate = EthiopianCalendar.fromEthiopian(5, 1, 2018);
      expect(
        DateFormatter.formatShortDateSync(tirDate, true, language: 'am'),
        '1 ጥር 2018',
      );
      expect(
        DateFormatter.formatShortDateSync(tirDate, true, language: 'en'),
        'Tir 1, 2018',
      );
      expect(
        DateFormatter.formatShortDateSync(tirDate, true, language: 'om'),
        '1 Amajjii 2018',
      );
    });
  });

  group('BederApp startup routing', () {
    testWidgets('shows OnboardingScreen when not onboarded', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const BederApp(
        isOnboarded: false,
        pinEnabled: false,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Beder Debter'), findsOneWidget);

      // Switching to Afaan Oromo and Amharic updates onboarding labels immediately
      await tester.tap(find.text('Oromoo'));
      await tester.pump();
      expect(find.text('Suuqi Debter'), findsOneWidget);

      await tester.tap(find.text('አማርኛ'));
      await tester.pump();
      expect(find.text('የሱቅ ደብተር'), findsOneWidget);
    });

    testWidgets('wrapInMobileFrame constrains wide viewports to mobile width', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Size? innerSize;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1280, 900)),
            child: BederApp.wrapInMobileFrame(
              Builder(
                builder: (context) {
                  innerSize = MediaQuery.of(context).size;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );

      expect(innerSize, const Size(390, 812));
    });

    testWidgets('shows PinLockScreen when onboarded with PIN enabled', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'is_onboarded': true,
        'pin_enabled': true,
        'pin_code': '4321',
        'shop_name': 'Abebe Kiosk',
        'language': 'en',
      });

      await tester.pumpWidget(const BederApp(
        isOnboarded: true,
        pinEnabled: true,
      ));
      await tester.pumpAndSettle();

      expect(find.byType(PinLockScreen), findsOneWidget);
      expect(find.text('Abebe Kiosk'), findsOneWidget);
      expect(find.text('Enter 4-Digit Security PIN'), findsOneWidget);

      // Tap wrong PIN '1111' -> shows error message
      for (int i = 0; i < 4; i++) {
        await tester.tap(find.text('1'));
      }
      await tester.pump();
      expect(find.text('Incorrect PIN. Please try again.'), findsOneWidget);
    });

    testWidgets('PinLockScreen renders Afaan Oromo and Amharic prompts', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'is_onboarded': true,
        'pin_enabled': true,
        'pin_code': '4321',
        'shop_name': 'Suuqi Caalaa',
        'language': 'om',
      });

      await tester.pumpWidget(const BederApp(
        isOnboarded: true,
        pinEnabled: true,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Koodii PIN Nageenyaa Digit 4 Galchaa'), findsOneWidget);

      SharedPreferences.setMockInitialValues({
        'is_onboarded': true,
        'pin_enabled': true,
        'pin_code': '4321',
        'shop_name': 'አበበ ሱቅ',
        'language': 'am',
      });

      await tester.pumpWidget(const BederApp(
        key: ValueKey('am_pin'),
        isOnboarded: true,
        pinEnabled: true,
      ));
      await tester.pumpAndSettle();
      expect(find.text('ባለ 4-አሃዝ የደህንነት ፒን ያስገቡ'), findsOneWidget);
    });
  });

  group('Backup & TransactionRecord serialization', () {
    test('parses valid v1.0 and v2.0 backup payloads', () {
      final payload = DatabaseHelper.parseBackupPayload({
        'version': '1.0',
        'customers': [
          {
            'id': 1,
            'name': 'Abebe Kebede',
            'phone': '0911223344',
            'nickname': 'Bole',
            'current_balance': 150.0,
            'created_at': '2026-12-01T10:00:00.000',
          },
        ],
        'transactions': [
          {
            'id': 10,
            'customer_id': 1,
            'customer_name': 'Abebe Kebede',
            'type': 'credit',
            'amount': 200.0,
            'note': 'Oil',
            'payment_method': 'cash',
            'created_at': '2026-12-01T10:00:00.000',
          },
          {
            'id': 11,
            'customer_id': 1,
            'customer_name': 'Abebe Kebede',
            'type': 'payment',
            'amount': 50.0,
            'note': 'Correction',
            'payment_method': 'cash',
            'reversed_tx_id': 10,
            'created_at': '2026-12-01T10:05:00.000',
          },
        ],
      });

      expect(payload.customers.length, 1);
      expect(payload.transactions.length, 2);
      expect(payload.transactions[0].isReversal, isFalse);
      expect(payload.transactions[1].isReversal, isTrue);
      expect(payload.transactions[1].reversedTxId, 10);
    });

    test('rejects malformed backup payloads', () {
      expect(
        () => DatabaseHelper.parseBackupPayload({'customers': []}),
        throwsFormatException,
      );
      expect(
        () => DatabaseHelper.parseBackupPayload({
          'customers': [
            {
              'id': 1,
              'name': 'Abebe',
              'current_balance': 50.0,
              'created_at': '2026-12-01T10:00:00.000',
            },
          ],
          'transactions': [
            {
              'id': 2,
              'customer_id': 999,
              'customer_name': 'Ghost',
              'type': 'credit',
              'amount': 50.0,
              'created_at': '2026-12-01T10:00:00.000',
            },
          ],
        }),
        throwsFormatException,
      );
      expect(
        TransactionRecord.fromMap({
          'id': 1,
          'customer_id': 1,
          'customer_name': 'Abebe',
          'type': 'credit',
          'amount': 100,
          'created_at': '2026-12-01T10:00:00.000',
        }).reversedTxId,
        isNull,
      );

      final legacyCustomer = Customer.fromMap({
        'id': 5,
        'name': 'Bekele',
        'current_balance': 0,
        'created_at': '2026-12-01T10:00:00.000',
      });
      expect(legacyCustomer.isArchived, isFalse);
      expect(legacyCustomer.lastRemindedAt, isNull);

      final archivedCustomer = Customer.fromMap({
        'id': 6,
        'name': 'Chala',
        'current_balance': 0,
        'is_archived': 1,
        'last_reminded_at': '2026-12-08T12:00:00.000',
        'created_at': '2026-12-01T10:00:00.000',
      });
      expect(archivedCustomer.isArchived, isTrue);
      expect(archivedCustomer.lastRemindedAt, DateTime.parse('2026-12-08T12:00:00.000'));
    });

    test('sorts customers by highest debt, recent activity, oldest unpaid, and name', () {
      final t1 = DateTime(2026, 12, 1);
      final t2 = DateTime(2026, 12, 5);
      final t3 = DateTime(2026, 12, 7);

      final c1 = Customer(id: 1, name: 'Zewdu', currentBalance: 300, createdAt: t1);
      final c2 = Customer(id: 2, name: 'Abebe', currentBalance: 500, createdAt: t2);
      final c3 = Customer(id: 3, name: 'Bekele', currentBalance: 0, createdAt: t3);

      final activity = {1: t1, 2: t3, 3: t2};

      expect(
        CustomersScreen.sortCustomers([c1, c2, c3], 'highest_debt', activity).map((c) => c.id),
        [2, 1, 3],
      );
      expect(
        CustomersScreen.sortCustomers([c1, c2, c3], 'recent', activity).map((c) => c.id),
        [2, 3, 1],
      );
      expect(
        CustomersScreen.sortCustomers([c1, c2, c3], 'oldest_unpaid', activity).map((c) => c.id),
        [1, 2, 3],
      );
      expect(
        CustomersScreen.sortCustomers([c1, c2, c3], 'name', activity).map((c) => c.id),
        [2, 3, 1],
      );
    });

    test('calculates itemized credit total and formatted note cleanly', () {
      const items = [
        CreditLineItem(name: 'Oil', quantity: 2, unitPrice: 150),
        CreditLineItem(name: 'Sugar', quantity: 1.5, unitPrice: 80),
      ];
      expect(GiveCreditScreen.calculateItemsTotal(items), 420.0);
      expect(
        GiveCreditScreen.formatItemsNote(items),
        'Oil x2 (300), Sugar x1.50 (120)',
      );
    });

    test('builds formatted customer statement text with summary and transactions', () {
      final customer = Customer(
        id: 1,
        name: 'Abebe Kebede',
        phone: '0911223344',
        currentBalance: 150,
        createdAt: DateTime(2026, 12, 1),
      );
      const summary = CustomerLedgerSummary(totalCredit: 250, totalRepaid: 100);
      final txns = [
        TransactionRecord(
          id: 1,
          customerId: 1,
          customerName: 'Abebe Kebede',
          type: 'credit',
          amount: 250,
          note: 'Teff',
          createdAt: DateTime(2026, 12, 1),
        ),
        TransactionRecord(
          id: 2,
          customerId: 1,
          customerName: 'Abebe Kebede',
          type: 'payment',
          amount: 100,
          createdAt: DateTime(2026, 12, 5),
        ),
      ];

      final statement = CustomerDetailScreen.buildStatementText(
        shopName: 'Bole Kiosk',
        customer: customer,
        summary: summary,
        transactions: txns,
        useEthiopianCalendar: false,
        language: 'en',
        telebirrAccount: '0911000000',
      );

      expect(statement, contains('Bole Kiosk — Customer Statement'));
      expect(statement, contains('Abebe Kebede (0911223344)'));
      expect(statement, contains('Total Credit: 250.00 ETB'));
      expect(statement, contains('Total Repaid: 100.00 ETB'));
      expect(statement, contains('Outstanding Balance: 150.00 ETB'));
      expect(statement, contains('+250.00 ETB (Teff)'));
      expect(statement, contains('-100.00 ETB'));
      expect(statement, contains('Telebirr: 0911000000'));
    });

    test('exports UTF-8 BOM CSV with escaped quotes, commas, and Amharic text', () {
      final csv = SettingsScreen.buildTransactionsCsv(
        transactions: [
          TransactionRecord(
            id: 5,
            customerId: 1,
            customerName: 'አበበ "ከበደ"',
            type: 'credit',
            amount: 320.5,
            note: 'Oil, Sugar',
            paymentMethod: 'cash',
            createdAt: DateTime(2026, 12, 9),
          ),
        ],
        useEthiopianCalendar: false,
        language: 'en',
      );

      expect(csv.startsWith('\uFEFFDate,Customer Name,Type,Amount'), isTrue);
      expect(csv, contains('"Dec 9, 2026"'));
      expect(csv, contains('"አበበ ""ከበደ"""'));
      expect(csv, contains('"Oil, Sugar"'));
      expect(csv, contains('320.50'));
    });

    test('WebLedgerStore supports customers, credit, duplicate check, reversal, and archive', () async {
      SharedPreferences.setMockInitialValues({});
      final store = WebLedgerStore();

      final custId = await store.addCustomer(
        name: 'Abebe Kebede',
        phone: '0911223344',
        initialDebt: 100,
      );
      final txId = await store.recordCreditTransaction(
        customerId: custId,
        customerName: 'Abebe Kebede',
        amount: 200,
        note: 'Oil',
      );
      await store.recordPaymentTransaction(
        customerId: custId,
        customerName: 'Abebe Kebede',
        amount: 50,
        paymentMethod: 'telebirr',
      );

      final customer = await store.getCustomerById(custId);
      expect(customer?.currentBalance, 250.0);

      final dup = await store.findRecentDuplicatePayment(customerId: custId, amount: 50);
      expect(dup, isNotNull);

      final txns = await store.getCustomerTransactions(custId);
      final oilTx = txns.firstWhere((t) => t.id == txId);
      await store.reverseTransaction(oilTx, reason: 'Wrong entry');

      final updatedCustomer = await store.getCustomerById(custId);
      expect(updatedCustomer?.currentBalance, 50.0);

      final summary = await store.getCustomerLedgerSummary(custId);
      expect(summary.totalCredit, 100.0);
      expect(summary.totalRepaid, 50.0);

      await store.setCustomerArchived(custId, true);
      expect((await store.getAllCustomers()).length, 0);
      expect((await store.getAllCustomers(includeArchived: true)).length, 1);

      // Reversed transaction pair must be excluded from dashboard today totals
      final metrics = await store.getDashboardMetrics();
      expect(metrics['totalDebt'], 50.0);
      expect(metrics['todayCredit'], 100.0);
      expect(metrics['todayCollected'], 50.0);

      // Backup restore replaces local state cleanly and reminder updates timestamp
      await store.restoreFromBackupMap({
        'version': '2.0',
        'customers': [
          {
            'id': 10,
            'name': 'Overdue Debtor',
            'current_balance': 400.0,
            'created_at': '2026-09-01T10:00:00.000',
          },
        ],
        'transactions': [
          {
            'id': 20,
            'customer_id': 10,
            'customer_name': 'Overdue Debtor',
            'type': 'credit',
            'amount': 400.0,
            'created_at': '2026-09-01T10:00:00.000',
          },
        ],
      });
      expect((await store.getHighRiskCustomers()).map((c) => c.id), [10]);
      await store.recordCustomerReminder(10);
      expect((await store.getCustomerById(10))?.lastRemindedAt, isNotNull);

      // Restored IDs must advance ID counters so new records never collide
      final newCustId = await store.addCustomer(name: 'Fresh Customer', initialDebt: 50);
      final newTxns = await store.getCustomerTransactions(newCustId);
      expect(newCustId, greaterThan(10));
      expect(newTxns.first.id, greaterThan(20));
    });
  });
}
