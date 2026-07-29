import 'package:flutter/material.dart';

import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/financial_score_card.dart';

/// Full-screen RupeeRadar score breakdown.
class FinancialScoreDetailScreen extends StatelessWidget {
  const FinancialScoreDetailScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const FinancialScoreDetailScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final theme = Theme.of(context);

    return AnimatedBuilder(
      animation: Listenable.merge([filters, repository]),
      builder: (context, _) {
        final period = filters.periodFilter;
        final reference = filters.periodReference;
        final income =
            repository.totalCredit(period: period, reference: reference);
        final spent =
            repository.totalDebit(period: period, reference: reference);

        return Scaffold(
          appBar: AppBar(
            title: const Text('RupeeRadar Score'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Detailed analysis',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Based on savings rate, bill budgets, and shopping for the '
                'selected period (${_periodLabel(period)}).',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 16),
              FinancialScoreCard(
                income: income,
                spent: spent,
                period: period,
              ),
            ],
          ),
        );
      },
    );
  }

  static String _periodLabel(PeriodFilter period) => switch (period) {
        PeriodFilter.today => 'Today',
        PeriodFilter.week => 'This Week',
        PeriodFilter.month => 'This Month',
        PeriodFilter.quarter => 'This Quarter',
        PeriodFilter.sixMonths => '6 Months',
        PeriodFilter.year => 'This Year',
      };
}
