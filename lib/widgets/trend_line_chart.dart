import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../l10n/app_strings.dart';
import '../models/period_filter.dart';

/// Spent / received trend line chart shared by Home (and elsewhere).
class TrendLineChart extends StatefulWidget {
  const TrendLineChart({
    super.key,
    required this.period,
    required this.chartPoints,
    this.debitColor = const Color(0xFFFFA21A),
    this.creditColor = const Color(0xFF5EB761),
    this.height = 280,
    this.showFullscreenButton = true,
    this.isFullscreen = false,
  });

  final PeriodFilter period;
  final List<ChartPoint> chartPoints;
  final Color debitColor;
  final Color creditColor;
  final double height;
  final bool showFullscreenButton;
  final bool isFullscreen;

  /// Opens a landscape fullscreen view of the trend chart.
  static Future<void> openFullscreen(
    BuildContext context, {
    required PeriodFilter period,
    required List<ChartPoint> chartPoints,
    Color debitColor = const Color(0xFFFFA21A),
    Color creditColor = const Color(0xFF5EB761),
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _TrendLineFullscreenPage(
          period: period,
          chartPoints: chartPoints,
          debitColor: debitColor,
          creditColor: creditColor,
        ),
      ),
    );
  }

  @override
  State<TrendLineChart> createState() => _TrendLineChartState();
}

class _TrendLineChartState extends State<TrendLineChart>
    with SingleTickerProviderStateMixin {
  static const _lineWidth = 1.5; // 2 * 0.75 = 25% thinner
  static const _visibleSlots = 8;
  static const _leftAxisWidth = 52.0;
  static const _bottomReserved = 32.0;

  int? _touchedIndex;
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
  void didUpdateWidget(covariant TrendLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_samePoints(oldWidget.chartPoints, widget.chartPoints) ||
        oldWidget.period != widget.period) {
      _touchedIndex = null;
      _controller.forward(from: 0);
    }
  }

  bool _samePoints(List<ChartPoint> a, List<ChartPoint> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].debitTotal != b[i].debitTotal ||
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

  bool get _scrollXAxis =>
      widget.period == PeriodFilter.quarter &&
      widget.chartPoints.length > _visibleSlots;

  bool _shouldShowLabel(int index, int totalPoints) {
    if (totalPoints <= 0) return false;

    final day = index + 1;
    final lastDay = totalPoints;

    if (widget.period == PeriodFilter.month) {
      if (day == 1 || day == lastDay) return true;
      return (day - 1) % 3 == 0;
    }

    if (widget.period == PeriodFilter.quarter) {
      // Weekly buckets — show every label (viewport only fits ~8).
      return true;
    }

    if (widget.period == PeriodFilter.sixMonths) {
      return true;
    }

    if (widget.period == PeriodFilter.today) {
      if (index == lastDay - 1) return true;
      return index % 2 == 0;
    }

    return true;
  }

  void _onTouch(FlTouchEvent event, LineTouchResponse? response) {
    if (!event.isInterestedForInteractions ||
        response?.lineBarSpots == null ||
        response!.lineBarSpots!.isEmpty) {
      if (_touchedIndex != null) setState(() => _touchedIndex = null);
      return;
    }
    final index = response.lineBarSpots!.first.x.round();
    if (index != _touchedIndex) {
      setState(() => _touchedIndex = index);
    }
  }

  Widget _buildLineChart({
    required double width,
    required double height,
    required double chartMaxY,
    required double interval,
    required bool showLeftTitles,
    required NumberFormat compact,
    required ThemeData theme,
    required double grow,
  }) {
    final totalPoints = widget.chartPoints.length;

    return SizedBox(
      width: width,
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (widget.chartPoints.length - 1)
              .toDouble()
              .clamp(0, double.infinity),
          minY: 0,
          maxY: chartMaxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
          ),
          titlesData: FlTitlesData(
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: showLeftTitles,
                reservedSize: showLeftTitles
                    ? (widget.isFullscreen ? 56 : _leftAxisWidth)
                    : 0,
                interval: interval,
                getTitlesWidget: (value, meta) {
                  if (value < 0 || value > chartMaxY + 1e-6) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    space: 4,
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
                reservedSize: _bottomReserved,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= widget.chartPoints.length) {
                    return const SizedBox.shrink();
                  }
                  if (!_shouldShowLabel(index, totalPoints)) {
                    return const SizedBox.shrink();
                  }
                  return SizedBox(
                    width: widget.period == PeriodFilter.month ? 22 : 40,
                    child: Text(
                      widget.chartPoints[index].label,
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
          lineTouchData: LineTouchData(
            enabled: true,
            handleBuiltInTouches: true,
            touchSpotThreshold: 28,
            touchCallback: _onTouch,
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (spots) => List<LineTooltipItem?>.filled(
                spots.length,
                null,
              ),
            ),
            getTouchedSpotIndicator: (barData, spotIndexes) {
              return spotIndexes.map((spotIndex) {
                return TouchedSpotIndicatorData(
                  FlLine(
                    color: barData.color?.withValues(alpha: 0.55) ??
                        theme.colorScheme.outline,
                    strokeWidth: 1,
                    dashArray: const [4, 4],
                  ),
                  FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, bar, index) {
                      return FlDotCirclePainter(
                        radius: 4,
                        color: bar.color ?? Colors.white,
                        strokeWidth: 2,
                        strokeColor: theme.colorScheme.surface,
                      );
                    },
                  ),
                );
              }).toList();
            },
          ),
          lineBarsData: [
            LineChartBarData(
              spots: widget.chartPoints
                  .map((e) => FlSpot(e.index, e.debitTotal * grow))
                  .toList(),
              isCurved: false,
              color: widget.debitColor,
              barWidth: _lineWidth,
              dotData: const FlDotData(show: false),
            ),
            LineChartBarData(
              spots: widget.chartPoints
                  .map((e) => FlSpot(e.index, e.creditTotal * grow))
                  .toList(),
              isCurved: false,
              color: widget.creditColor,
              barWidth: _lineWidth,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
        duration: Duration.zero,
        curve: ChartAnimations.curve,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.chartPoints.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(child: Text(S.current.noDataPeriod)),
      );
    }

    final s = S.current;
    final theme = Theme.of(context);
    final compact = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final maxDebit = widget.chartPoints
        .map((e) => e.debitTotal)
        .fold(0.0, (a, b) => a > b ? a : b);
    final maxCredit = widget.chartPoints
        .map((e) => e.creditTotal)
        .fold(0.0, (a, b) => a > b ? a : b);
    final maxY = [maxDebit, maxCredit, 100.0].reduce((a, b) => a > b ? a : b);
    final chartMaxY = maxY * 1.2;
    final interval = maxY > 0 ? maxY / 4 : 25.0;

    final touched = _touchedIndex != null &&
            _touchedIndex! >= 0 &&
            _touchedIndex! < widget.chartPoints.length
        ? widget.chartPoints[_touchedIndex!]
        : null;

    final chartArea = AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final grow = _progress.value;
        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width - 72;
            final chartHeight = widget.isFullscreen
                ? constraints.maxHeight
                : widget.height;

            if (!_scrollXAxis) {
              return _buildLineChart(
                width: availableWidth,
                height: chartHeight,
                chartMaxY: chartMaxY,
                interval: interval,
                showLeftTitles: true,
                compact: compact,
                theme: theme,
                grow: grow,
              );
            }

            // Quarter: fixed Y-axis + horizontally scrollable plot (8 weeks visible).
            final plotWidth = availableWidth - _leftAxisWidth;
            final scrollWidth =
                (widget.chartPoints.length / _visibleSlots) * plotWidth;

            return SizedBox(
              height: chartHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FixedYAxis(
                    width: _leftAxisWidth,
                    chartMaxY: chartMaxY,
                    interval: interval,
                    bottomReserved: _bottomReserved,
                    compact: compact,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: _buildLineChart(
                        width: scrollWidth,
                        height: chartHeight,
                        chartMaxY: chartMaxY,
                        interval: interval,
                        showLeftTitles: false,
                        compact: compact,
                        theme: theme,
                        grow: grow,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Distance-based amount readout (top of chart — away from finger).
        Container(
          margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
          child: touched == null
              ? Text(
                  '👉 Hold on the chart to see amounts here',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: Text(
                        touched.readoutLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    _AmountChip(
                      label: s.spent,
                      amount: currency.format(touched.debitTotal),
                      color: widget.debitColor,
                    ),
                    const SizedBox(width: 8),
                    _AmountChip(
                      label: s.received,
                      amount: currency.format(touched.creditTotal),
                      color: widget.creditColor,
                    ),
                  ],
                ),
        ),
        if (widget.showFullscreenButton && !widget.isFullscreen)
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Fullscreen',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.fullscreen_rounded, size: 22),
              onPressed: () => TrendLineChart.openFullscreen(
                context,
                period: widget.period,
                chartPoints: widget.chartPoints,
                debitColor: widget.debitColor,
                creditColor: widget.creditColor,
              ),
            ),
          ),
        if (widget.isFullscreen)
          Expanded(child: chartArea)
        else
          SizedBox(height: widget.height, child: chartArea),
      ],
    );
  }
}

