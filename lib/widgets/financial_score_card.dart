import 'package:flutter/material.dart';

import '../models/period_filter.dart';
import '../services/financial_score.dart';
import 'rupeeradar_score_ring.dart';

class FinancialScoreCard extends StatelessWidget {
  const FinancialScoreCard({
    super.key,
    required this.income,
    required this.spent,
    required this.period,
    this.reference,
  });

  final double income;
  final double spent;
  final PeriodFilter period;
  final DateTime? reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final result = FinancialScore.compute(
      income: income,
      spent: spent,
      period: period,
      reference: reference,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RupeeRadar Score',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Financial Score',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 10),
                for (final item in result.checks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(
                          item.ok
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 18,
                          color: item.ok
                              ? const Color(0xFF5EB761)
                              : const Color(0xFFE53935),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: item.ok
                                  ? theme.colorScheme.onSurface
                                  : const Color(0xFFE53935),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RupeeRadarScoreRing(
            score: result.score,
            size: 96,
            strokeWidth: 8,
          ),
        ],
      ),
    );
  }
}

/// Compact tappable score chip for Statistics / lists.
class FinancialScoreCompactCard extends StatelessWidget {
  const FinancialScoreCompactCard({
    super.key,
    required this.income,
    required this.spent,
    required this.period,
    this.reference,
    this.onTap,
  });

  final double income;
  final double spent;
  final PeriodFilter period;
  final DateTime? reference;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final result = FinancialScore.compute(
      income: income,
      spent: spent,
      period: period,
      reference: reference,
    );

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              RupeeRadarScoreRing(
                score: result.score,
                size: 56,
                strokeWidth: 5,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RupeeRadar Score',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap for detailed analysis',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
