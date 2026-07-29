import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../l10n/app_strings.dart';
import '../models/expense_category.dart';

class CategoryPieChart extends StatefulWidget {
  const CategoryPieChart({
    super.key,
    required this.categories,
    this.highlightCategory,
  });

  final List<CategoryTotals> categories;
  final ExpenseCategory? highlightCategory;

  @override
  State<CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<CategoryPieChart>
    with SingleTickerProviderStateMixin {
  static const _palette = [
    Color(0xFF5C6BC0),
    Color(0xFF26A69A),
    Color(0xFFEF5350),
    Color(0xFFAB47BC),
    Color(0xFFFF7043),
    Color(0xFF42A5F5),
    Color(0xFF8D6E63),
    Color(0xFFEC407A),
    Color(0xFF7E57C2),
    Color(0xFF66BB6A),
  ];

  late final AnimationController _controller;
  late final Animation<double> _progress;

  Color _colorForIndex(int index) => _palette[index % _palette.length];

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
  void didUpdateWidget(covariant CategoryPieChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameCategories(oldWidget.categories, widget.categories)) {
      _controller.forward(from: 0);
    }
  }

  bool _sameCategories(List<CategoryTotals> a, List<CategoryTotals> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].category != b[i].category || a[i].spent != b[i].spent) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spentCategories =
        widget.categories.where((c) => c.spent > 0).toList();
    if (spentCategories.isEmpty) {
      return SizedBox(
        height: 200,
        child: Center(child: Text(S.current.noCategorySpending)),
      );
    }

    final total = spentCategories.fold(0.0, (s, c) => s + c.spent);
    final currency = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');

    return SizedBox(
      height: 220,
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, _) {
                final t = _progress.value;
                return PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 36 * t.clamp(0.01, 1.0),
                    sections: List.generate(spentCategories.length, (index) {
                      final item = spentCategories[index];
                      final isHighlight =
                          item.category == widget.highlightCategory;
                      final color = _colorForIndex(index);
                      final baseRadius = isHighlight ? 58.0 : 48.0;
                      final animatedValue = item.spent * t;
                      final showLabel = t > 0.85;
                      return PieChartSectionData(
                        value: animatedValue > 0 ? animatedValue : 0.001,
                        color: color,
                        radius: baseRadius * t.clamp(0.01, 1.0),
                        title: showLabel
                            ? '${((item.spent / total) * 100).round()}%'
                            : '',
                        titleStyle: TextStyle(
                          fontSize: isHighlight ? 12 : 10,
                          fontWeight:
                              isHighlight ? FontWeight.bold : FontWeight.w600,
                          color: Colors.white,
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(spentCategories.take(5).length, (index) {
                final item = spentCategories[index];
                final isHighlight = item.category == widget.highlightCategory;
                final color = _colorForIndex(index);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isHighlight
                              ? Border.all(color: Colors.black, width: 1.5)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.category.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isHighlight ? FontWeight.bold : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          currency.format(item.spent),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight:
                                isHighlight ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