/// Static Y-axis that does not move when the plot scrolls horizontally.
class _FixedYAxis extends StatelessWidget {
  const _FixedYAxis({
    required this.width,
    required this.chartMaxY,
    required this.interval,
    required this.bottomReserved,
    required this.compact,
  });

  final double width;
  final double chartMaxY;
  final double interval;
  final double bottomReserved;
  final NumberFormat compact;

  @override
  Widget build(BuildContext context) {
    final ticks = <double>[];
    for (var v = 0.0; v <= chartMaxY + 1e-6; v += interval) {
      ticks.add(v);
    }

    return SizedBox(
      width: width,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomReserved),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight;
            if (!h.isFinite || h <= 0) return const SizedBox.shrink();

            return Stack(
              children: [
                for (final value in ticks)
                  Positioned(
                    right: 4,
                    top: ((1 - (value / chartMaxY)) * h - 6).clamp(0.0, h - 12),
                    child: Text(
                      compact.format(value),
                      style: const TextStyle(fontSize: 9),
                      textAlign: TextAlign.right,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        Text(
          amount,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _TrendLineFullscreenPage extends StatefulWidget {
  const _TrendLineFullscreenPage({
    required this.period,
    required this.chartPoints,
    required this.debitColor,
    required this.creditColor,
  });

  final PeriodFilter period;
  final List<ChartPoint> chartPoints;
  final Color debitColor;
  final Color creditColor;

  @override
  State<_TrendLineFullscreenPage> createState() =>
      _TrendLineFullscreenPageState();
}

class _TrendLineFullscreenPageState extends State<_TrendLineFullscreenPage> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _close() async {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.current;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      s.trendLabel(widget.period),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Exit fullscreen',
                    onPressed: _close,
                    icon: const Icon(Icons.fullscreen_exit_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 12, 8),
                child: TrendLineChart(
                  period: widget.period,
                  chartPoints: widget.chartPoints,
                  debitColor: widget.debitColor,
                  creditColor: widget.creditColor,
                  isFullscreen: true,
                  showFullscreenButton: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
