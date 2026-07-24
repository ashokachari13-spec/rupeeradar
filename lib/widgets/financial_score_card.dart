import 'package:flutter/material.dart';

import '../constants/chart_animations.dart';
import '../models/expense_category.dart';
import '../models/period_filter.dart';
import '../services/category_threshold_service.dart';
import '../services/transaction_repository.dart';

class FinancialScoreCard extends StatefulWidget {
  const FinancialScoreCard({
    super.key,
    required this.income,
    required this.spent,
    required this.period,
  });

  final double income;
  final double spent;
  final PeriodFilter period;

  @override
  State<FinancialScoreCard> createState() => _FinancialScoreCardState();
}

class _FinancialScoreCardState extends State<FinancialScoreCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ChartAnimations.duration,
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: ChartAnimations.curve,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant FinancialScoreCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.income != widget.income ||
        oldWidget.spent != widget.spent ||
        oldWidget.period != widget.period) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final thresholds = CategoryThresholdService.instance;
    final repo = TransactionRepository.instance;

    final saved = widget.income - widget.spent;
    final savingsRate = widget.income > 0 ? saved / widget.income : 0.0;

    final shoppingSpent = repo.categorySpent(
      category: ExpenseCategory.shopping,
      period: widget.period,
    );
    final shoppingBudget = thresholds.entries
        .where((e) => e.linkedCategory == ExpenseCategory.shopping)
        .map((e) => e.budget)
        .fold<double>(0, (a, b) => a + b);
    final billsOk = thresholds.entries
        .where((e) => e.linkedCategory == ExpenseCategory.bills)
        .every((e) {
      if (e.budget <= 0) return true;
      return thresholds.spentFor(e, period: widget.period) <= e.budget;
    });

    final savingsGood = savingsRate >= 0.2;
    final shoppingHigh = shoppingBudget > 0
        ? shoppingSpent >= shoppingBudget * 0.8
        : (widget.income > 0 && shoppingSpent / widget.income >= 0.15);

    var score = 55;
    if (savingsGood) score += 20;
    if (savingsRate >= 0.35) score += 5;
    if (billsOk) score += 15;
    if (!shoppingHigh) score += 10;
    if (savingsRate < 0) score -= 15;
    score = score.clamp(0, 100);

    final checks = <({bool ok, String label})>[
      (ok: savingsGood, label: 'Savings Good'),
      (ok: billsOk, label: 'Bills On Time'),
      (
        ok: !shoppingHigh,
        label: shoppingHigh ? 'Shopping High' : 'Shopping Controlled',
      ),
    ];

    final scoreColor = score >= 75
        ? const Color(0xFF5EB761)
        : score >= 50
            ? const Color(0xFFFFA21A)
            : const Color(0xFFE53935);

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
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          final t = _progress.value;
          return Row(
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
                    for (final item in checks)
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
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: CircularProgressIndicator(
                        value: (score / 100) * t,
                        strokeWidth: 8,
                        backgroundColor:
                            theme.colorScheme.onSurface.withValues(alpha: 0.1),
                        color: scoreColor,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$score',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: scoreColor,
                            height: 1,
                          ),
                        ),
                        Text(
                          '/100',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
