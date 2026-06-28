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
  static const _typeKey = 'filter_type';
  static const _sourceKey = 'filter_source';
  static const _categoryKey = 'filter_category';
  static const _chartKey = 'filter_chart_granularity';

  PeriodFilter _periodFilter = PeriodFilter.month;
  TransactionTypeFilter _typeFilter = TransactionTypeFilter.all;
  PaymentSource? _sourceFilter;
  ExpenseCategory? _categoryFilter;
  ChartGranularity _chartGranularity = ChartGranularity.month;

  PeriodFilter get periodFilter => _periodFilter;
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
    if (PeriodFilterHelper.isWithinPeriod(transaction.timestamp, _periodFilter)) {
      return;
    }

    for (final period in [
      PeriodFilter.month,
      PeriodFilter.quarter,
      PeriodFilter.year,
    ]) {
      if (PeriodFilterHelper.isWithinPeriod(transaction.timestamp, period)) {
        await setPeriodFilter(period);
        return;
      }
    }
  }
}
