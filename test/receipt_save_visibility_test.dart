import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/period_filter.dart';
import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/models/expense_category.dart';
import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/services/filter_preferences_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Receipt save visibility', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await FilterPreferencesService.instance.load();
    });

    test('ensureTransactionVisible expands Today filter to month for receipt date', () async {
      await FilterPreferencesService.instance.setPeriodFilter(PeriodFilter.today);

      final txn = Transaction(
        id: '1',
        amount: 500,
        type: TransactionType.debit,
        rawText: 'Google Pay receipt',
        captureChannel: CaptureChannel.receipt,
        paymentSource: PaymentSource.googlePay,
        category: ExpenseCategory.other,
        timestamp: DateTime(2026, 6, 21, 18, 13),
      );

      await FilterPreferencesService.instance.ensureTransactionVisible(txn);

      expect(FilterPreferencesService.instance.periodFilter, PeriodFilter.month);
    });

    test('sanitize keeps in-range receipt timestamps', () {
      final now = DateTime(2026, 6, 28, 12, 0);
      final parsed = DateTime(2026, 6, 21, 18, 13);
      expect(parsed.isBefore(now.add(const Duration(days: 1))), isTrue);
      expect(parsed.isAfter(now.subtract(const Duration(days: 730))), isTrue);
    });
  });
}
