import '../models/period_filter.dart';
import '../models/transaction.dart';

class RecurringDetector {
  static const _autoDebitPatterns = [
    'auto debit',
    'auto-debit',
    'autodebit',
    'mandate',
    'subscription',
    'sip',
    'standing instruction',
    'ecs',
    'nach',
  ];

  static bool isAutoDebitText(String text) {
    final lower = text.toLowerCase();
    return _autoDebitPatterns.any(lower.contains);
  }

  static List<RecurringPattern> detect(List<Transaction> transactions) {
    final debits = transactions.where((t) => t.isDebit).toList();
    final groups = <String, List<Transaction>>{};

    for (final tx in debits) {
      final key = _merchantKey(tx);
      if (key.isEmpty) continue;
      groups.putIfAbsent(key, () => []).add(tx);
    }

    final patterns = <RecurringPattern>[];
    for (final entry in groups.entries) {
      final list = entry.value..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      if (list.length < 2) {
        final only = list.first;
        if (only.isAutoDebit || isAutoDebitText(only.rawText)) {
          patterns.add(_toPattern(list));
        }
        continue;
      }

      final amounts = list.map((t) => t.amount).toList();
      final avg = amounts.reduce((a, b) => a + b) / amounts.length;
      final similar = amounts.every((a) => (a - avg).abs() <= avg * 0.15);
      final hasAuto = list.any((t) => t.isAutoDebit || isAutoDebitText(t.rawText));

      if (similar || hasAuto || list.length >= 3) {
        patterns.add(_toPattern(list, forceAuto: hasAuto));
      }
    }

    patterns.sort((a, b) => b.avgAmount.compareTo(a.avgAmount));
    return patterns;
  }

  static RecurringPattern _toPattern(List<Transaction> list, {bool forceAuto = false}) {
    final avg = list.map((t) => t.amount).reduce((a, b) => a + b) / list.length;
    final merchant = list.first.merchant ?? _merchantKey(list.first);
    return RecurringPattern(
      merchant: merchant.isEmpty ? 'Recurring payment' : merchant,
      avgAmount: avg,
      occurrences: list.length,
      isAutoDebit: forceAuto || list.any((t) => t.isAutoDebit || isAutoDebitText(t.rawText)),
      category: list.first.category,
      lastDate: list.first.timestamp,
    );
  }

  static String _merchantKey(Transaction tx) {
    final raw = (tx.merchant ?? tx.rawText).toLowerCase();
    return raw.replaceAll(RegExp(r'[^a-z0-9]'), '').trim();
  }
}
