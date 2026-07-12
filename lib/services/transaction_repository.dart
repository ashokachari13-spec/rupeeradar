import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/add_result.dart';
import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/period_filter.dart';
import '../models/sms_message.dart';
import '../models/transaction.dart';
import 'app_install_service.dart';
import 'deduplication_service.dart';
import 'recurring_detector.dart';
import 'receipt_ingest_guard.dart';
import 'receipt_uid_extractor.dart';
import 'transaction_detector.dart';
import 'transaction_parser.dart';

enum TransactionTypeFilter { all, debit, credit }

class TransactionRepository extends ChangeNotifier {
  TransactionRepository._();
  static final TransactionRepository instance = TransactionRepository._();

  static const _storageKey = 'transactions';
  static const _lastSmsSyncKey = 'last_sms_sync_ms';
  final List<Transaction> _transactions = [];
  final _listeners = <void Function()>[];
  final _installService = AppInstallService.instance;
  Future<void> _addChain = Future.value();

  List<Transaction> get transactions =>
      List.unmodifiable(_transactions..sort((a, b) => b.timestamp.compareTo(a.timestamp)));

  /// Calendar years that have at least one transaction, newest first.
  List<int> distinctTransactionYears() {
    if (_transactions.isEmpty) return [DateTime.now().year];
    final years = _transactions.map((t) => t.timestamp.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return years;
  }

  int transactionCountForYear(int year) =>
      _transactions.where((t) => t.timestamp.year == year).length;

  @override
  void addListener(void Function() listener) => _listeners.add(listener);

  @override
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void _notify() {
    notifyListeners();
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }

  List<Transaction> filtered({
    PeriodFilter? period,
    TransactionTypeFilter typeFilter = TransactionTypeFilter.all,
    PaymentSource? sourceFilter,
    ExpenseCategory? categoryFilter,
    DateTime? reference,
  }) {
    return transactions.where((t) {
      if (period != null &&
          !PeriodFilterHelper.isWithinPeriod(t.timestamp, period, reference)) {
        return false;
      }
      if (sourceFilter != null && t.paymentSource != sourceFilter) return false;
      if (categoryFilter != null && t.category != categoryFilter) return false;
      return switch (typeFilter) {
        TransactionTypeFilter.all => true,
        TransactionTypeFilter.debit => t.isDebit,
        TransactionTypeFilter.credit => t.isCredit,
      };
    }).toList();
  }

  double totalDebit({
    PeriodFilter? period,
    ExpenseCategory? category,
    DateTime? reference,
  }) =>
      filtered(
        period: period,
        typeFilter: TransactionTypeFilter.debit,
        categoryFilter: category,
        reference: reference,
      ).fold(0.0, (sum, t) => sum + t.amount);

  double totalCredit({PeriodFilter? period, DateTime? reference}) =>
      filtered(period: period, typeFilter: TransactionTypeFilter.credit, reference: reference)
          .fold(0.0, (sum, t) => sum + t.amount);

  double categorySpent({
    required ExpenseCategory category,
    PeriodFilter? period,
    DateTime? reference,
  }) =>
      totalDebit(period: period, category: category, reference: reference);

  /// Total amount tagged with [category] (debit + credit) in the period.
  double totalForCategory(
    ExpenseCategory category, {
    PeriodFilter? period,
    DateTime? reference,
  }) =>
      filtered(period: period, reference: reference, categoryFilter: category)
          .fold(0.0, (sum, t) => sum + t.amount);

  int countForCategory(
    ExpenseCategory category, {
    PeriodFilter? period,
    DateTime? reference,
  }) =>
      filtered(period: period, reference: reference, categoryFilter: category).length;

  int transactionCount({PeriodFilter? period, DateTime? reference}) =>
      filtered(period: period, reference: reference).length;

  List<CategoryTotals> categoryBreakdown({
    PeriodFilter? period,
    TransactionTypeFilter typeFilter = TransactionTypeFilter.debit,
    DateTime? reference,
  }) {
    final totals = <ExpenseCategory, CategoryTotals>{};
    for (final transaction in filtered(
      period: period,
      typeFilter: typeFilter,
      reference: reference,
    )) {
      final current = totals[transaction.category] ??
          CategoryTotals(category: transaction.category);
      totals[transaction.category] = CategoryTotals(
        category: transaction.category,
        debitTotal: current.debitTotal + (transaction.isDebit ? transaction.amount : 0),
        creditTotal: current.creditTotal + (transaction.isCredit ? transaction.amount : 0),
        count: current.count + 1,
      );
    }

    return totals.values.toList()
      ..sort((a, b) => b.spent.compareTo(a.spent));
  }

  ExpenseCategory? topSpendingCategory({PeriodFilter? period, DateTime? reference}) {
    final breakdown = categoryBreakdown(period: period, reference: reference);
    if (breakdown.isEmpty || breakdown.first.spent <= 0) return null;
    return breakdown.first.category;
  }

  List<SourceTotals> sourceBreakdown({
    PeriodFilter? period,
    DateTime? reference,
  }) {
    final totals = <PaymentSource, SourceTotals>{};
    for (final transaction in filtered(period: period, reference: reference)) {
      final current = totals[transaction.paymentSource] ??
          SourceTotals(source: transaction.paymentSource);
      totals[transaction.paymentSource] = SourceTotals(
        source: transaction.paymentSource,
        debitTotal: current.debitTotal + (transaction.isDebit ? transaction.amount : 0),
        creditTotal: current.creditTotal + (transaction.isCredit ? transaction.amount : 0),
        count: current.count + 1,
      );
    }

    return totals.values.toList()
      ..sort((a, b) => (b.debitTotal + b.creditTotal).compareTo(a.debitTotal + a.creditTotal));
  }

  ComparisonStats comparisonForPeriod(PeriodFilter period) {
    final currentStart = PeriodFilterHelper.rangeStart(period);
    final currentEnd = PeriodFilterHelper.rangeEnd(period);
    final prevStart = PeriodFilterHelper.previousRangeStart(period);
    final prevEnd = PeriodFilterHelper.previousRangeEnd(period);

    double sumDebit(DateTime start, DateTime end) => transactions
        .where((t) =>
            t.isDebit &&
            PeriodFilterHelper.isWithinRange(t.timestamp, start, end))
        .fold(0.0, (s, t) => s + t.amount);

    double sumCredit(DateTime start, DateTime end) => transactions
        .where((t) =>
            t.isCredit &&
            PeriodFilterHelper.isWithinRange(t.timestamp, start, end))
        .fold(0.0, (s, t) => s + t.amount);

    final hasPreviousData = transactions.any(
      (t) => PeriodFilterHelper.isWithinRange(t.timestamp, prevStart, prevEnd),
    );

    return ComparisonStats(
      currentSpent: sumDebit(currentStart, currentEnd),
      previousSpent: sumDebit(prevStart, prevEnd),
      currentReceived: sumCredit(currentStart, currentEnd),
      previousReceived: sumCredit(prevStart, prevEnd),
      hasPreviousData: hasPreviousData,
    );
  }

  List<ChartPoint> chartData({
    required ChartGranularity granularity,
    PeriodFilter period = PeriodFilter.month,
    DateTime? reference,
  }) {
    final now = reference ?? DateTime.now();
    final start = PeriodFilterHelper.rangeStart(period, now);
    final end = PeriodFilterHelper.rangeEnd(period, now);
    final txs = transactions.where(
      (t) => PeriodFilterHelper.isWithinRange(t.timestamp, start, end),
    );

    switch (period) {
      case PeriodFilter.today:
        return _twoHourlyChart(txs);
      case PeriodFilter.week:
        return _dailyChart(
          txs,
          start,
          7,
          labelFor: (date) => DateFormat('d MMM').format(date),
        );
      case PeriodFilter.month:
        final days = DateTime(start.year, start.month + 1, 0).day;
        return _dailyChart(
          txs,
          start,
          days,
          labelFor: (date) => '${date.day}',
        );
      case PeriodFilter.quarter:
        final days = end.difference(start).inDays + 1;
        return _dailyChart(
          txs,
          start,
          days,
          labelFor: (date) => DateFormat('d MMM').format(date),
        );
      case PeriodFilter.year:
        return _monthlyChart(txs, start.year);
    }
  }

  List<RecurringPattern> recurringPatterns({PeriodFilter? period, DateTime? reference}) {
    final txs = filtered(period: period ?? PeriodFilter.year, reference: reference);
    return RecurringDetector.detect(txs);
  }

  List<ChartPoint> _twoHourlyChart(Iterable<Transaction> txs) {
    final buckets = List.generate(12, (_) => (debit: 0.0, credit: 0.0));
    for (final tx in txs) {
      final slot = tx.timestamp.hour ~/ 2;
      if (slot < 0 || slot >= 12) continue;
      if (tx.isDebit) {
        buckets[slot] = (debit: buckets[slot].debit + tx.amount, credit: buckets[slot].credit);
      } else {
        buckets[slot] = (debit: buckets[slot].debit, credit: buckets[slot].credit + tx.amount);
      }
    }
    return List.generate(12, (i) {
      return ChartPoint(
        label: '${i * 2}h',
        debitTotal: buckets[i].debit,
        creditTotal: buckets[i].credit,
        index: i.toDouble(),
      );
    });
  }

  List<ChartPoint> _dailyChart(
    Iterable<Transaction> txs,
    DateTime start,
    int days, {
    required String Function(DateTime date) labelFor,
  }) {
    final buckets = List.generate(days, (_) => (debit: 0.0, credit: 0.0));
    for (final tx in txs) {
      final index = tx.timestamp.difference(start).inDays;
      if (index < 0 || index >= days) continue;
      if (tx.isDebit) {
        buckets[index] = (debit: buckets[index].debit + tx.amount, credit: buckets[index].credit);
      } else {
        buckets[index] = (debit: buckets[index].debit, credit: buckets[index].credit + tx.amount);
      }
    }
    return List.generate(days, (i) {
      final date = start.add(Duration(days: i));
      return ChartPoint(
        label: labelFor(date),
        debitTotal: buckets[i].debit,
        creditTotal: buckets[i].credit,
        index: i.toDouble(),
      );
    });
  }

  List<ChartPoint> _monthlyChart(Iterable<Transaction> txs, int year) {
    final buckets = List.generate(12, (_) => (debit: 0.0, credit: 0.0));
    for (final tx in txs) {
      if (tx.timestamp.year != year) continue;
      final index = tx.timestamp.month - 1;
      if (tx.isDebit) {
        buckets[index] = (debit: buckets[index].debit + tx.amount, credit: buckets[index].credit);
      } else {
        buckets[index] = (debit: buckets[index].debit, credit: buckets[index].credit + tx.amount);
      }
    }
    return List.generate(12, (i) {
      return ChartPoint(
        label: DateFormat('MMM').format(DateTime(year, i + 1)),
        debitTotal: buckets[i].debit,
        creditTotal: buckets[i].credit,
        index: i.toDouble(),
      );
    });
  }

  Future<void> load() async {
    await _installService.initialize();
    final installTime = await _installService.getInstallTime();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return;

    final list = jsonDecode(raw) as List<dynamic>;
    final loaded = list
        .map((e) => TransactionParser.enrich(Transaction.fromJson(e as Map<String, dynamic>)))
        .where(
          (t) =>
              !t.timestamp.isBefore(installTime) ||
              t.captureChannel == CaptureChannel.receipt,
        )
        .toList();

    _transactions
      ..clear()
      ..addAll(_markRecurring(loaded));

    await _persist();
    _notify();
  }

  /// Replaces all local transactions from a Drive/local backup.
  /// Skips install-time filtering so restored history is preserved.
  Future<void> replaceFromBackup(List<Transaction> items) async {
    final enriched = items
        .map((t) => TransactionParser.enrich(t))
        .toList();
    _transactions
      ..clear()
      ..addAll(_markRecurring(enriched));
    await _persist();
    _notify();
  }

  Future<AddResult> addFromReceipt(Transaction receipt) {
    return _serializedAdd(() => _addFromReceiptUnlocked(receipt));
  }

  Future<AddResult> _addFromReceiptUnlocked(Transaction receipt) async {
    ReceiptIngestGuard.instance.registerReceipt(receipt);

    final capturedAt = receipt.capturedAt ?? DateTime.now();
    final classified = TransactionParser.enrich(
      receipt.copyWith(capturedAt: capturedAt),
    );

    if (classified.transactionUid != null) {
      final uidIndex = _transactions.indexWhere(
        (t) => t.transactionUid == classified.transactionUid,
      );
      if (uidIndex >= 0) {
        return await _replaceExistingWithReceipt(uidIndex, classified, capturedAt);
      }
    }

    if (classified.receiptFingerprint != null) {
      final fpIndex = _transactions.indexWhere(
        (t) => t.receiptFingerprint == classified.receiptFingerprint,
      );
      if (fpIndex >= 0) {
        return await _replaceExistingWithReceipt(fpIndex, classified, capturedAt);
      }
    }

    final duplicateIndex = _findDuplicateIndex(classified);
    if (duplicateIndex >= 0) {
      return await _replaceExistingWithReceipt(duplicateIndex, classified, capturedAt);
    }

    _transactions.add(classified);
    await _persist();
    _notify();
    return AddResult.added(classified);
  }

  Future<AddResult> _replaceExistingWithReceipt(
    int existingIndex,
    Transaction classified,
    DateTime capturedAt,
  ) async {
    final existing = _transactions[existingIndex];

    _transactions[existingIndex] = classified.copyWith(
      id: existing.id,
      capturedAt: capturedAt,
      captureChannel: CaptureChannel.receipt,
      amount: classified.amount > 0 ? classified.amount : existing.amount,
      type: classified.type,
    );
    await _persist();
    _notify();
    final replacedNotification = existing.captureChannel == CaptureChannel.notification;
    return AddResult.added(_transactions[existingIndex], replacedNotification: replacedNotification);
  }

  Future<AddResult> add(Transaction transaction) {
    return _serializedAdd(() => _addUnlocked(transaction));
  }

  Future<AddResult> _addUnlocked(Transaction transaction) async {
    final installTime = await _installService.getInstallTime();
    if (transaction.timestamp.isBefore(installTime)) {
      return const AddResult.duplicate(DuplicateReason.general);
    }

    final capturedAt = transaction.capturedAt ?? DateTime.now();
    final classified = TransactionParser.enrich(
      transaction.copyWith(capturedAt: capturedAt),
    );

    if (classified.transactionUid != null &&
        _transactions.any((t) => t.transactionUid == classified.transactionUid)) {
      return const AddResult.duplicate(DuplicateReason.transactionUid);
    }

    if (classified.receiptFingerprint != null &&
        _transactions.any((t) => t.receiptFingerprint == classified.receiptFingerprint)) {
      return const AddResult.duplicate(DuplicateReason.receiptFingerprint);
    }

    final duplicateIndex = _findDuplicateIndex(classified);

    if (duplicateIndex >= 0) {
      final existing = _transactions[duplicateIndex];
      if (existing.captureChannel == CaptureChannel.receipt &&
          classified.captureChannel != CaptureChannel.receipt) {
        return const AddResult.duplicate(DuplicateReason.general);
      }

      final merged = DeduplicationService.pickPreferred(existing, classified);
      _transactions[duplicateIndex] = merged.copyWith(
        id: existing.id,
        capturedAt: existing.capturedAt ?? capturedAt,
      );
      await _persist();
      _notify();
      return const AddResult.duplicate(DuplicateReason.general);
    }

    if (_transactions.any((t) => t.id == classified.id)) {
      return const AddResult.duplicate(DuplicateReason.general);
    }

    _transactions.add(classified);
    await _persist();
    _notify();
    return AddResult.added(classified);
  }

  Future<Transaction?> addManual({
    required double amount,
    required TransactionType type,
    required PaymentSource paymentSource,
    required ExpenseCategory category,
    required DateTime timestamp,
    String? merchant,
    String? note,
  }) async {
    final rawText = note?.trim().isNotEmpty == true
        ? 'Manual ${type.name}: $note'
        : 'Manual ${type.name} via ${paymentSource.label}';

    return add(
      Transaction(
        id: Transaction.generateId(),
        amount: amount,
        type: type,
        merchant: merchant,
        rawText: rawText,
        captureChannel: CaptureChannel.manual,
        paymentSource: paymentSource,
        category: category,
        timestamp: timestamp,
        capturedAt: DateTime.now(),
        isManual: true,
      ),
    ).then((r) => r.transaction);
  }

  Future<List<AddResult>> ingestFromSms(List<SmsMessage> messages) async {
    final installTime = await _installService.getInstallTime();
    final prefs = await SharedPreferences.getInstance();
    final lastSyncMs = prefs.getInt(_lastSmsSyncKey) ?? 0;
    var maxProcessedMs = lastSyncMs;
    final results = <AddResult>[];

    final sorted = messages.toList()
      ..sort((a, b) => (a.date ?? 0).compareTo(b.date ?? 0));

    for (final sms in sorted) {
      final smsMs = sms.date ?? 0;
      if (smsMs <= lastSyncMs) continue;

      final smsTime = DateTime.fromMillisecondsSinceEpoch(smsMs);
      if (smsTime.isBefore(installTime)) continue;

      final body = sms.body ?? '';
      if (!TransactionDetector.isTransactionText(
        text: body,
        channel: CaptureChannel.sms,
        sender: sms.address,
      )) {
        continue;
      }

      final transaction = TransactionParser.parse(
        text: body,
        captureChannel: CaptureChannel.sms,
        timestamp: smsTime,
        sender: sms.address,
      );
      if (transaction == null) continue;

      final enriched = TransactionParser.enrich(
        transaction.copyWith(capturedAt: DateTime.now()),
      );
      final withUid = enriched.transactionUid != null
          ? enriched
          : enriched.copyWith(
              transactionUid: ReceiptUidExtractor.extractTransactionUid(
                enriched.rawText,
              ),
            );

      final result = await add(withUid);
      results.add(result);
      if (smsMs > maxProcessedMs) maxProcessedMs = smsMs;
    }

    if (maxProcessedMs > lastSyncMs) {
      await prefs.setInt(_lastSmsSyncKey, maxProcessedMs);
    }
    return results;
  }

  Future<AddResult> addFromIncomingSms(Transaction transaction) async {
    final result = await add(transaction);
    final smsMs = transaction.timestamp.millisecondsSinceEpoch;
    final prefs = await SharedPreferences.getInstance();
    final lastSyncMs = prefs.getInt(_lastSmsSyncKey) ?? 0;
    if (smsMs > lastSyncMs) {
      await prefs.setInt(_lastSmsSyncKey, smsMs);
    }
    return result;
  }

  @Deprecated('Use ingestFromSms')
  Future<void> loadFromSms(List<SmsMessage> messages) async {
    await ingestFromSms(messages);
  }

  Future<void> updateTransaction(Transaction updated) async {
    final index = _transactions.indexWhere((t) => t.id == updated.id);
    if (index < 0) return;
    _transactions[index] = updated;
    await _persist();
    _notify();
  }

  Future<void> deleteTransaction(String id) async {
    _transactions.removeWhere((t) => t.id == id);
    await _persist();
    _notify();
  }

  Future<void> deleteTransactions(Iterable<String> ids) async {
    final idSet = ids.toSet();
    if (idSet.isEmpty) return;
    _transactions.removeWhere((t) => idSet.contains(t.id));
    await _persist();
    _notify();
  }

  Future<void> toggleImportant(String id) async {
    final index = _transactions.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final current = _transactions[index];
    _transactions[index] = current.copyWith(isImportant: !current.isImportant);
    await _persist();
    _notify();
  }

  List<Transaction> _markRecurring(List<Transaction> list) {
    final patterns = RecurringDetector.detect(list);
    final keys = patterns.map((p) => p.merchant.toLowerCase()).toSet();
    return list
        .map(
          (t) => t.copyWith(
            isRecurring: keys.contains((t.merchant ?? '').toLowerCase()) || t.isAutoDebit,
          ),
        )
        .toList();
  }

  int _findDuplicateIndex(Transaction incoming) {
    for (var i = 0; i < _transactions.length; i++) {
      if (DeduplicationService.isDuplicate(_transactions[i], incoming)) {
        return i;
      }
    }
    return -1;
  }

  Future<AddResult> _serializedAdd(Future<AddResult> Function() action) {
    final completer = Completer<AddResult>();
    _addChain = _addChain.then((_) async {
      completer.complete(await action());
    }).catchError((Object error, StackTrace stack) {
      if (!completer.isCompleted) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final marked = _markRecurring(_transactions);
    _transactions
      ..clear()
      ..addAll(marked);
    final encoded = jsonEncode(_transactions.map((t) => t.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }
}
