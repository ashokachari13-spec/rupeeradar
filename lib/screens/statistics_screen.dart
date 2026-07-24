import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../models/category_budget_entry.dart';
import '../models/expense_category.dart';
import '../models/period_filter.dart';
import '../services/category_threshold_service.dart';
import '../services/filter_preferences_service.dart';
import '../services/transaction_repository.dart';
import '../l10n/app_strings.dart';
import '../services/locale_service.dart';
import '../widgets/cash_flow_overview_card.dart';
import '../widgets/financial_score_card.dart';
import '../widgets/period_filter_chips.dart';
import '../widgets/source_cluster_chart.dart';
import '../widgets/top_days_table_card.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    required this.loading,
    required this.onRefresh,
  });

  final bool loading;
  final Future<void> Function() onRefresh;

  static const _debitColor = Color(0xFFFFA21A);
  static const _creditColor = Color(0xFF5EB761);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _nameController = TextEditingController();
  final _budgetController = TextEditingController();
  int _topDaysLimit = 3;
  PeriodFilter _comparePeriod = PeriodFilter.week;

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

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final filters = FilterPreferencesService.instance;
    final repository = TransactionRepository.instance;
    final thresholds = CategoryThresholdService.instance;
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return AnimatedBuilder(
      animation: Listenable.merge([filters, repository, thresholds]),
      builder: (context, _) {
        final s = S.current;
        final period = filters.periodFilter;
        final reference = filters.periodReference;
        final compare = repository.comparisonForPeriod(_comparePeriod);
        final recurring = repository.recurringPatterns(period: period, reference: reference);
        final sourceBreakdown =
            repository.sourceBreakdown(period: period, reference: reference);
        final income =
            repository.totalCredit(period: period, reference: reference);
        final spent =
            repository.totalDebit(period: period, reference: reference);
        final topSpendDays = repository.topDaysByAmount(
          typeFilter: TransactionTypeFilter.debit,
          period: period,
          reference: reference,
          limit: 10,
        );
        final topIncomeDays = repository.topDaysByAmount(
          typeFilter: TransactionTypeFilter.credit,
          period: period,
          reference: reference,
          limit: 10,
        );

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
              const SizedBox(height: 8),
              CashFlowOverviewCard(
                income: income,
                spent: spent,
                incomeColor: StatisticsScreen._creditColor,
                spentColor: StatisticsScreen._debitColor,
              ),
              const SizedBox(height: 12),
              FinancialScoreCard(
                income: income,
                spent: spent,
                period: period,
              ),
              const SizedBox(height: 12),
              TopDaysDualCard(
                spendRows: topSpendDays,
                incomeRows: topIncomeDays,
                limit: _topDaysLimit,
                onLimitChanged: (n) => setState(() => _topDaysLimit = n),
                spendAccent: StatisticsScreen._debitColor,
                incomeAccent: StatisticsScreen._creditColor,
              ),
              const SizedBox(height: 12),
              _ComparisonCard(
                period: _comparePeriod,
                onPeriodChanged: (p) => setState(() => _comparePeriod = p),
                current: compare.currentSpent,
                previous: compare.previousSpent,
                changePercent: compare.spentChangePercent,
                hasPreviousData: compare.hasPreviousData,
                color: StatisticsScreen._debitColor,
                currency: currency,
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
                _CategoryBudgetCircularList(
                  entries: thresholds.entries,
                  spentFor: thresholds.spentFor,
                  currency: currency,
                  iconFor: _iconForEntry,
                  colorFor: _colorForEntry,
                  onEdit: _showEditThresholdDialog,
                  onDelete: (entry) => thresholds.removeEntry(entry.id),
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
                s.byPaymentSource,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SourceClusterChart(
                    sources: sourceBreakdown,
                    debitColor: StatisticsScreen._debitColor,
                    creditColor: StatisticsScreen._creditColor,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _LegendDot(
                    color: StatisticsScreen._debitColor,
                    label: s.spentLegend,
                  ),
                  const SizedBox(width: 20),
                  _LegendDot(
                    color: StatisticsScreen._creditColor,
                    label: s.receivedLegend,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryBudgetCircularList extends StatelessWidget {
  const _CategoryBudgetCircularList({
    required this.entries,
    required this.spentFor,
    required this.currency,
    required this.iconFor,
    required this.colorFor,
    required this.onEdit,
    required this.onDelete,
  });

  final List<CategoryBudgetEntry> entries;
  final double Function(CategoryBudgetEntry entry) spentFor;
  final NumberFormat currency;
  final IconData Function(CategoryBudgetEntry entry) iconFor;
  final Color Function(CategoryBudgetEntry entry) colorFor;
  final ValueChanged<CategoryBudgetEntry> onEdit;
  final ValueChanged<CategoryBudgetEntry> onDelete;

  Future<void> _confirmDelete(
    BuildContext context,
    CategoryBudgetEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete budget?'),
        content: Text('Remove “${entry.name}” budget threshold?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) onDelete(entry);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: i + 2 < entries.length ? 6 : 0),
              child: Row(
                children: [
                  Expanded(
                    child: _CategoryBudgetTile(
                      entry: entries[i],
                      spent: spentFor(entries[i]),
                      currency: currency,
                      icon: iconFor(entries[i]),
                      color: colorFor(entries[i]),
                      onEdit: () => onEdit(entries[i]),
                      onDelete: () => _confirmDelete(context, entries[i]),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: i + 1 < entries.length
                        ? _CategoryBudgetTile(
                            entry: entries[i + 1],
                            spent: spentFor(entries[i + 1]),
                            currency: currency,
                            icon: iconFor(entries[i + 1]),
                            color: colorFor(entries[i + 1]),
                            onEdit: () => onEdit(entries[i + 1]),
                            onDelete: () =>
                                _confirmDelete(context, entries[i + 1]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryBudgetTile extends StatelessWidget {
  const _CategoryBudgetTile({
    required this.entry,
    required this.spent,
    required this.currency,
    required this.icon,
    required this.color,
    required this.onEdit,
    required this.onDelete,
  });

  final CategoryBudgetEntry entry;
  final double spent;
  final NumberFormat currency;
  final IconData icon;
  final Color color;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  static const _overBudgetRed = Color(0xFFE53935);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final utilization = entry.budget > 0 ? spent / entry.budget : 0.0;
    final percent = (utilization * 100).round();
    final isOver = utilization > 1;
    final ringColor = isOver ? _overBudgetRed : color;
    final progress = entry.budget > 0 ? utilization.clamp(0.0, 1.0) : 0.0;
    final compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');

    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.black.withValues(alpha: 0.03),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onEdit,
        onLongPress: onDelete,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            children: [
              _IconProgressRing(
                progress: progress,
                color: ringColor,
                icon: icon,
                overBudget: isOver,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${compact.format(spent)} / ${compact.format(entry.budget)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                    Text(
                      '$percent%',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: ringColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconProgressRing extends StatefulWidget {
  const _IconProgressRing({
    required this.progress,
    required this.color,
    required this.icon,
    required this.overBudget,
  });

  final double progress;
  final Color color;
  final IconData icon;
  final bool overBudget;

  @override
  State<_IconProgressRing> createState() => _IconProgressRingState();
}

class _IconProgressRingState extends State<_IconProgressRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ChartAnimations.duration,
    );
    _anim = CurvedAnimation(
      parent: _controller,
      curve: ChartAnimations.curve,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant _IconProgressRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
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
    final track = Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.10);

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value;
        final ringProgress = widget.overBudget ? 1.0 : widget.progress * t;
        return SizedBox(
          width: 40,
          height: 40,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(40, 40),
                painter: _TinyRingPainter(
                  progress: ringProgress,
                  color: widget.color,
                  trackColor: track,
                  strokeWidth: widget.overBudget ? 3.5 : 3,
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(widget.icon, size: 14, color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TinyRingPainter extends CustomPainter {
  _TinyRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TinyRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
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

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.period,
    required this.onPeriodChanged,
    required this.current,
    required this.previous,
    required this.changePercent,
    required this.hasPreviousData,
    required this.color,
    required this.currency,
  });

  static const _options = <PeriodFilter>[
    PeriodFilter.week,
    PeriodFilter.month,
    PeriodFilter.quarter,
    PeriodFilter.year,
  ];

  final PeriodFilter period;
  final ValueChanged<PeriodFilter> onPeriodChanged;
  final double current;
  final double previous;
  final double changePercent;
  final bool hasPreviousData;
  final Color color;
  final NumberFormat currency;

  String get _label => switch (period) {
        PeriodFilter.week => 'Week over Week',
        PeriodFilter.month => 'Month over Month',
        PeriodFilter.quarter => 'Quarter over Quarter',
        PeriodFilter.year => 'Year over Year',
        _ => 'Comparison',
      };

  String get _noPreviousMessage => switch (period) {
        PeriodFilter.week => 'No previous week to compare yet.',
        PeriodFilter.month => 'No previous month to compare yet.',
        PeriodFilter.quarter => 'No previous quarter to compare yet.',
        PeriodFilter.year => 'No previous year to compare yet.',
        _ => 'No previous period to compare yet.',
      };

  String _optionLabel(PeriodFilter p) => switch (p) {
        PeriodFilter.week => 'Week over Week',
        PeriodFilter.month => 'Month over Month',
        PeriodFilter.quarter => 'Quarter over Quarter',
        PeriodFilter.year => 'Year over Year',
        _ => p.name,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final up = changePercent >= 0;
    final divider = theme.colorScheme.onSurface.withValues(alpha: 0.12);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: divider),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<PeriodFilter>(
                      value: period,
                      isDense: true,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      items: [
                        for (final p in _options)
                          DropdownMenuItem(
                            value: p,
                            child: Text(_optionLabel(p)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) onPeriodChanged(v);
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              currency.format(current),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 6),
            if (!hasPreviousData)
              Text(
                _noPreviousMessage,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Prev: ${currency.format(previous)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  Icon(
                    up ? Icons.trending_up : Icons.trending_down,
                    size: 18,
                    color: up ? Colors.red : Colors.green,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${changePercent.abs().toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: up ? Colors.red : Colors.green,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
