import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import '../widgets/period_filter_chips.dart';
import '../widgets/source_cluster_chart.dart';
import '../widgets/top_days_table_card.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    required this.loading,
    required this.onRefresh,
    this.animationKey = 0,
  });

  final bool loading;
  final Future<void> Function() onRefresh;
  final int animationKey;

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

  Future<void> _showManageBudgetsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: CategoryThresholdService.instance,
        builder: (ctx, _) {
          final entries = CategoryThresholdService.instance.entries;
          final compact =
              NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
          return AlertDialog(
            title: const Text('Edit Category Budgets'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (entries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('No budgets yet. Tap Add category below.'),
                      )
                    else
                      ...entries.map((entry) {
                        final spent =
                            CategoryThresholdService.instance.spentFor(entry);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: entry.chartColor,
                            child: Icon(
                              _iconForEntry(entry),
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(entry.name),
                          subtitle: Text(
                            '${compact.format(spent)} / ${compact.format(entry.budget)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () async {
                                  await _showEditThresholdDialog(entry);
                                },
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () async {
                                  await CategoryThresholdService.instance
                                      .removeEntry(entry.id);
                                },
                              ),
                            ],
                          ),
                          onTap: () async {
                            await _showEditThresholdDialog(entry);
                          },
                        );
                      }),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await _showAddThresholdDialog();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add category'),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddThresholdDialog() async {
    _nameController.clear();
    _budgetController.clear();
    ExpenseCategory? linkedCategory = ExpenseCategory.food;
    var selectedColor = CategoryBudgetEntry.defaultColorForIndex(
      CategoryThresholdService.instance.entries.length,
    );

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
                        ? Icon(linkedCategory!.icon, color: selectedColor, size: 20)
                        : Icon(Icons.category_outlined, color: selectedColor),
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
                const SizedBox(height: 12),
                Text(
                  'Chart color',
                  style: Theme.of(ctx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                _BudgetColorPicker(
                  selected: selectedColor,
                  onSelected: (c) => setDialogState(() => selectedColor = c),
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
                  color: selectedColor,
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
    var selectedColor = entry.chartColor;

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
                        ? Icon(linkedCategory!.icon, color: selectedColor, size: 20)
                        : Icon(Icons.category_outlined, color: selectedColor),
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
                const SizedBox(height: 12),
                Text(
                  'Chart color',
                  style: Theme.of(ctx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                _BudgetColorPicker(
                  selected: selectedColor,
                  onSelected: (c) => setDialogState(() => selectedColor = c),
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
                  color: selectedColor,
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
                    onPressed: _showManageBudgetsDialog,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Alert at 80% utilization · edit to add or change categories',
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
                    child: Text('No budgets yet. Tap Edit to add categories.'),
                  ),
                )
              else
                _CategoryBudgetPieCard(
                  key: ValueKey('budget-donut-${widget.animationKey}'),
                  entries: thresholds.entries,
                  spentFor: thresholds.spentFor,
                  iconFor: _iconForEntry,
                  onEdit: _showEditThresholdDialog,
                  onDelete: (entry) => thresholds.removeEntry(entry.id),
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
                    key: ValueKey('source-bars-${widget.animationKey}'),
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
              const SizedBox(height: 16),
              TopDaysDualCard(
                spendRows: topSpendDays,
                incomeRows: topIncomeDays,
                limit: _topDaysLimit,
                onLimitChanged: (n) => setState(() => _topDaysLimit = n),
                spendAccent: StatisticsScreen._debitColor,
                incomeAccent: StatisticsScreen._creditColor,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CategoryBudgetPieCard extends StatefulWidget {
  const _CategoryBudgetPieCard({
    super.key,
    required this.entries,
    required this.spentFor,
    required this.iconFor,
    required this.onEdit,
    required this.onDelete,
  });

  final List<CategoryBudgetEntry> entries;
  final double Function(CategoryBudgetEntry entry) spentFor;
  final IconData Function(CategoryBudgetEntry entry) iconFor;
  final ValueChanged<CategoryBudgetEntry> onEdit;
  final ValueChanged<CategoryBudgetEntry> onDelete;

  @override
  State<_CategoryBudgetPieCard> createState() => _CategoryBudgetPieCardState();
}

class _CategoryBudgetPieCardState extends State<_CategoryBudgetPieCard>
    with SingleTickerProviderStateMixin {
  /// Gap (degrees) between slices — keeps rounded ends from colliding.
  static const _sliceGapDegrees = 5.0;

  /// Approx height per legend row (icon + 2 text lines + padding).
  static const _legendItemHeight = 28.0;
  static const _legendItemGap = 4.0;

  static Color _soften(Color color) =>
      Color.lerp(color, const Color(0xFFFFFFFF), 0.20)!;

  static final _overBudgetAccent = _soften(const Color(0xFFF59E0B));

  late final AnimationController _controller;
  late final Animation<double> _progress;
  ScrollPosition? _scrollPosition;
  bool _wasVisible = false;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachVisibility());
  }

  @override
  void didUpdateWidget(covariant _CategoryBudgetPieCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries.length != widget.entries.length) {
      _controller.reset();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _playMotion();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detachScrollListener();
    WidgetsBinding.instance.addPostFrameCallback((_) => _attachVisibility());
  }

  @override
  void dispose() {
    _detachScrollListener();
    _controller.dispose();
    super.dispose();
  }

  void _attachVisibility() {
    if (!mounted) return;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) {
      _playMotion();
      return;
    }
    if (!identical(_scrollPosition, scrollable.position)) {
      _detachScrollListener();
      _scrollPosition = scrollable.position;
      _scrollPosition!.addListener(_onScroll);
    }
    _onScroll();
  }

  void _detachScrollListener() {
    _scrollPosition?.removeListener(_onScroll);
    _scrollPosition = null;
  }

  bool _isInViewport() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;

    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    final position = _scrollPosition ?? Scrollable.maybeOf(context)?.position;
    if (viewport == null || position == null) return true;

    final revealStart = viewport.getOffsetToReveal(renderObject, 0.0).offset;
    final revealEnd = viewport.getOffsetToReveal(renderObject, 1.0).offset;
    final top = math.min(revealStart, revealEnd);
    final bottom = math.max(revealStart, revealEnd);
    final viewTop = position.pixels;
    final viewBottom = position.pixels + position.viewportDimension;
    final overlap = math.min(bottom, viewBottom) - math.max(top, viewTop);
    return overlap > renderObject.size.height * 0.2;
  }

  void _onScroll() {
    if (!mounted) return;
    final visible = _isInViewport();
    if (visible && !_wasVisible) {
      _playMotion();
    }
    _wasVisible = visible;
  }

  void _playMotion() {
    if (!mounted) return;
    _controller.forward(from: 0);
  }

  double _legendHeight(int count) {
    if (count <= 0) return 0;
    return count * _legendItemHeight +
        math.max(0, count - 1) * _legendItemGap;
  }

  /// Boost tiny slices so every category gets room for a % label.
  /// Returns visual weights (sum ≈ 1) and true percents for labels.
  ({List<double> visual, List<int> truePercents}) _allocateSlices(
    List<double> raw,
  ) {
    final n = raw.length;
    if (n == 0) return (visual: const [], truePercents: const []);
    final sum = raw.fold(0.0, (a, b) => a + b);
    if (sum <= 0) {
      return (
        visual: List<double>.filled(n, 1.0 / n),
        truePercents: List<int>.filled(n, 0),
      );
    }

    final shares = raw.map((v) => v / sum).toList(growable: false);
    final truePercents = shares.map((s) => (s * 100).round()).toList();
    // Keep label readable: ~7% of ring (~25°) before gaps.
    final minShare = math.min(0.07, 0.85 / n);
    final visual = shares.map((s) => math.max(s, minShare)).toList();
    var total = visual.fold(0.0, (a, b) => a + b);

    if (total > 1.0) {
      var excess = total - 1.0;
      final reducible =
          visual.map((v) => math.max(0.0, v - minShare)).toList();
      final redSum = reducible.fold(0.0, (a, b) => a + b);
      if (redSum > 0) {
        for (var i = 0; i < n; i++) {
          visual[i] -= excess * (reducible[i] / redSum);
        }
      }
    } else if (total < 1.0) {
      final leftover = 1.0 - total;
      final flex = [
        for (var i = 0; i < n; i++) math.max(0.0, shares[i] - minShare),
      ];
      final flexSum = flex.fold(0.0, (a, b) => a + b);
      if (flexSum > 0) {
        for (var i = 0; i < n; i++) {
          visual[i] += leftover * (flex[i] / flexSum);
        }
      } else {
        for (var i = 0; i < n; i++) {
          visual[i] += leftover / n;
        }
      }
    }

    return (visual: visual, truePercents: truePercents);
  }

  Future<void> _confirmDelete(CategoryBudgetEntry entry) async {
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
    if (confirmed == true) widget.onDelete(entry);
  }

  Color _sliceColor(CategoryBudgetEntry entry, {required bool over}) =>
      over ? _overBudgetAccent : entry.chartColor;

  int? _hitIndex(
    Offset local,
    Size size,
    List<double> values, {
    required double ringInner,
    required double ringOuter,
  }) {
    final sum = values.fold(0.0, (a, b) => a + b);
    if (sum <= 0) return null;
    final center = Offset(size.width / 2, size.height / 2);
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < ringInner || dist > ringOuter) return null;

    var angle = math.atan2(dy, dx) * 180 / math.pi;
    if (angle < 0) angle += 360;
    var cursor = 270.0;
    for (var i = 0; i < values.length; i++) {
      final sweep = 360 * (values[i] / sum);
      var start = cursor % 360;
      if (start < 0) start += 360;
      final end = (start + sweep) % 360;
      final hit = start <= end
          ? angle >= start && angle < end
          : angle >= start || angle < end;
      if (hit) return i;
      cursor += sweep;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg =
        isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    final spentValues =
        widget.entries.map(widget.spentFor).toList(growable: false);
    final anySpent = spentValues.any((v) => v > 0);
    final rawValues = List<double>.generate(widget.entries.length, (i) {
      if (anySpent) return math.max(spentValues[i], 0);
      return math.max(widget.entries[i].budget, 0);
    });
    final allocated = _allocateSlices(
      rawValues.every((v) => v <= 0)
          ? List<double>.filled(widget.entries.length, 1)
          : rawValues,
    );
    final sliceValues = allocated.visual;
    final truePercents = allocated.truePercents;
    final colors = List<Color>.generate(widget.entries.length, (index) {
      final entry = widget.entries[index];
      final spent = spentValues[index];
      final over = entry.budget > 0 && spent > entry.budget;
      return _sliceColor(entry, over: over);
    });

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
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
          final t = _progress.value.clamp(0.0, 1.0);
          const chartSize = 210.0;
          const ringOuter = 92.0;
          const ringInner = 74.0;

          return LayoutBuilder(
            builder: (context, constraints) {
              final legendWidth = constraints.maxWidth * 0.20;
              final chartWidth = constraints.maxWidth - legendWidth;
              final donutSide = math.min(chartWidth, chartSize);
              final scale = donutSide / chartSize;
              final scaledInner = ringInner * scale;
              final scaledOuter = ringOuter * scale;
              final rowHeight = math.max(
                donutSide,
                _legendHeight(widget.entries.length),
              );
              final trackColor =
                  theme.colorScheme.onSurface.withValues(alpha: 0.12);

              return SizedBox(
                height: rowHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: chartWidth,
                      height: rowHeight,
                      child: Center(
                        child: SizedBox(
                          width: donutSide,
                          height: donutSide,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (details) {
                              final i = _hitIndex(
                                details.localPosition,
                                Size(donutSide, donutSide),
                                sliceValues,
                                ringInner: scaledInner,
                                ringOuter: scaledOuter,
                              );
                              if (i != null) widget.onEdit(widget.entries[i]);
                            },
                            onLongPressStart: (details) {
                              final i = _hitIndex(
                                details.localPosition,
                                Size(donutSide, donutSide),
                                sliceValues,
                                ringInner: scaledInner,
                                ringOuter: scaledOuter,
                              );
                              if (i != null) {
                                _confirmDelete(widget.entries[i]);
                              }
                            },
                            child: CustomPaint(
                              painter: _NeonDonutPainter(
                                values: sliceValues,
                                labelPercents: truePercents,
                                colors: colors,
                                progress: t,
                                ringInner: scaledInner,
                                ringOuter: scaledOuter,
                                startDegree: 270,
                                gapDegrees: _sliceGapDegrees,
                                trackColor: trackColor,
                                labelColor: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: legendWidth,
                      height: rowHeight,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var index = 0;
                              index < widget.entries.length;
                              index++) ...[
                            if (index > 0)
                              const SizedBox(height: _legendItemGap),
                            SizedBox(
                              height: _legendItemHeight,
                              child: InkWell(
                                onTap: () =>
                                    widget.onEdit(widget.entries[index]),
                                onLongPress: () =>
                                    _confirmDelete(widget.entries[index]),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        widget.iconFor(widget.entries[index]),
                                        size: 12,
                                        color: colors[index],
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.entries[index].name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w700,
                                                height: 1.1,
                                              ),
                                            ),
                                            Text(
                                              '${compact.format(spentValues[index])} / ${compact.format(widget.entries[index].budget)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 8,
                                                fontWeight: FontWeight.w600,
                                                height: 1.1,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _NeonDonutPainter extends CustomPainter {
  _NeonDonutPainter({
    required this.values,
    required this.labelPercents,
    required this.colors,
    required this.progress,
    required this.ringInner,
    required this.ringOuter,
    required this.startDegree,
    required this.gapDegrees,
    required this.trackColor,
    required this.labelColor,
  });

  final List<double> values;
  final List<int> labelPercents;
  final List<Color> colors;
  final double progress;
  final double ringInner;
  final double ringOuter;
  final double startDegree;
  final double gapDegrees;
  final Color trackColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sum = values.fold(0.0, (a, b) => a + b);
    if (sum <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final stroke = ringOuter - ringInner;
    final radius = (ringInner + ringOuter) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Soft track ring (same idea as Cash Flow Overview gauge).
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);

    if (progress <= 0) return;

    final count = values.length;
    // Round caps stick out ~stroke/2; keep enough angular gap so they don't overlap.
    final minGapForCaps = (stroke / radius) * (180 / math.pi);
    final gap = count > 1 ? math.max(gapDegrees, minGapForCaps) : 0.0;

    var angle = startDegree;
    final midAngles = <double>[];
    final drawStarts = <double>[];
    final drawSweeps = <double>[];

    for (var i = 0; i < count; i++) {
      final fullSweep = 360 * (values[i] / sum);
      final usable = math.max(0.0, fullSweep - gap);
      final startDeg = angle + gap / 2;
      midAngles.add(startDeg + usable / 2);
      drawStarts.add(startDeg);
      drawSweeps.add(usable);
      angle += fullSweep;
    }

    // Sweep-in graphic like the savings gauge.
    for (var i = 0; i < count; i++) {
      final usable = drawSweeps[i];
      if (usable <= 0) continue;
      final animatedSweep = usable * progress;
      final startRad = drawStarts[i] * math.pi / 180;
      final sweepRad = animatedSweep * math.pi / 180;

      final ring = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startRad, sweepRad, false, ring);
    }

    if (progress < 0.8) return;

    // Always paint % labels — slices are sized so text fits.
    for (var i = 0; i < midAngles.length; i++) {
      final pct = i < labelPercents.length ? labelPercents[i] : 0;
      final rad = midAngles[i] * math.pi / 180;
      final labelPos = Offset(
        center.dx + math.cos(rad) * radius,
        center.dy + math.sin(rad) * radius,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: '$pct%',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: labelColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NeonDonutPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labelPercents != labelPercents ||
      oldDelegate.colors != colors ||
      oldDelegate.progress != progress ||
      oldDelegate.ringInner != ringInner ||
      oldDelegate.ringOuter != ringOuter ||
      oldDelegate.gapDegrees != gapDegrees ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.labelColor != labelColor;
}


class _BudgetColorPicker extends StatelessWidget {
  const _BudgetColorPicker({
    required this.selected,
    required this.onSelected,
  });

  final Color selected;
  final ValueChanged<Color> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final color in CategoryBudgetEntry.selectableColors)
          GestureDetector(
            onTap: () => onSelected(color),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected.toARGB32() == color.toARGB32()
                      ? Theme.of(context).colorScheme.onSurface
                      : Colors.transparent,
                  width: 2.5,
                ),
                boxShadow: [
                  if (selected.toARGB32() == color.toARGB32())
                    BoxShadow(
                      color: color.withValues(alpha: 0.45),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: selected.toARGB32() == color.toARGB32()
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ),
      ],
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
