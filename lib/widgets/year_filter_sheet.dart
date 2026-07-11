import 'package:flutter/material.dart';

import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';

/// Bottom sheet listing every calendar year that has transactions.
class YearFilterSheet extends StatelessWidget {
  const YearFilterSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => const YearFilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final theme = Theme.of(context);
    final years = repository.distinctTransactionYears();
    final selectedYear = filters.periodFilter == PeriodFilter.year
        ? filters.selectedYear
        : DateTime.now().year;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Select year',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: years.length,
              itemBuilder: (context, index) {
                final year = years[index];
                final count = repository.transactionCountForYear(year);
                final isSelected =
                    filters.periodFilter == PeriodFilter.year && year == selectedYear;

                return ListTile(
                  leading: Icon(
                    isSelected ? Icons.check_circle : Icons.calendar_today_outlined,
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                  title: Text(
                    '$year',
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    count == 1 ? '1 transaction' : '$count transactions',
                  ),
                  selected: isSelected,
                  onTap: () async {
                    await filters.setYearFilter(year);
                    if (context.mounted) Navigator.pop(context);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
