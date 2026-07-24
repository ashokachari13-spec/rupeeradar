import 'package:flutter/material.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';

class TransactionFiltersPanel extends StatelessWidget {
  const TransactionFiltersPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;

    return AnimatedBuilder(
      animation: filters,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: _TypeFilterDropdown(
                  value: filters.typeFilter,
                  onSelected: filters.setTypeFilter,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _SourceFilterDropdown(
                  value: filters.sourceFilter,
                  onSelected: filters.setSourceFilter,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _CategoryFilterDropdown(
                  value: filters.categoryFilter,
                  onSelected: filters.setCategoryFilter,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _typeLabel(TransactionTypeFilter filter) => switch (filter) {
      TransactionTypeFilter.all => 'All Types',
      TransactionTypeFilter.debit => 'Spent Only',
      TransactionTypeFilter.credit => 'Received Only',
    };

class _TypeFilterDropdown extends StatelessWidget {
  const _TypeFilterDropdown({
    required this.value,
    required this.onSelected,
  });

  final TransactionTypeFilter value;
  final ValueChanged<TransactionTypeFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<TransactionTypeFilter>(
      tooltip: 'Filter by type',
      offset: const Offset(0, 40),
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final f in TransactionTypeFilter.values)
          CheckedPopupMenuItem<TransactionTypeFilter>(
            value: f,
            checked: f == value,
            child: Text(_typeLabel(f)),
          ),
      ],
      child: _FilterField(label: _typeLabel(value)),
    );
  }
}

class _SourceFilterDropdown extends StatelessWidget {
  const _SourceFilterDropdown({
    required this.value,
    required this.onSelected,
  });

  final PaymentSource? value;
  final ValueChanged<PaymentSource?> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<PaymentSource?>(
      tooltip: 'Filter by source',
      offset: const Offset(0, 40),
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(maxHeight: 320, minWidth: 200),
      onSelected: onSelected,
      itemBuilder: (context) => [
        CheckedPopupMenuItem<PaymentSource?>(
          value: null,
          checked: value == null,
          child: const Text('All Sources'),
        ),
        const PopupMenuDivider(),
        for (final s in PaymentSource.values)
          CheckedPopupMenuItem<PaymentSource?>(
            value: s,
            checked: s == value,
            child: Row(
              children: [
                Icon(s.icon, size: 18, color: s.color),
                const SizedBox(width: 10),
                Expanded(child: Text(s.label)),
              ],
            ),
          ),
      ],
      child: _FilterField(label: value?.label ?? 'All Sources'),
    );
  }
}

class _CategoryFilterDropdown extends StatelessWidget {
  const _CategoryFilterDropdown({
    required this.value,
    required this.onSelected,
  });

  final ExpenseCategory? value;
  final ValueChanged<ExpenseCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ExpenseCategory?>(
      tooltip: 'Filter by category',
      offset: const Offset(0, 40),
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(maxHeight: 320, minWidth: 200),
      onSelected: onSelected,
      itemBuilder: (context) => [
        CheckedPopupMenuItem<ExpenseCategory?>(
          value: null,
          checked: value == null,
          child: const Text('All Categories'),
        ),
        const PopupMenuDivider(),
        for (final c in ExpenseCategory.values)
          CheckedPopupMenuItem<ExpenseCategory?>(
            value: c,
            checked: c == value,
            child: Row(
              children: [
                Icon(c.icon, size: 18, color: c.color),
                const SizedBox(width: 10),
                Expanded(child: Text(c.label)),
              ],
            ),
          ),
      ],
      child: _FilterField(label: value?.label ?? 'All Categories'),
    );
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: theme.colorScheme.onSurface,
            ),
          ],
        ),
      ),
    );
  }
}
