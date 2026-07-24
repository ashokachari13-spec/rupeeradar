import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../models/expense_category.dart';

class SpentReceivedStackedBar extends StatefulWidget {
  const SpentReceivedStackedBar({
    super.key,
    required this.spentTotal,
    required this.receivedTotal,
    required this.spentCategories,
    required this.receivedCategories,
    this.spentColor = const Color(0xFFFFA21A),
    this.receivedColor = const Color(0xFF5EB761),
    this.maxCategoryRows = 5,
  });

  final double spentTotal;
  final double receivedTotal;
  final List<CategoryTotals> spentCategories;
  final List<CategoryTotals> receivedCategories;
  final Color spentColor;
  final Color receivedColor;
  final int maxCategoryRows;

  @override
  State<SpentReceivedStackedBar> createState() =>
      _SpentReceivedStackedBarState();
}

class _SpentReceivedStackedBarState extends State<SpentReceivedStackedBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fill;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ChartAnimations.arrowDuration,
    );
    _fill = CurvedAnimation(
      parent: _controller,
      curve: ChartAnimations.curve,
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant SpentReceivedStackedBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spentTotal != widget.spentTotal ||
        oldWidget.receivedTotal != widget.receivedTotal) {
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
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');

    final spent = widget.spentTotal;
    final received = widget.receivedTotal;
    final combined = spent + received;
    final spentPct = combined > 0 ? (spent / combined) * 100 : 0.0;
    final receivedPct = combined > 0 ? (received / combined) * 100 : 0.0;

    final spentRows = widget.spentCategories
        .where((c) => c.debitTotal > 0 && !c.category.isBorrowOrLend)
        .take(widget.maxCategoryRows)
        .toList();
    final receivedRows = widget.receivedCategories
        .where((c) => c.creditTotal > 0 && !c.category.isBorrowOrLend)
        .take(widget.maxCategoryRows)
        .toList();

    final cardBg = isDark ? const Color(0xFF151A22) : Colors.white;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final fill = _fill.value;
            final fade = _fade.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _TotalBlock(
                        label: 'Total Spent',
                        amount: currency.format(spent),
                        color: widget.spentColor,
                        icon: Icons.arrow_upward_rounded,
                        alignEnd: false,
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        border: Border.all(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _TotalBlock(
                        label: 'Total Received',
                        amount: currency.format(received),
                        color: widget.receivedColor,
                        icon: Icons.arrow_downward_rounded,
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (combined <= 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'No spent or received data for this period',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  )
                else ...[
                  _StackedBar(
                    progress: fill,
                    spentShare: spentPct / 100,
                    receivedShare: receivedPct / 100,
                    spentLabel: '${spentPct.round()}%',
                    receivedLabel: '${receivedPct.round()}%',
                    spentColor: widget.spentColor,
                    receivedColor: widget.receivedColor,
                    labelOpacity: fade,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('0%', style: TextStyle(fontSize: 10, color: muted)),
                      const Spacer(),
                      Text('50%', style: TextStyle(fontSize: 10, color: muted)),
                      const Spacer(),
                      Text('100%', style: TextStyle(fontSize: 10, color: muted)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: fade,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _CategoryColumn(
                              title: 'Spent',
                              titleColor: widget.spentColor,
                              rows: spentRows
                                  .map(
                                    (c) => _CategoryRowData(
                                      label: c.category.label,
                                      color: c.category.color,
                                      amount: compact.format(c.debitTotal),
                                      percent: spent > 0
                                          ? ((c.debitTotal / spent) * 100)
                                              .round()
                                          : 0,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          VerticalDivider(
                            width: 20,
                            thickness: 1,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.12),
                          ),
                          Expanded(
                            child: _CategoryColumn(
                              title: 'Received',
                              titleColor: widget.receivedColor,
                              rows: receivedRows
                                  .map(
                                    (c) => _CategoryRowData(
                                      label: c.category.label,
                                      color: c.category.color,
                                      amount: compact.format(c.creditTotal),
                                      percent: received > 0
                                          ? ((c.creditTotal / received) * 100)
                                              .round()
                                          : 0,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TotalBlock extends StatelessWidget {
  const _TotalBlock({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    required this.alignEnd,
  });

  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final align = alignEnd ? TextAlign.right : TextAlign.left;
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment:
              alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                textAlign: align,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          amount,
          textAlign: align,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _StackedBar extends StatelessWidget {
  const _StackedBar({
    required this.progress,
    required this.spentShare,
    required this.receivedShare,
    required this.spentLabel,
    required this.receivedLabel,
    required this.spentColor,
    required this.receivedColor,
    required this.labelOpacity,
  });

  final double progress;
  final double spentShare;
  final double receivedShare;
  final String spentLabel;
  final String receivedLabel;
  final Color spentColor;
  final Color receivedColor;
  final double labelOpacity;

  static const _height = 27.0; // 34 * 0.8 ≈ 20% thinner

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.06);

    final spent = spentShare.clamp(0.0, 1.0);
    final received = receivedShare.clamp(0.0, 1.0);
    final spentFlex = (spent * 1000).round().clamp(0, 1000);
    final receivedFlex = (received * 1000).round().clamp(0, 1000);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: track,
        child: SizedBox(
          height: _height,
          width: double.infinity,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              child: Row(
                children: [
                  if (spentFlex > 0)
                    Expanded(
                      flex: spentFlex,
                      child: ColoredBox(
                        color: spentColor,
                        child: Center(
                          child: Opacity(
                            opacity: labelOpacity,
                            child: spent >= 0.12
                                ? Text(
                                    spentLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  if (receivedFlex > 0)
                    Expanded(
                      flex: receivedFlex,
                      child: ColoredBox(
                        color: receivedColor,
                        child: Center(
                          child: Opacity(
                            opacity: labelOpacity,
                            child: received >= 0.12
                                ? Text(
                                    receivedLabel,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryRowData {
  const _CategoryRowData({
    required this.label,
    required this.color,
    required this.amount,
    required this.percent,
  });

  final String label;
  final Color color;
  final String amount;
  final int percent;
}

class _CategoryColumn extends StatelessWidget {
  const _CategoryColumn({
    required this.title,
    required this.titleColor,
    required this.rows,
  });

  final String title;
  final Color titleColor;
  final List<_CategoryRowData> rows;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: titleColor,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Text(
            '—',
            style: TextStyle(color: muted, fontSize: 12),
          )
        else
          ...rows.map(
            (row) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: row.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${row.amount} (${row.percent}%)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
