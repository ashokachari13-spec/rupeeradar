import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/edit_transaction_sheet.dart';
import '../widgets/history_timeline.dart';
import '../widgets/transaction_detail_sheet.dart';

/// Full-screen list of Borrow or Lend transactions for the active period.
class CategoryTransactionsScreen extends StatelessWidget {
  const CategoryTransactionsScreen({
    super.key,
    required this.category,
  });

  final ExpenseCategory category;

  static Future<void> open(BuildContext context, ExpenseCategory category) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryTransactionsScreen(category: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Scaffold(
      appBar: AppBar(
        title: Text(category.label),
        backgroundColor: category.color,
        foregroundColor: Colors.white,
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([filters, repository]),
        builder: (context, _) {
          final period = filters.periodFilter;
          final reference = filters.periodReference;
          final txs = repository.filtered(
            period: period,
            categoryFilter: category,
            reference: reference,
          )..sort((a, b) {
              final timeCompare = b.timestamp.compareTo(a.timestamp);
              if (timeCompare != 0) return timeCompare;
              final aCaptured = a.capturedAt ?? a.timestamp;
              final bCaptured = b.capturedAt ?? b.timestamp;
              return bCaptured.compareTo(aCaptured);
            });

          final total = txs.fold<double>(0, (s, t) => s + t.amount);

          if (txs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No ${category.label.toLowerCase()} transactions for ${PeriodFilterHelper.label(period)}.\n'
                  'Tag a transaction as ${category.label} to see it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Material(
                color: category.color.withValues(alpha: 0.1),
                child: ListTile(
                  leading: Icon(category.icon, color: category.color),
                  title: Text(
                    currency.format(total),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: category.color,
                      fontSize: 18,
                    ),
                  ),
                  subtitle: Text('${txs.length} transaction${txs.length == 1 ? '' : 's'}'),
                ),
              ),
              Expanded(
                child: HistoryTimeline(
                  transactions: txs,
                  lineColor: category.color,
                  onTap: (tx) => TransactionDetailSheet.show(context, tx),
                  onEdit: (tx) => EditTransactionSheet.show(context, tx),
                  onDelete: (tx) async {
                    await TransactionRepository.instance.deleteTransaction(tx.id);
                  },
                  onToggleImportant: (tx) =>
                      TransactionRepository.instance.toggleImportant(tx.id),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
