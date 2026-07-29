import 'expense_category.dart';

enum PeriodFilter { today, week, month, quarter, sixMonths, year }

enum ChartGranularity { day, week, month, quarter, year }

class PeriodFilterHelper {
  static DateTime rangeStart(PeriodFilter filter, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    switch (filter) {
      case PeriodFilter.today:
        return DateTime(now.year, now.month, now.day);
      case PeriodFilter.week:
        final weekday = now.weekday;
        return DateTime(now.year, now.month, now.day - (weekday - 1));
      case PeriodFilter.month:
        return DateTime(now.year, now.month, 1);
      case PeriodFilter.quarter:
        final quarterMonth = ((now.month - 1) ~/ 3) * 3 + 1;
        return DateTime(now.year, quarterMonth, 1);
      case PeriodFilter.sixMonths:
        // Rolling window: last 6 months from today (same calendar day).
        return DateTime(now.year, now.month - 6, now.day);
      case PeriodFilter.year:
        return DateTime(now.year, 1, 1);
    }
  }

  static DateTime rangeEnd(PeriodFilter filter, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    switch (filter) {
      case PeriodFilter.today:
        return DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      case PeriodFilter.week:
        final start = rangeStart(filter, now);
        return DateTime(start.year, start.month, start.day + 6, 23, 59, 59, 999);
      case PeriodFilter.month:
        return DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
      case PeriodFilter.quarter:
        final start = rangeStart(filter, now);
        return DateTime(start.year, start.month + 3, 0, 23, 59, 59, 999);
      case PeriodFilter.sixMonths:
        return DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      case PeriodFilter.year:
        return DateTime(now.year, 12, 31, 23, 59, 59, 999);
    }
  }

  static DateTime previousRangeStart(PeriodFilter filter, [DateTime? reference]) {
    final now = reference ?? DateTime.now();
    switch (filter) {
      case PeriodFilter.today:
        final yesterday = now.subtract(const Duration(days: 1));
        return DateTime(yesterday.year, yesterday.month, yesterday.day);
      case PeriodFilter.week:
        final start = rangeStart(filter, now);
        return start.subtract(const Duration(days: 7));
      case PeriodFilter.month:
        return DateTime(now.year, now.month - 1, 1);
      case PeriodFilter.quarter:
        final start = rangeStart(filter, now);
        return DateTime(start.year, start.month - 3, 1);
      case PeriodFilter.sixMonths:
        final start = rangeStart(filter, now);
        return DateTime(start.year, start.month - 6, start.day);
      case PeriodFilter.year:
        return DateTime(now.year - 1, 1, 1);
    }
  }

  static DateTime previousRangeEnd(PeriodFilter filter, [DateTime? reference]) {
    final start = rangeStart(filter, reference);
    return start.subtract(const Duration(milliseconds: 1));
  }

  static bool isWithinPeriod(DateTime date, PeriodFilter filter, [DateTime? reference]) {
    final start = rangeStart(filter, reference);
    final end = rangeEnd(filter, reference);
    return !date.isBefore(start) && !date.isAfter(end);
  }

  static bool isWithinRange(DateTime date, DateTime start, DateTime end) {
    return !date.isBefore(start) && !date.isAfter(end);
  }

  static String label(PeriodFilter filter) {
    switch (filter) {
      case PeriodFilter.today:
        return 'Today';
      case PeriodFilter.week:
        return 'This Week';
      case PeriodFilter.month:
        return 'This Month';
      case PeriodFilter.quarter:
        return 'This Quarter';
      case PeriodFilter.sixMonths:
        return '6 Months';
      case PeriodFilter.year:
        return 'This Year';
    }
  }

  static String shortLabel(PeriodFilter filter) => label(filter);

  static String trendLabel(PeriodFilter filter) => '${label(filter)} trend';

  static ChartGranularity granularityForPeriod(PeriodFilter filter) {
    switch (filter) {
      case PeriodFilter.today:
      case PeriodFilter.week:
      case PeriodFilter.month:
        return ChartGranularity.day;
      case PeriodFilter.quarter:
        return ChartGranularity.week;
      case PeriodFilter.sixMonths:
        return ChartGranularity.month;
      case PeriodFilter.year:
        return ChartGranularity.month;
    }
  }

  static String chartGranularityLabel(ChartGranularity g) {
    switch (g) {
      case ChartGranularity.day:
        return 'Daywise';
      case ChartGranularity.week:
        return 'Weekwise';
      case ChartGranularity.month:
        return 'Monthwise';
      case ChartGranularity.quarter:
        return 'Quarterwise';
      case ChartGranularity.year:
        return 'Yearwise';
    }
  }
}

class ChartPoint {
  const ChartPoint({
    required this.label,
    required this.debitTotal,
    required this.creditTotal,
    required this.index,
    this.detailLabel,
  });

  /// Short label for the X-axis.
  final String label;
  /// Exact date/hour shown in the touch readout (falls back to [label]).
  final String? detailLabel;
  final double debitTotal;
  final double creditTotal;
  final double index;

  String get readoutLabel => detailLabel ?? label;
}

class ComparisonStats {
  const ComparisonStats({
    required this.currentSpent,
    required this.previousSpent,
    required this.currentReceived,
    required this.previousReceived,
    required this.hasPreviousData,
  });

  final double currentSpent;
  final double previousSpent;
  final double currentReceived;
  final double previousReceived;
  final bool hasPreviousData;

  double get spentChangePercent => previousSpent <= 0
      ? (currentSpent > 0 ? 100 : 0)
      : ((currentSpent - previousSpent) / previousSpent) * 100;

  double get receivedChangePercent => previousReceived <= 0
      ? (currentReceived > 0 ? 100 : 0)
      : ((currentReceived - previousReceived) / previousReceived) * 100;
}

class RecurringPattern {
  const RecurringPattern({
    required this.merchant,
    required this.avgAmount,
    required this.occurrences,
    required this.isAutoDebit,
    required this.category,
    required this.lastDate,
  });

  final String merchant;
  final double avgAmount;
  final int occurrences;
  final bool isAutoDebit;
  final ExpenseCategory category;
  final DateTime lastDate;
}

class DailyTotals {
  const DailyTotals({
    required this.day,
    required this.debitTotal,
    required this.creditTotal,
  });

  final int day;
  final double debitTotal;
  final double creditTotal;
}
