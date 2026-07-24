import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/chart_animations.dart';

/// Cash flow summary with circular savings-rate gauge.
class CashFlowOverviewCard extends StatefulWidget {
  const CashFlowOverviewCard({
    super.key,
    required this.income,
    required this.spent,
    this.incomeColor = const Color(0xFF5EB761),
    this.spentColor = const Color(0xFFFFA21A),
  });

  final double income;
  final double spent;
  final Color incomeColor;
  final Color spentColor;

  @override
  State<CashFlowOverviewCard> createState() => _CashFlowOverviewCardState();
}

class _CashFlowOverviewCardState extends State<CashFlowOverviewCard>
    with SingleTickerProviderStateMixin {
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
  void didUpdateWidget(covariant CashFlowOverviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.income != widget.income || oldWidget.spent != widget.spent) {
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
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final saved = widget.income - widget.spent;
    final savingsRate =
        widget.income > 0 ? (saved / widget.income).clamp(-1.0, 1.0) : 0.0;
    final ratePercent = (savingsRate * 100).round();
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;

    return Container(
      padding: const EdgeInsets.all(16),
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
          final t = _progress.value;
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cash Flow Overview',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: List.generate(5, (i) {
                        final filled = ratePercent >= (i + 1) * 10;
                        return Icon(
                          filled
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 14,
                          color: const Color(0xFFFFB300),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),
                    _CashRow(
                      label: 'Income',
                      value: currency.format(widget.income),
                      color: widget.incomeColor,
                    ),
                    const SizedBox(height: 8),
                    _CashRow(
                      label: 'Spent',
                      value: currency.format(widget.spent),
                      color: widget.spentColor,
                    ),
                    const SizedBox(height: 8),
                    _CashRow(
                      label: 'Saved',
                      value: currency.format(saved),
                      color: saved >= 0
                          ? widget.incomeColor
                          : const Color(0xFFE53935),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _SavingsGauge(
                rate: savingsRate.clamp(0.0, 1.0) * t,
                percentLabel: '$ratePercent%',
                color: savingsRate >= 0.2
                    ? widget.incomeColor
                    : savingsRate >= 0
                        ? widget.spentColor
                        : const Color(0xFFE53935),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CashRow extends StatelessWidget {
  const _CashRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 58,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _SavingsGauge extends StatelessWidget {
  const _SavingsGauge({
    required this.rate,
    required this.percentLabel,
    required this.color,
  });

  final double rate;
  final String percentLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 110,
      height: 110,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(110, 110),
            painter: _GaugePainter(
              progress: rate,
              color: color,
              trackColor: theme.colorScheme.onSurface.withValues(alpha: 0.12),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                percentLabel,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                'Savings Rate',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 10.0;
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    // Arc from 135° to 405° (270° sweep) — gauge style.
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    canvas.drawArc(rect, start, sweep, false, track);
    canvas.drawArc(rect, start, sweep * progress.clamp(0.0, 1.0), false, fill);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
