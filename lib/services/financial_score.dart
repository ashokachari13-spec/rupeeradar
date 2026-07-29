import 'package:flutter/material.dart';

import '../models/expense_category.dart';
import '../models/period_filter.dart';
import 'category_threshold_service.dart';
import 'transaction_repository.dart';

/// Computed RupeeRadar financial-health score for a period.
class FinancialScore {
  const FinancialScore({
    required this.score,
    required this.checks,
  });

  final int score;
  final List<({bool ok, String label})> checks;

  Color get color => scoreColorFor(score);

  static Color scoreColorFor(int score) {
    if (score >= 75) return const Color(0xFF5EB761);
    if (score >= 50) return const Color(0xFFFFA21A);
    return const Color(0xFFE53935);
  }

  static FinancialScore compute({
    required double income,
    required double spent,
    required PeriodFilter period,
    DateTime? reference,
  }) {
    final thresholds = CategoryThresholdService.instance;
    final repo = TransactionRepository.instance;

    final saved = income - spent;
    final savingsRate = income > 0 ? saved / income : 0.0;

    final shoppingSpent = repo.categorySpent(
      category: ExpenseCategory.shopping,
      period: period,
      reference: reference,
    );
    final shoppingBudget = thresholds.entries
        .where((e) => e.linkedCategory == ExpenseCategory.shopping)
        .map((e) => e.budget)
        .fold<double>(0, (a, b) => a + b);
    final billsOk = thresholds.entries
        .where((e) => e.linkedCategory == ExpenseCategory.bills)
        .every((e) {
      if (e.budget <= 0) return true;
      return thresholds.spentFor(e, period: period) <= e.budget;
    });

    final savingsGood = savingsRate >= 0.2;
    final shoppingHigh = shoppingBudget > 0
        ? shoppingSpent >= shoppingBudget * 0.8
        : (income > 0 && shoppingSpent / income >= 0.15);

    var score = 55;
    if (savingsGood) score += 20;
    if (savingsRate >= 0.35) score += 5;
    if (billsOk) score += 15;
    if (!shoppingHigh) score += 10;
    if (savingsRate < 0) score -= 15;
    score = score.clamp(0, 100);

    return FinancialScore(
      score: score,
      checks: [
        (ok: savingsGood, label: 'Savings Good'),
        (ok: billsOk, label: 'Bills On Time'),
        (
          ok: !shoppingHigh,
          label: shoppingHigh ? 'Shopping High' : 'Shopping Controlled',
        ),
      ],
    );
  }
}
