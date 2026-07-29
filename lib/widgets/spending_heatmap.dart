import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// GitHub-style contribution calendar for daily spending intensity.
class SpendingHeatmap extends StatelessWidget {
  const SpendingHeatmap({
    super.key,
    required this.dailySpend,
    this.weeks = 26,
    this.accent = const Color(0xFFFFA21A),
  });

  final Map<DateTime, double> dailySpend;
  final int weeks;
  final Color accent;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final today = _dateOnly(DateTime.now());
    // End on today; start enough weeks back so we fill [weeks] columns.
    final start = today.subtract(Duration(days: today.weekday % 7 + (weeks - 1) * 7));

    final values = dailySpend.values.where((v) => v > 0).toList();
    final maxSpend = values.isEmpty ? 0.0 : values.reduce(math.max);

    Color cellColor(double amount) {
      if (amount <= 0 || maxSpend <= 0) {
        return isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.06);
      }
      final t = (amount / maxSpend).clamp(0.15, 1.0);
      return Color.lerp(
            accent.withValues(alpha: 0.25),
            accent,
            t,
          )!;
    }

    final columns = <Widget>[];
    var cursor = start;
    for (var w = 0; w < weeks; w++) {
      final cells = <Widget>[];
      for (var d = 0; d < 7; d++) {
        final day = cursor.add(Duration(days: d));
        final key = _dateOnly(day);
        final amount = dailySpend[key] ?? 0.0;
        final future = day.isAfter(today);
        cells.add(
          Tooltip(
            message: future
                ? DateFormat('d MMM yyyy').format(day)
                : '${DateFormat('d MMM yyyy').format(day)}\n₹${amount.toStringAsFixed(0)}',
            child: Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                color: future
                    ? Colors.transparent
                    : cellColor(amount),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }
      columns.add(Column(children: cells));
      cursor = cursor.add(const Duration(days: 7));
    }

    final weekdayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  for (final label in weekdayLabels)
                    SizedBox(
                      height: 14,
                      width: 12,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 8,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
              Row(children: columns),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Less',
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(width: 6),
            for (final t in [0.0, 0.25, 0.5, 0.75, 1.0])
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: t == 0
                      ? (isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.06))
                      : Color.lerp(accent.withValues(alpha: 0.25), accent, t),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 6),
            Text(
              'More',
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
