import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/period_filter.dart';
import '../models/transaction.dart';
import '../services/transaction_repository.dart';

class FilterPreferencesService extends ChangeNotifier {
  FilterPreferencesService._();
  static final FilterPreferencesService instance = FilterPreferencesService._();

  static const _periodKey = 'filter_period';
  static const _selectedYearKey = 'filter_selected_year';
  static const _typeKey = 'filter_type';
  static const _sourceKey = 'filter_source';
  static const _categoryKey = 'filter_category';
  static const _chartKey = 'filter_chart_granularity';

  PeriodFilter _periodFilter = PeriodFilter.month;
  TransactionTypeFilter _typeFilter = TransactionTypeFilter.all;
  PaymentSource? _sourceFilter;
  ExpenseCategory? _categoryFilter;
  ChartGranularity _chartGranularity = ChartGranularity.month;
  DateTime? _periodReference;

  PeriodFilter get periodFilter => _periodFilter;
  /// Calendar year used when [periodFilter] is [PeriodFilter.year].
  int get selectedYear => periodReference.year;
  /// When set, period chips (Month/Year etc.) are anchored on this date instead of today.
  DateTime get periodReference => _periodReference ?? DateTime.now();
  bool get hasCustomPeriodReference =>
      _periodReference != null && _periodReference!.year != DateTime.now().year;
  TransactionTypeFilter get typeFilter => _typeFilter;
  PaymentSource? get sourceFilter => _sourceFilter;
  ExpenseCategory? get categoryFilter => _categoryFilter;
  ChartGranularity get chartGranularity => _chartGranularity;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final period = prefs.getString(_periodKey);
    if (period != null) {
      _periodFilter = PeriodFilter.values.byName(period);
    }
    final savedYear = prefs.getInt(_selectedYearKey);
    if (_periodFilter == PeriodFilter.year) {
      _periodReference = DateTime(savedYear ?? DateTime.now().year, 7, 1);
    }
    final type = prefs.getString(_typeKey);
    if (type != null) {
      _typeFilter = TransactionTypeFilter.values.byName(type);
    }
    final source = prefs.getString(_sourceKey);
    _sourceFilter = source == null || source == 'all'
        ? null
        : PaymentSource.values.byName(source);
    final category = prefs.getString(_categoryKey);
    _categoryFilter = category == null || category == 'all'
        ? null
        : ExpenseCategory.values.byName(category);
    final chart = prefs.getString(_chartKey);
    if (chart != null) {
      _chartGranularity = ChartGranularity.values.byName(chart);
    }
    notifyListeners();
  }

  Future<void> setPeriodFilter(PeriodFilter value) async {
    if (value != PeriodFilter.year) {
      _periodReference = null;
    }
    await _persistPeriodFilter(value);
  }

  /// Filters home/history/statistics to a specific calendar year.
  Future<void> setYearFilter(int year) async {
    _periodReference = DateTime(year, 7, 1);
    await _persistPeriodFilter(PeriodFilter.year);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_selectedYearKey, year);
  }

  Future<void> _persistPeriodFilter(PeriodFilter value) async {
    _periodFilter = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_periodKey, value.name);
    notifyListeners();
  }

  Future<void> setTypeFilter(TransactionTypeFilter value) async {
    _typeFilter = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_typeKey, value.name);
    notifyListeners();
  }

  Future<void> setSourceFilter(PaymentSource? value) async {
    _sourceFilter = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sourceKey, value?.name ?? 'all');
    notifyListeners();
  }

  Future<void> setCategoryFilter(ExpenseCategory? value) async {
    _categoryFilter = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_categoryKey, value?.name ?? 'all');
    notifyListeners();
  }

  Future<void> setChartGranularity(ChartGranularity value) async {
    _chartGranularity = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chartKey, value.name);
    notifyListeners();
  }

  /// Expands the active period filter when [transaction] falls outside it
  /// (e.g. receipt saved while "Today" is selected but dated this month).
  Future<void> ensureTransactionVisible(Transaction transaction) async {
    if (PeriodFilterHelper.isWithinPeriod(
      transaction.timestamp,
      _periodFilter,
      periodReference,
    )) {
      return;
    }

    for (final period in [
      PeriodFilter.month,
      PeriodFilter.quarter,
      PeriodFilter.sixMonths,
      PeriodFilter.year,
    ]) {
      if (PeriodFilterHelper.isWithinPeriod(transaction.timestamp, period)) {
        _periodReference = null;
        await _persistPeriodFilter(period);
        return;
      }
    }

    // Receipt from another calendar year (e.g. Oct 2025 while viewing Jun 2026).
    await setYearFilter(transaction.timestamp.year);
  }

  Future<void> restoreFromBackup({
    required PeriodFilter period,
    required TransactionTypeFilter typeFilter,
    PaymentSource? source,
    ExpenseCategory? category,
    required ChartGranularity chartGranularity,
    int? selectedYear,
  }) async {
    if (period == PeriodFilter.year && selectedYear != null) {
      await setYearFilter(selectedYear);
    } else {
      await setPeriodFilter(period);
    }
    await setTypeFilter(typeFilter);
    await setSourceFilter(source);
    await setCategoryFilter(category);
    await setChartGranularity(chartGranularity);
  }
}
