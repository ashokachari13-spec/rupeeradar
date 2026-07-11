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

    test('ensureTransactionVisible anchors year filter for past-year receipt', () async {
      await FilterPreferencesService.instance.setPeriodFilter(PeriodFilter.month);

      final txn = Transaction(
        id: '1',
        amount: 2413.95,
        type: TransactionType.debit,
        rawText: 'Paytm receipt',
        captureChannel: CaptureChannel.receipt,
        paymentSource: PaymentSource.paytm,
        category: ExpenseCategory.other,
        timestamp: DateTime(2025, 10, 14, 14, 6),
      );

      await FilterPreferencesService.instance.ensureTransactionVisible(txn);

      expect(FilterPreferencesService.instance.periodFilter, PeriodFilter.year);
      expect(FilterPreferencesService.instance.periodReference.year, 2025);
    });

    test('setYearFilter selects calendar year for filtering', () async {
      await FilterPreferencesService.instance.setYearFilter(2025);
      expect(FilterPreferencesService.instance.periodFilter, PeriodFilter.year);
      expect(FilterPreferencesService.instance.selectedYear, 2025);
    });

    test('manual period chip clears custom year reference', () async {
      await FilterPreferencesService.instance.setPeriodFilter(PeriodFilter.month);
      final txn = Transaction(
        id: '1',
        amount: 100,
        type: TransactionType.debit,
        rawText: 'old',
        captureChannel: CaptureChannel.receipt,
        paymentSource: PaymentSource.paytm,
        category: ExpenseCategory.other,
        timestamp: DateTime(2025, 10, 14),
      );
      await FilterPreferencesService.instance.ensureTransactionVisible(txn);
      expect(FilterPreferencesService.instance.hasCustomPeriodReference, isTrue);

      await FilterPreferencesService.instance.setPeriodFilter(PeriodFilter.month);
      expect(FilterPreferencesService.instance.hasCustomPeriodReference, isFalse);
    });
  });
}
