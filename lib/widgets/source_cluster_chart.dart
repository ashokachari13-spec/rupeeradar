import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';
import '../l10n/app_strings.dart';
import '../models/payment_source.dart';

class SourceClusterChart extends StatefulWidget {
  const SourceClusterChart({
    super.key,
    required this.sources,
    this.debitColor = const Color(0xFFFF9800),
    this.creditColor = const Color(0xFF4CAF50),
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
  static const _chartBodyHeight = 220.0;
  static const _leftAxisWidth = 46.0;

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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _barWidth(int sourceCount, double slotWidth) {
    final pairWidth = slotWidth * 0.72;
    return (pairWidth / 2.2).clamp(3.0, 10.0);
  }

  double _barsSpace(int sourceCount, double slotWidth) {
    return (slotWidth * 0.06).clamp(2.0, 6.0);
  }

  double _groupsSpace(int sourceCount, double slotWidth) {
    return (slotWidth * 0.14).clamp(4.0, 14.0);
  }

  bool _useVerticalLabels(int sourceCount) => sourceCount > 4;

  double _bottomReservedSize(int sourceCount) =>
      _useVerticalLabels(sourceCount) ? 72.0 : 34.0;

  Widget _sourceLabel(String label, {required bool vertical}) {
    final text = label.length > 14 ? '${label.substring(0, 13)}…' : label;
    if (vertical) {
      return RotatedBox(
        quarterTurns: 3,
        child: Text(
          text,
          style: const TextStyle(fontSize: 9),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: const TextStyle(fontSize: 9),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildChart({
    required List<SourceTotals> sources,
    required double chartWidth,
    required double slotWidth,
    required double maxValue,
    required NumberFormat currency,
    required double t,
  }) {
    final count = sources.length;
    final verticalLabels = _useVerticalLabels(count);
    final barWidth = _barWidth(count, slotWidth);
    final barsSpace = _barsSpace(count, slotWidth);
    final groupsSpace = _groupsSpace(count, slotWidth);
    final bottomReserved = _bottomReservedSize(count);

    return SizedBox(
      width: chartWidth,
      height: _chartBodyHeight + bottomReserved,
      child: BarChart(
        BarChartData(
          maxY: maxValue <= 0 ? 100 : maxValue * 1.25,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxValue > 0 ? maxValue / 4 : 25,
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: _leftAxisWidth,
                getTitlesWidget: (value, meta) => Text(
                  currency.format(value),
                  style: const TextStyle(fontSize: 9),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: bottomReserved,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= sources.length) {
                    return const SizedBox.shrink();
                  }
                  return SizedBox(
                    width: slotWidth,
                    child: _sourceLabel(
                      sources[index].source.label,
                      vertical: verticalLabels,
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(sources.length, (index) {
            final item = sources[index];
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: item.debitTotal * t,
                  color: widget.debitColor,
                  width: barWidth,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
                BarChartRodData(
                  toY: item.creditTotal * t,
                  color: widget.creditColor,
                  width: barWidth,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
              ],
              barsSpace: barsSpace,
            );
          }),
          groupsSpace: groupsSpace,
        ),
      ),
    );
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
    final currency = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final count = sources.length;
    final bottomReserved = _bottomReservedSize(count);
    final totalHeight = _chartBodyHeight + bottomReserved;

    return AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final t = _progress.value;

        return LayoutBuilder(
          builder: (context, constraints) {
            final viewportWidth = math.max(constraints.maxWidth, 200.0);
            final visible = widget.visibleSourceCount;
            final slotWidth = viewportWidth / visible;
            final needsScroll = count > visible;
            final chartWidth = needsScroll ? slotWidth * count : viewportWidth;
            final effectiveSlot = chartWidth / count;

            final chart = _buildChart(
              sources: sources,
              chartWidth: chartWidth,
              slotWidth: effectiveSlot,
              maxValue: maxValue,
              currency: currency,
              t: t,
            );

            if (!needsScroll) {
              return SizedBox(height: totalHeight, child: chart);
            }

            return SizedBox(
              height: totalHeight,
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: chart,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
