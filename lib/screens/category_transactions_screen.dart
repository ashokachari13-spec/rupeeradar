import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/period_filter.dart';
import '../models/transaction.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/edit_transaction_sheet.dart';
import '../widgets/history_timeline.dart';
import '../widgets/transaction_detail_sheet.dart';
import 'add_transaction_screen.dart';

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

  Future<void> _addTransaction(BuildContext context) async {
    final initialType = category == ExpenseCategory.borrow
        ? TransactionType.credit
        : category == ExpenseCategory.lend
            ? TransactionType.debit
            : null;

    final result = await AddTransactionScreen.open(
      context,
      initialCategory: category,
      initialType: initialType,
      lockCategory: category.isBorrowOrLend,
    );

    if (result != null && context.mounted) {
      await FilterPreferencesService.instance.ensureTransactionVisible(result);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${category.label} transaction added')),
        );
      }
    }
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTransaction(context),
        backgroundColor: category.color,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text('Add ${category.label}'),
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
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      category.icon,
                      size: 48,
                      color: category.color.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No ${category.label.toLowerCase()} transactions for '
                      '${PeriodFilterHelper.label(period)}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap Add ${category.label} to create one — it is saved '
                      'like any other transaction.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.55),
                      ),
                    ),
                  ],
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
                  subtitle: Text(
                    '${txs.length} transaction${txs.length == 1 ? '' : 's'}',
                  ),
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
              const SizedBox(height: 72),
            ],
          );
        },
      ),
    );
  }
}
