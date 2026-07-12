import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../l10n/app_strings_scope.dart';
import '../screens/category_transactions_screen.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/category_pie_chart.dart';
import '../widgets/period_filter_chips.dart';
import '../widgets/permission_banner.dart';
import '../widgets/source_cluster_chart.dart';
import '../widgets/summary_cards.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.loading,
    required this.animationKey,
    required this.notificationAccessEnabled,
    required this.onRefresh,
    required this.onOpenNotificationSettings,
  });

  final bool loading;
  final int animationKey;
  final bool notificationAccessEnabled;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenNotificationSettings;

  static const _debitColor = Color(0xFFFF9800);
  static const _creditColor = Color(0xFF4CAF50);

  static void showHowItWorksSheet(BuildContext context) {
    _showInfoSheet(
      context,
      title: 'How It Works',
      icon: Icons.info_outline,
      bullets: const [
        'Automatically detects eligible transactions from notifications.',
        'Reduces manual expense entry.',
        'Categorizes transactions automatically.',
        'Uses duplicate detection to improve accuracy.',
        'No bank account connection is required.',
      ],
    );
  }

  static void showPrivacySecuritySheet(BuildContext context) {
    _showInfoSheet(
      context,
      title: 'Privacy & Security',
      icon: Icons.shield_outlined,
      bullets: const [
        'All transaction processing happens locally on your device.',
        'No internet connection is required for transaction detection.',
        'No notification data is sent to external servers.',
        'No bank credentials, passwords, UPI PINs, or OTPs are collected.',
        'The app only processes transaction-related notifications that you permit.',
      ],
      footer:
          'Your data stays on your device. Transaction tracking works through Android notifications and local processing.',
    );
  }

  static void _showInfoSheet(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<String> bullets,
    String? footer,
  }) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.55,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...bullets.map(
                          (text) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '•',
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.35,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    text,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (footer != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            footer,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final s = context.s;
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return AnimatedBuilder(
      animation: Listenable.merge([filters, repository]),
      builder: (context, _) {
        final period = filters.periodFilter;
        final reference = filters.periodReference;
        final categories = repository
            .categoryBreakdown(period: period, reference: reference)
            .where((c) => !c.category.isBorrowOrLend)
            .toList();
        final topCategory = categories.isEmpty || categories.first.spent <= 0
            ? null
            : categories.first.category;
        final sourceBreakdown = repository.sourceBreakdown(period: period, reference: reference);
        final borrowedTotal =
            repository.totalForCategory(ExpenseCategory.borrow, period: period, reference: reference);
        final lentTotal =
            repository.totalForCategory(ExpenseCategory.lend, period: period, reference: reference);
        final borrowedCount =
            repository.countForCategory(ExpenseCategory.borrow, period: period, reference: reference);
        final lentCount =
            repository.countForCategory(ExpenseCategory.lend, period: period, reference: reference);

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (!notificationAccessEnabled)
                PermissionBanner(onOpenSettings: onOpenNotificationSettings),
              const PeriodFilterChips(),
              SummaryCards(
                key: ValueKey('summary-$animationKey'),
                spent: currencyFormat.format(repository.totalDebit(period: period, reference: reference)),
                received: currencyFormat.format(repository.totalCredit(period: period, reference: reference)),
                selectedFilter: filters.typeFilter,
                onFilterChanged: filters.setTypeFilter,
                debitColor: _debitColor,
                creditColor: _creditColor,
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  s.expenseCategories,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              if (topCategory != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    s.highestSpending(topCategory.label),
                    style: TextStyle(
                      color: topCategory.color,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CategoryPieChart(
                      key: ValueKey('pie-$animationKey'),
                      categories: categories,
                      highlightCategory: topCategory,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _BorrowLendDashboard(
                borrowed: currencyFormat.format(borrowedTotal),
                lent: currencyFormat.format(lentTotal),
                borrowedCount: borrowedCount,
                lentCount: lentCount,
                net: currencyFormat.format(borrowedTotal - lentTotal),
                onTapBorrowed: () =>
                    CategoryTransactionsScreen.open(context, ExpenseCategory.borrow),
                onTapLent: () =>
                    CategoryTransactionsScreen.open(context, ExpenseCategory.lend),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  s.byPaymentSource,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SourceClusterChart(
                      key: ValueKey('bars-$animationKey'),
                      sources: sourceBreakdown,
                      debitColor: _debitColor,
                      creditColor: _creditColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(width: 16),
                  _LegendDot(color: _debitColor, label: s.spentLegend),
                  const SizedBox(width: 20),
                  _LegendDot(color: _creditColor, label: s.receivedLegend),
                ],
              ),
              const SizedBox(height: 16),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: _UpcomingFeaturesCard(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BorrowLendDashboard extends StatelessWidget {
  const _BorrowLendDashboard({
    required this.borrowed,
    required this.lent,
    required this.borrowedCount,
    required this.lentCount,
    required this.net,
    required this.onTapBorrowed,
    required this.onTapLent,
  });

  final String borrowed;
  final String lent;
  final int borrowedCount;
  final int lentCount;
  final String net;
  final VoidCallback onTapBorrowed;
  final VoidCallback onTapLent;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.borrowAndLend,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _BorrowLendTile(
                          icon: ExpenseCategory.borrow.icon,
                          color: ExpenseCategory.borrow.color,
                          label: s.borrowed,
                          amount: borrowed,
                          count: borrowedCount,
                          onTap: onTapBorrowed,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BorrowLendTile(
                          icon: ExpenseCategory.lend.icon,
                          color: ExpenseCategory.lend.color,
                          label: s.lent,
                          amount: lent,
                          count: lentCount,
                          onTap: onTapLent,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    children: [
                      Icon(Icons.balance, size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        s.borrowLendNet,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        net,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BorrowLendTile extends StatelessWidget {
  const _BorrowLendTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.amount,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String amount;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: color,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: color.withValues(alpha: 0.7)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                amount,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 1),
              Text(
                '$count txn${count == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _UpcomingFeaturesCard extends StatelessWidget {
  const _UpcomingFeaturesCard();

  static const _features = [
    'Improving SMS detection',
    'Increasing support for multiple payment apps',
    'Auto-debit tracker',
    'Auto-pay alerts before 24 hours',
    'Active subscriptions',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.upcoming_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Coming Soon',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Upcoming features we are working on:',
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 12),
            ..._features.map(
              (feature) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '•',
                      style: TextStyle(
                        fontSize: 14,
                        color: theme.colorScheme.primary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        feature,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
