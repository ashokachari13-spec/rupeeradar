import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_strings.dart';
import '../models/payment_source.dart';

/// Clustered **row** (horizontal) bar chart for payment sources.
/// Bars grow left → right when the chart is on screen.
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
  static const _labelWidth = 72.0;
  static const _rowHeight = 44.0;
  static const _barThickness = 10.0;
  static const _barGap = 3.0;
  static const _bottomAxisHeight = 28.0;
  static const _staggerFraction = 0.28;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  ScrollPosition? _scrollPosition;
  bool _wasOnScreen = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchAndPlay());
  }

  @override
  void didUpdateWidget(covariant SourceClusterChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameSources(oldWidget.sources, widget.sources)) {
      _wasOnScreen = false;
      _controller.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => _watchAndPlay());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detachScroll();
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable != null) {
      _scrollPosition = scrollable.position;
      _scrollPosition!.addListener(_onScroll);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchAndPlay());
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

  void _detachScroll() {
    _scrollPosition?.removeListener(_onScroll);
    _scrollPosition = null;
  }

  /// Screen-space check (works with IndexedStack + nested scroll).
  bool _isOnScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final topLeft = box.localToGlobal(Offset.zero);
    final bottom = topLeft.dy + box.size.height;
    final screenH = MediaQuery.sizeOf(context).height;
    // Require a solid chunk of the chart in the visible window.
    return bottom > 100 && topLeft.dy < screenH - 120;
  }

  void _onScroll() => _watchAndPlay();

  void _watchAndPlay() {
    if (!mounted) return;
    final onScreen = _isOnScreen();
    if (onScreen && !_wasOnScreen) {
      _controller.forward(from: 0);
    }
    _wasOnScreen = onScreen;
  }

  double _rowProgress(double t, int index, int count) {
    if (count <= 1) return t.clamp(0.0, 1.0);
    final start = (index / math.max(count - 1, 1)) * _staggerFraction;
    final end = start + (1 - _staggerFraction);
    if (t <= start) return 0;
    if (t >= end) return 1;
    return Curves.easeOutCubic.transform(((t - start) / (end - start)).clamp(0.0, 1.0));
  }

  @override
  void dispose() {
    _detachScroll();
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
                    final rowT = _rowProgress(t, index, count);
                    return _ClusteredRow(
                      label: item.source.label,
                      debit: item.debitTotal,
                      credit: item.creditTotal,
                      progress: rowT,
                      maxX: scale.maxX,
                      debitColor: widget.debitColor,
                      creditColor: widget.creditColor,
                      gridColor: gridColor,
                      labelWidth: _labelWidth,
                      barThickness: _barThickness,
                      barGap: _barGap,
                      currency: currency,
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
    required this.progress,
    required this.maxX,
    required this.debitColor,
    required this.creditColor,
    required this.gridColor,
    required this.labelWidth,
    required this.barThickness,
    required this.barGap,
    required this.currency,
  });

  final String label;
  final double debit;
  final double credit;
  final double progress;
  final double maxX;
  final Color debitColor;
  final Color creditColor;
  final Color gridColor;
  final double labelWidth;
  final double barThickness;
  final double barGap;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final short =
        label.length > 12 ? '${label.substring(0, 11)}…' : label;
    final amountStyle = TextStyle(
      fontSize: 8,
      fontWeight: FontWeight.w600,
      height: 1,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
    );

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
                const amountReserve = 40.0;
                final trackWidth =
                    math.max(0.0, constraints.maxWidth - amountReserve);
                final debitTarget = maxX > 0
                    ? (debit / maxX).clamp(0.0, 1.0) * trackWidth
                    : 0.0;
                final creditTarget = maxX > 0
                    ? (credit / maxX).clamp(0.0, 1.0) * trackWidth
                    : 0.0;

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RowGridPainter(color: gridColor),
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: barThickness,
                          child: Row(
                            children: [
                              _GrowingBar(
                                targetWidth: debitTarget,
                                progress: progress,
                                height: barThickness,
                                color: debitColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Opacity(
                                  opacity: progress.clamp(0.0, 1.0),
                                  child: Text(
                                    debit > 0 ? currency.format(debit) : '—',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        amountStyle.copyWith(color: debitColor),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: barGap),
                        SizedBox(
                          height: barThickness,
                          child: Row(
                            children: [
                              _GrowingBar(
                                targetWidth: creditTarget,
                                progress: progress,
                                height: barThickness,
                                color: creditColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Opacity(
                                  opacity: progress.clamp(0.0, 1.0),
                                  child: Text(
                                    credit > 0 ? currency.format(credit) : '—',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: amountStyle.copyWith(
                                      color: creditColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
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

/// Explicit left→right grow: clipped fill anchored to the left edge.
class _GrowingBar extends StatelessWidget {
  const _GrowingBar({
    required this.targetWidth,
    required this.progress,
    required this.height,
    required this.color,
  });

  final double targetWidth;
  final double progress;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final w = targetWidth * progress.clamp(0.0, 1.0);
    return SizedBox(
      width: math.max(targetWidth, 0),
      height: height,
      child: Align(
        alignment: Alignment.centerLeft,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            width: w,
            height: height,
            child: ColoredBox(color: color),
          ),
        ),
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
