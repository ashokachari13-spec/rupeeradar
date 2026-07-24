import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../l10n/app_strings.dart';
import '../models/payment_source.dart';

/// Clustered **row** (horizontal) bar chart for payment sources.
class SourceClusterChart extends StatefulWidget {
  const SourceClusterChart({
    super.key,
    required this.sources,
    this.debitColor = const Color(0xFFFFA21A),
    this.creditColor = const Color(0xFF5EB761),
    this.visibleSourceCount = 8,
  });

  final List<SourceTotals> sources;
  final Color debitColor;
  final Color creditColor;
  final int visibleSourceCount;

  @override
  State<SourceClusterChart> createState() => _SourceClusterChartState();
}

class _SourceClusterChartState extends State<SourceClusterChart>
    with SingleTickerProviderStateMixin {
  static const _labelWidth = 78.0;
  static const _rowHeight = 44.0;
  static const _barThickness = 10.0;
  static const _barGap = 3.0;
  static const _bottomAxisHeight = 28.0;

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
  void didUpdateWidget(covariant SourceClusterChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameSources(oldWidget.sources, widget.sources)) {
      _controller.forward(from: 0);
    }
  }

  bool _sameSources(List<SourceTotals> a, List<SourceTotals> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].source != b[i].source ||
          a[i].debitTotal != b[i].debitTotal ||
          a[i].creditTotal != b[i].creditTotal) {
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

  ({double maxX, double interval}) _xAxisScale(double maxValue) {
    if (maxValue <= 0) {
      return (maxX: 100.0, interval: 25.0);
    }
    final padded = maxValue * 1.25;
    final rough = padded / 4;
    final magnitude =
        math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
    final residual = rough / magnitude;
    final niceResidual = residual <= 1
        ? 1.0
        : residual <= 2
            ? 2.0
            : residual <= 5
                ? 5.0
                : 10.0;
    final interval = niceResidual * magnitude;
    final maxX = (padded / interval).ceil() * interval;
    return (maxX: maxX, interval: interval);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sources.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(child: Text(S.current.noSourceData)),
      );
    }

    final sources = widget.sources.toList();
    final maxValue = sources
        .map((s) => [s.debitTotal, s.creditTotal])
        .expand((e) => e)
        .fold(0.0, (a, b) => a > b ? a : b);
    final scale = _xAxisScale(maxValue);
    final currency = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final theme = Theme.of(context);
    final gridColor = theme.colorScheme.onSurface.withValues(alpha: 0.10);
    final count = sources.length;
    final needsScroll = count > widget.visibleSourceCount;
    final listHeight = needsScroll
        ? widget.visibleSourceCount * _rowHeight
        : count * _rowHeight;

    return AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final t = _progress.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: listHeight,
              child: Scrollbar(
                thumbVisibility: needsScroll,
                child: ListView.builder(
                  physics: needsScroll
                      ? const BouncingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  itemCount: count,
                  itemExtent: _rowHeight,
                  itemBuilder: (context, index) {
                    final item = sources[index];
                    return _ClusteredRow(
                      label: item.source.label,
                      debit: item.debitTotal * t,
                      credit: item.creditTotal * t,
                      maxX: scale.maxX,
                      debitColor: widget.debitColor,
                      creditColor: widget.creditColor,
                      gridColor: gridColor,
                      labelWidth: _labelWidth,
                      barThickness: _barThickness,
                      barGap: _barGap,
                    );
                  },
                ),
              ),
            ),
            SizedBox(
              height: _bottomAxisHeight,
              child: Padding(
                padding: const EdgeInsets.only(left: _labelWidth + 8),
                child: _XAxisScale(
                  maxX: scale.maxX,
                  interval: scale.interval,
                  currency: currency,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ClusteredRow extends StatelessWidget {
  const _ClusteredRow({
    required this.label,
    required this.debit,
    required this.credit,
    required this.maxX,
    required this.debitColor,
    required this.creditColor,
    required this.gridColor,
    required this.labelWidth,
    required this.barThickness,
    required this.barGap,
  });

  final String label;
  final double debit;
  final double credit;
  final double maxX;
  final Color debitColor;
  final Color creditColor;
  final Color gridColor;
  final double labelWidth;
  final double barThickness;
  final double barGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final short =
        label.length > 12 ? '${label.substring(0, 11)}…' : label;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              short,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth;
                final debitWidth =
                    maxX > 0 ? (debit / maxX).clamp(0.0, 1.0) * trackWidth : 0.0;
                final creditWidth =
                    maxX > 0 ? (credit / maxX).clamp(0.0, 1.0) * trackWidth : 0.0;

                return Stack(
                  children: [
                    // Subtle track / grid baseline
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RowGridPainter(color: gridColor),
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HorizontalBar(
                          width: debitWidth,
                          height: barThickness,
                          color: debitColor,
                        ),
                        SizedBox(height: barGap),
                        _HorizontalBar(
                          width: creditWidth,
                          height: barThickness,
                          color: creditColor,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizontalBar extends StatelessWidget {
  const _HorizontalBar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: math.max(width, width > 0 ? 2.0 : 0.0),
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

class _RowGridPainter extends CustomPainter {
  _RowGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    // Vertical guides at 25/50/75/100%
    for (final t in const [0.25, 0.5, 0.75, 1.0]) {
      final x = size.width * t;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RowGridPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _XAxisScale extends StatelessWidget {
  const _XAxisScale({
    required this.maxX,
    required this.interval,
    required this.currency,
  });

  final double maxX;
  final double interval;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    final ticks = <double>[];
    for (var v = 0.0; v <= maxX + 1e-6; v += interval) {
      ticks.add(v);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Stack(
          children: [
            for (final value in ticks)
              Positioned(
                left: ((value / maxX) * w - 18).clamp(0.0, w - 36),
                top: 6,
                child: SizedBox(
                  width: 36,
                  child: Text(
                    currency.format(value),
                    textAlign: value == 0
                        ? TextAlign.left
                        : value >= maxX - 1e-6
                            ? TextAlign.right
                            : TextAlign.center,
                    style: TextStyle(fontSize: 9, color: muted),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
