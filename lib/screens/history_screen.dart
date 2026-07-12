import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/transaction.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/transaction_detail_sheet.dart';
import '../widgets/edit_transaction_sheet.dart';
import '../widgets/period_filter_chips.dart';
import '../widgets/transaction_filters.dart';
import '../widgets/transaction_tile.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.loading,
    required this.onRefresh,
  });

  final bool loading;
  final Future<void> Function() onRefresh;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _debitColor = Color(0xFFFF9800);
  static const _creditColor = Color(0xFF4CAF50);

  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([filters, repository]),
      builder: (context, _) {
        final transactions = repository.filtered(
          period: filters.periodFilter,
          typeFilter: filters.typeFilter,
          sourceFilter: filters.sourceFilter,
          categoryFilter: filters.categoryFilter,
          reference: filters.periodReference,
        );

        final sorted = List<Transaction>.from(transactions)
          ..sort((a, b) {
            final timeCompare = b.timestamp.compareTo(a.timestamp);
            if (timeCompare != 0) return timeCompare;
            final aCaptured = a.capturedAt ?? a.timestamp;
            final bCaptured = b.capturedAt ?? b.timestamp;
            return bCaptured.compareTo(aCaptured);
          });

        final allVisibleSelected = sorted.isNotEmpty &&
            sorted.every((t) => _selectedIds.contains(t.id));

          return Column(
          children: [
            const PeriodFilterChips(),
            const TransactionFiltersPanel(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${sorted.length} transaction${sorted.length == 1 ? '' : 's'}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
            if (_selectionMode)
              _SelectionBar(
                selectedCount: _selectedIds.length,
                allSelected: allVisibleSelected,
                onClose: _exitSelectionMode,
                onToggleSelectAll: () => _toggleSelectAll(sorted),
                onDelete: _selectedIds.isEmpty
                    ? null
                    : () => _confirmBulkDelete(context),
              )
            else
              _SelectButton(onPressed: () => _enterSelectionMode()),
            Expanded(
              child: RefreshIndicator(
                onRefresh: widget.onRefresh,
                child: sorted.isEmpty
                    ? ListView(
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.35,
                            child: Center(
                              child: Text(
                                S.current.noTransactions,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) {
                          final tx = sorted[index];
                          final selected = _selectedIds.contains(tx.id);
                          return TransactionTile(
                            transaction: tx,
                            debitColor: _debitColor,
                            creditColor: _creditColor,
                            selectionMode: _selectionMode,
                            selected: selected,
                            onSelected: (value) => _setSelected(tx.id, value),
                            onTap: _selectionMode
                                ? () => _setSelected(tx.id, !selected)
                                : () => TransactionDetailSheet.show(context, tx),
                            onEdit: () => EditTransactionSheet.show(context, tx),
                            onDelete: () => _confirmDelete(context, tx),
                            onToggleImportant: () =>
                                repository.toggleImportant(tx.id),
                          );
                        },
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _enterSelectionMode() {
    setState(() => _selectionMode = true);
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _setSelected(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleSelectAll(List<Transaction> transactions) {
    setState(() {
      final allSelected = transactions.every((t) => _selectedIds.contains(t.id));
      if (allSelected) {
        for (final tx in transactions) {
          _selectedIds.remove(tx.id);
        }
      } else {
        for (final tx in transactions) {
          _selectedIds.add(tx.id);
        }
      }
    });
  }

  Future<void> _confirmDelete(BuildContext context, Transaction tx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text(
          'Remove ${tx.isDebit ? 'spent' : 'received'} of ₹${tx.amount.toStringAsFixed(0)}?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TransactionRepository.instance.deleteTransaction(tx.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction deleted')),
        );
      }
    }
  }

  Future<void> _confirmBulkDelete(BuildContext context) async {
    final ids = _selectedIds.toList();
    final count = ids.length;
    if (count == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete selected transactions?'),
        content: Text(
          'Remove $count transaction${count == 1 ? '' : 's'}? This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TransactionRepository.instance.deleteTransactions(ids);
      if (!context.mounted) return;
      _exitSelectionMode();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted $count transaction${count == 1 ? '' : 's'}')),
      );
    }
  }
}

class _SelectButton extends StatelessWidget {
  const _SelectButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.checklist, size: 20),
          label: const Text('Select'),
        ),
      ),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.selectedCount,
    required this.allSelected,
    required this.onClose,
    required this.onToggleSelectAll,
    required this.onDelete,
  });

  final int selectedCount;
  final bool allSelected;
  final VoidCallback onClose;
  final VoidCallback onToggleSelectAll;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Cancel',
              onPressed: onClose,
              icon: const Icon(Icons.close),
            ),
            Expanded(
              child: Text(
                selectedCount == 0 ? 'Select transactions' : '$selectedCount selected',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: onToggleSelectAll,
              child: Text(allSelected ? 'Deselect all' : 'Select all'),
            ),
            IconButton(
              tooltip: 'Delete selected',
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline,
                color: onDelete == null ? colorScheme.onSurface.withValues(alpha: 0.38) : Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
