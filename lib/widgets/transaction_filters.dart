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
                child: _FilterChip(
                  label: _typeLabel(filters.typeFilter),
                  onTap: () => _pickType(context, filters),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FilterChip(
                  label: filters.sourceFilter?.label ?? 'All Sources',
                  onTap: () => _pickSource(context, filters),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FilterChip(
                  label: filters.categoryFilter?.label ?? 'All Categories',
                  onTap: () => _pickCategory(context, filters),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _typeLabel(TransactionTypeFilter filter) => switch (filter) {
        TransactionTypeFilter.all => 'All Types',
        TransactionTypeFilter.debit => 'Spent Only',
        TransactionTypeFilter.credit => 'Received Only',
      };

  Future<void> _pickType(BuildContext context, FilterPreferencesService filters) async {
    final picked = await showModalBottomSheet<TransactionTypeFilter>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: TransactionTypeFilter.values
              .map(
                (f) => ListTile(
                  title: Text(_typeLabel(f)),
                  onTap: () => Navigator.pop(ctx, f),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (picked != null) await filters.setTypeFilter(picked);
  }

  Future<void> _pickSource(BuildContext context, FilterPreferencesService filters) async {
    final picked = await showModalBottomSheet<PaymentSource?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('All Sources'),
              onTap: () => Navigator.pop(ctx, null),
            ),
            ...PaymentSource.values.map(
              (s) => ListTile(
                leading: Icon(s.icon, color: s.color),
                title: Text(s.label),
                onTap: () => Navigator.pop(ctx, s),
              ),
            ),
          ],
        ),
      ),
    );
    await filters.setSourceFilter(picked);
  }

  Future<void> _pickCategory(BuildContext context, FilterPreferencesService filters) async {
    final picked = await showModalBottomSheet<ExpenseCategory?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('All Categories'),
              onTap: () => Navigator.pop(ctx, null),
            ),
            ...ExpenseCategory.values.map(
              (c) => ListTile(
                leading: Icon(c.icon, color: c.color),
                title: Text(c.label),
                onTap: () => Navigator.pop(ctx, c),
              ),
            ),
          ],
        ),
      ),
    );
    await filters.setCategoryFilter(picked);
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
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
              Icon(Icons.arrow_drop_down, size: 18, color: theme.colorScheme.onSurface),
            ],
          ),
        ),
      ),
    );
  }
}
