import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/category_budget_entry.dart';
import '../models/expense_category.dart';
import '../models/period_filter.dart';
import '../services/category_threshold_service.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../l10n/app_strings.dart';
import '../services/locale_service.dart';
import '../widgets/period_filter_chips.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    required this.loading,
    required this.onRefresh,
  });

  final bool loading;
  final Future<void> Function() onRefresh;

  static const _debitColor = Color(0xFFFF9800);
  static const _creditColor = Color(0xFF4CAF50);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();

  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_onLocaleChanged);
    _nameController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _showAddThresholdDialog() async {
    _nameController.clear();
    _budgetController.clear();
    ExpenseCategory? linkedCategory = ExpenseCategory.food;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Category Budget'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select category',
                  style: Theme.of(ctx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ExpenseCategory.values
                      .where((c) =>
                          c != ExpenseCategory.salary &&
                          c != ExpenseCategory.other &&
                          !c.isBorrowOrLend)
                      .map((cat) {
                    final selected = linkedCategory == cat;
                    return FilterChip(
                      avatar: Icon(cat.icon, size: 16, color: cat.color),
                      label: Text(cat.label, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      onSelected: (_) => setDialogState(() {
                        linkedCategory = cat;
                        _nameController.text = cat.label;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Category name',
                    hintText: 'e.g. Food, Shopping',
                    border: const OutlineInputBorder(),
                    prefixIcon: linkedCategory != null
                        ? Icon(linkedCategory!.icon, color: linkedCategory!.color, size: 20)
                        : const Icon(Icons.category_outlined),
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _budgetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Monthly budget (₹)',
                    border: OutlineInputBorder(),
                    prefixText: '₹ ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = _nameController.text.trim();
                final budget = double.tryParse(_budgetController.text.trim());
                if (name.isEmpty || budget == null || budget <= 0) return;
                await CategoryThresholdService.instance.addEntry(
                  name: name,
                  budget: budget,
                  linkedCategory: linkedCategory,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditThresholdDialog(CategoryBudgetEntry entry) async {
    _nameController.text = entry.name;
    _budgetController.text = entry.budget.toStringAsFixed(
      entry.budget == entry.budget.roundToDouble() ? 0 : 2,
    );
    ExpenseCategory? linkedCategory = entry.linkedCategory;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Category Budget'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (linkedCategory == null) ...[
                  Text(
                    'Select category',
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ExpenseCategory.values
                        .where((c) =>
                            c != ExpenseCategory.salary &&
                            c != ExpenseCategory.other &&
                            !c.isBorrowOrLend)
                        .map((cat) {
                      final selected = linkedCategory == cat;
                      return FilterChip(
                        avatar: Icon(cat.icon, size: 16, color: cat.color),
                        label: Text(cat.label, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setDialogState(() {
                          linkedCategory = cat;
                          _nameController.text = cat.label;
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Category name',
                    border: const OutlineInputBorder(),
                    prefixIcon: linkedCategory != null
                        ? Icon(linkedCategory!.icon, color: linkedCategory!.color, size: 20)
                        : const Icon(Icons.category_outlined),
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _budgetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Monthly budget (₹)',
                    border: OutlineInputBorder(),
                    prefixText: '₹ ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = _nameController.text.trim();
                final budget = double.tryParse(_budgetController.text.trim());
                if (name.isEmpty || budget == null || budget <= 0) return;
                await CategoryThresholdService.instance.updateEntry(
                  entry.id,
                  name: name,
                  budget: budget,
                  linkedCategory: linkedCategory,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForEntry(CategoryBudgetEntry entry) {
    if (entry.linkedCategory != null) return entry.linkedCategory!.icon;
    final name = entry.name.toLowerCase();
    for (final cat in ExpenseCategory.values) {
      if (cat.label.toLowerCase() == name) return cat.icon;
    }
    return Icons.category;
  }

  Color _colorForEntry(CategoryBudgetEntry entry) {
    if (entry.linkedCategory != null) return entry.linkedCategory!.color;
    final name = entry.name.toLowerCase();
    for (final cat in ExpenseCategory.values) {
      if (cat.label.toLowerCase() == name) return cat.color;
    }
    return Colors.grey;
  }

  bool _shouldShowTrendLabel(PeriodFilter period, int index, int totalPoints) {
    if (totalPoints <= 0) return false;

    final day = index + 1;
    final lastDay = totalPoints;

    if (period == PeriodFilter.month) {
      if (day == 1 || day == lastDay) return true;
      return (day - 1) % 3 == 0;
    }

    if (period == PeriodFilter.quarter) {
      if (day == 1 || day == lastDay) return true;
      return index % 10 == 0;
    }

    if (period == PeriodFilter.today) {
      if (index == lastDay - 1) return true;
      return index % 2 == 0;
    }

    return true;
  }

  Widget _buildTrendLineChart({
    required BuildContext context,
    required PeriodFilter period,
    required List<ChartPoint> chartPoints,
    required double maxY,
    required NumberFormat compact,
  }) {
    if (chartPoints.isEmpty) {
      return Center(child: Text(S.current.noDataPeriod));
    }

    final totalPoints = chartPoints.length;
    final viewportWidth = MediaQuery.sizeOf(context).width - 72;
    final chartWidth = viewportWidth;
    const chartHeight = 280.0;

    final chart = SizedBox(
      width: chartWidth,
      height: chartHeight,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (chartPoints.length - 1).toDouble(),
          minY: 0,
          maxY: maxY * 1.2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY > 0 ? maxY / 4 : 25,
          ),
          titlesData: FlTitlesData(
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 52,
                getTitlesWidget: (value, meta) {
                  if (value < 0 || value > maxY * 1.2) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      compact.format(value),
                      style: const TextStyle(fontSize: 9),
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= chartPoints.length) {
                    return const SizedBox.shrink();
                  }
                  if (!_shouldShowTrendLabel(period, index, totalPoints)) {
                    return const SizedBox.shrink();
                  }
                  return SizedBox(
                    width: period == PeriodFilter.month ? 22 : 36,
                    child: Text(
                      chartPoints[index].label,
                      style: const TextStyle(fontSize: 9),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: chartPoints.map((e) => FlSpot(e.index, e.debitTotal)).toList(),
              isCurved: false,
              color: StatisticsScreen._debitColor,
              barWidth: 2,
              dotData: const FlDotData(show: false),
            ),
            LineChartBarData(
              spots: chartPoints.map((e) => FlSpot(e.index, e.creditTotal)).toList(),
              isCurved: false,
              color: StatisticsScreen._creditColor,
              barWidth: 2,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      height: chartHeight,
      width: chartWidth,
      child: chart,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final thresholds = CategoryThresholdService.instance;
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');

    return AnimatedBuilder(
      animation: Listenable.merge([filters, repository, thresholds]),
      builder: (context, _) {
        final s = S.current;
        final period = filters.periodFilter;
        final reference = filters.periodReference;
        final chartPoints = repository.chartData(
          granularity: PeriodFilterHelper.granularityForPeriod(period),
          period: period,
          reference: reference,
        );
        final weekCompare = repository.comparisonForPeriod(PeriodFilter.week);
        final monthCompare = repository.comparisonForPeriod(PeriodFilter.month);
        final recurring = repository.recurringPatterns(period: period, reference: reference);

        final maxDebit = chartPoints.map((e) => e.debitTotal).fold(0.0, (a, b) => a > b ? a : b);
        final maxCredit = chartPoints.map((e) => e.creditTotal).fold(0.0, (a, b) => a > b ? a : b);
        final maxY = [maxDebit, maxCredit, 100.0].reduce((a, b) => a > b ? a : b);

        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                s.navStatistics,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const PeriodFilterChips(),
              _ComparisonCard(
                title: 'Week over Week',
                current: weekCompare.currentSpent,
                previous: weekCompare.previousSpent,
                changePercent: weekCompare.spentChangePercent,
                hasPreviousData: weekCompare.hasPreviousData,
                noPreviousMessage:
                    'There is no previous week transaction to compare. This will be tracked from now.',
                color: StatisticsScreen._debitColor,
                currency: currency,
              ),
              const SizedBox(height: 8),
              _ComparisonCard(
                title: 'Month over Month',
                current: monthCompare.currentSpent,
                previous: monthCompare.previousSpent,
                changePercent: monthCompare.spentChangePercent,
                hasPreviousData: monthCompare.hasPreviousData,
                noPreviousMessage:
                    'There is no previous month transaction to compare. This will be tracked from now.',
                color: StatisticsScreen._debitColor,
                currency: currency,
              ),
              const SizedBox(height: 16),
              Text(
                'Auto-debits & Recurring',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (recurring.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No recurring patterns detected yet'),
                  ),
                )
              else
                ...recurring.take(8).map(
                      (item) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            item.isAutoDebit ? Icons.autorenew : Icons.repeat,
                            color: item.category.color,
                          ),
                          title: Text(item.merchant, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${item.occurrences} payments · ${item.category.label}'
                            '${item.isAutoDebit ? ' · Auto-debit' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            currency.format(item.avgAmount),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: 16),
              Text(
                s.trendLabel(period),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                clipBehavior: Clip.none,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 8, 8),
                  child: _buildTrendLineChart(
                    context: context,
                    period: period,
                    chartPoints: chartPoints,
                    maxY: maxY,
                    compact: compact,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.categoryBudgetThresholds,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _showAddThresholdDialog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Alert at 80% utilization · add your own categories',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              if (thresholds.entries.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No budgets added yet. Tap Add to create one.'),
                  ),
                )
              else
                ...thresholds.entries.map((entry) {
                  final spent = thresholds.spentFor(entry);
                  final utilization = entry.budget > 0 ? spent / entry.budget : 0.0;
                  final isHigh = utilization >= CategoryThresholdService.alertRatio;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: isHigh ? Colors.red.withValues(alpha: 0.08) : null,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: _colorForEntry(entry).withValues(alpha: 0.15),
                                child: Icon(
                                  _iconForEntry(entry),
                                  size: 18,
                                  color: _colorForEntry(entry),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  entry.name,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text('${(utilization * 100).round()}%'),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                tooltip: 'Edit budget',
                                onPressed: () => _showEditThresholdDialog(entry),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () => thresholds.removeEntry(entry.id),
                              ),
                            ],
                          ),
                          if (entry.linkedCategory != null)
                            Text(
                              'Linked: ${entry.linkedCategory!.label}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: entry.budget > 0 ? utilization.clamp(0, 1) : 0,
                            color: isHigh ? Colors.red : StatisticsScreen._debitColor,
                            backgroundColor: Colors.grey.withValues(alpha: 0.15),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Spent: ${currency.format(spent)} / ${currency.format(entry.budget)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.title,
    required this.current,
    required this.previous,
    required this.changePercent,
    required this.hasPreviousData,
    required this.noPreviousMessage,
    required this.color,
    required this.currency,
  });

  final String title;
  final double current;
  final double previous;
  final double changePercent;
  final bool hasPreviousData;
  final String noPreviousMessage;
  final Color color;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final up = changePercent >= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    currency.format(current),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
                  ),
                  if (!hasPreviousData)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        noPreviousMessage,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    )
                  else ...[
                    Text(
                      'Prev: ${currency.format(previous)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (hasPreviousData) ...[
              Icon(up ? Icons.trending_up : Icons.trending_down, color: up ? Colors.red : Colors.green),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  '${changePercent.abs().toStringAsFixed(1)}%',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, color: up ? Colors.red : Colors.green),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
