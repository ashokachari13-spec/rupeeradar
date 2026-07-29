import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../l10n/app_strings_scope.dart';
import '../screens/category_transactions_screen.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/period_filter_chips.dart';
import '../widgets/permission_banner.dart';
import '../widgets/spent_received_stacked_bar.dart';
import '../widgets/trend_line_chart.dart';
import '../models/period_filter.dart';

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

  // Softened ~10% vs solid Material orange/green for less harsh contrast.
  static const _debitColor = Color(0xFFFFA21A);
  static const _creditColor = Color(0xFF5EB761);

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
        final spentCategories = repository
            .categoryBreakdown(
              period: period,
              reference: reference,
              typeFilter: TransactionTypeFilter.debit,
            )
            .where((c) => !c.category.isBorrowOrLend && c.debitTotal > 0)
            .toList();
        final receivedCategories = repository
            .categoryBreakdown(
              period: period,
              reference: reference,
              typeFilter: TransactionTypeFilter.credit,
            )
            .where((c) => !c.category.isBorrowOrLend && c.creditTotal > 0)
            .toList();
        final spentTotal =
            repository.totalDebit(period: period, reference: reference);
        final receivedTotal =
            repository.totalCredit(period: period, reference: reference);
        final borrowedTotal =
            repository.totalForCategory(ExpenseCategory.borrow, period: period, reference: reference);
        final lentTotal =
            repository.totalForCategory(ExpenseCategory.lend, period: period, reference: reference);
        final borrowedCount =
            repository.countForCategory(ExpenseCategory.borrow, period: period, reference: reference);
        final lentCount =
            repository.countForCategory(ExpenseCategory.lend, period: period, reference: reference);
        final chartPoints = repository.chartData(
          granularity: PeriodFilterHelper.granularityForPeriod(period),
          period: period,
          reference: reference,
        );

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (!notificationAccessEnabled)
                PermissionBanner(onOpenSettings: onOpenNotificationSettings),
              const PeriodFilterChips(),
              const SizedBox(height: 12),
              SpentReceivedStackedBar(
                key: ValueKey('stacked-$animationKey'),
                spentTotal: spentTotal,
                receivedTotal: receivedTotal,
                spentCategories: spentCategories,
                receivedCategories: receivedCategories,
                spentColor: _debitColor,
                receivedColor: _creditColor,
              ),
              const SizedBox(height: 20),
              _BorrowLendDashboard(
                borrowed: currencyFormat.format(borrowedTotal),
                lent: currencyFormat.format(lentTotal),
                borrowedCount: borrowedCount,
                lentCount: lentCount,
                net: currencyFormat.format(borrowedTotal - lentTotal),
                netValue: borrowedTotal - lentTotal,
                onTapBorrowed: () =>
                    CategoryTransactionsScreen.open(context, ExpenseCategory.borrow),
                onTapLent: () =>
                    CategoryTransactionsScreen.open(context, ExpenseCategory.lend),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.trendLabel(period),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fullscreen',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.fullscreen_rounded),
                      onPressed: () => TrendLineChart.openFullscreen(
                        context,
                        period: period,
                        chartPoints: chartPoints,
                        debitColor: _debitColor,
                        creditColor: _creditColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  clipBehavior: Clip.none,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 8, 8),
                    child: TrendLineChart(
                      key: ValueKey('trend-$animationKey'),
                      period: period,
                      chartPoints: chartPoints,
                      debitColor: _debitColor,
                      creditColor: _creditColor,
                      showFullscreenButton: false,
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
    required this.netValue,
    required this.onTapBorrowed,
    required this.onTapLent,
  });

  final String borrowed;
  final String lent;
  final int borrowedCount;
  final int lentCount;
  final String net;
  final double netValue;
  final VoidCallback onTapBorrowed;
  final VoidCallback onTapLent;

  static const _borrowGreen = Color(0xFF1B7A4E);
  static const _lendPurple = Color(0xFF5B3FA0);
  static const _netRed = Color(0xFFC62828);
  static const _netGreen = Color(0xFF1B7A4E);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : Colors.white;
    final nestedBg = isDark
        ? const Color(0xFF0E1218)
        : const Color(0xFFF3F4F6);
    final divider = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);
    final netColor = netValue < 0
        ? _netRed
        : netValue > 0
            ? _netGreen
            : theme.colorScheme.onSurface;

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
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.06),
              ),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _BorrowLendSide(
                            borrowedStyle: true,
                            accent: _borrowGreen,
                            label: s.borrowed,
                            amount: borrowed,
                            count: borrowedCount,
                            muted: muted,
                            onTap: onTapBorrowed,
                          ),
                        ),
                        SizedBox(
                          width: 28,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              VerticalDivider(width: 1, thickness: 1, color: divider),
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: divider, width: 1.2),
                                ),
                                child: Icon(
                                  Icons.balance,
                                  size: 14,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: _BorrowLendSide(
                            borrowedStyle: false,
                            accent: _lendPurple,
                            label: s.lent,
                            amount: lent,
                            count: lentCount,
                            muted: muted,
                            onTap: onTapLent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: nestedBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.balance,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.borrowLendNet,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          net,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: netColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BorrowLendSide extends StatelessWidget {
  const _BorrowLendSide({
    required this.borrowedStyle,
    required this.accent,
    required this.label,
    required this.amount,
    required this.count,
    required this.muted,
    required this.onTap,
  });

  final bool borrowedStyle;
  final Color accent;
  final String label;
  final String amount;
  final int count;
  final Color muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            _HandCoinIcon(borrowedStyle: borrowedStyle, accent: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    amount,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    '$count txn${count == 1 ? '' : 's'}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HandCoinIcon extends StatelessWidget {
  const _HandCoinIcon({
    required this.borrowedStyle,
    required this.accent,
  });

  final bool borrowedStyle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    // Same soft gold coin for both sides (like Lent in the mock).
    const coinColor = Color(0xFFD4B56A);
    const rupeeColor = Color(0xFF3D3A45);
    final handColor = Color.lerp(accent, onSurface, 0.15)!;

    // Borrow: coin sits clearly above the open hand (no overlap).
    // Lend: tighter stack matching the original mock.
    return SizedBox(
      width: 48,
      height: borrowedStyle ? 62 : 52,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            child: Icon(
              borrowedStyle
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              size: 14,
              color: accent,
            ),
          ),
          Positioned(
            top: borrowedStyle ? 12 : 12,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: coinColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Text(
                '₹',
                style: TextStyle(
                  color: rupeeColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: borrowedStyle ? 2 : -1,
            child: Transform.flip(
              // Borrow is the mirror of Lent (hand facing the other way).
              flipX: borrowedStyle,
              child: Icon(
                Icons.back_hand_rounded,
                size: borrowedStyle ? 24 : 30,
                color: handColor,
              ),
            ),
          ),
        ],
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
    'Adding Investments',
    'Auto-debit tracker',
    'Auto-pay alerts before 24 hours',
    'Active subscriptions',
    'AI implementation for realistic personalised predictions and analysis',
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
