import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/category_budget_entry.dart';
import '../models/expense_category.dart';
import '../models/period_filter.dart';
import 'transaction_repository.dart';

class CategoryThresholdService extends ChangeNotifier {
  CategoryThresholdService._();
  static final CategoryThresholdService instance = CategoryThresholdService._();

  static const _budgetKey = 'custom_category_budgets_v2';
  static const _alertKey = 'category_alerts_sent';
  static const _seededKey = 'category_budgets_seeded';
  static const alertRatio = 0.8;

  static const _defaultCategories = [
    (ExpenseCategory.food, 5000.0),
    (ExpenseCategory.grocery, 4000.0),
    (ExpenseCategory.shopping, 3000.0),
    (ExpenseCategory.transport, 2000.0),
    (ExpenseCategory.bills, 3000.0),
    (ExpenseCategory.entertainment, 1500.0),
  ];

  final List<CategoryBudgetEntry> _entries = [];
  final Set<String> _alertedKeys = {};

  List<CategoryBudgetEntry> get entries => List.unmodifiable(_entries);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_budgetKey);
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      _entries
        ..clear()
        ..addAll(list.map((e) => CategoryBudgetEntry.fromJson(e as Map<String, dynamic>)));
      await _ensureColorsAssigned();
    }

    final seeded = prefs.getBool(_seededKey) ?? false;
    if (!seeded && _entries.isEmpty) {
      await _seedDefaultCategories();
      await prefs.setBool(_seededKey, true);
    }

    final alerts = prefs.getStringList(_alertKey) ?? [];
    _alertedKeys
      ..clear()
      ..addAll(alerts);
    notifyListeners();
  }

  Future<void> _ensureColorsAssigned() async {
    var changed = false;
    for (var i = 0; i < _entries.length; i++) {
      final e = _entries[i];
      if (e.colorValue != null) continue;
      _entries[i] = e.copyWith(
        colorValue: CategoryBudgetEntry.defaultColorForIndex(i).toARGB32(),
      );
      changed = true;
    }
    if (changed) await _persist();
  }

  Future<void> _seedDefaultCategories() async {
    for (var i = 0; i < _defaultCategories.length; i++) {
      final (category, budget) = _defaultCategories[i];
      _entries.add(
        CategoryBudgetEntry(
          id: 'default_${category.name}',
          name: category.label,
          budget: budget,
          linkedCategory: category,
          colorValue: CategoryBudgetEntry.defaultColorForIndex(i).toARGB32(),
        ),
      );
    }
    await _persist();
  }

  Future<void> addEntry({
    required String name,
    required double budget,
    ExpenseCategory? linkedCategory,
    Color? color,
  }) async {
    final index = _entries.length;
    _entries.add(
      CategoryBudgetEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.trim(),
        budget: budget,
        linkedCategory: linkedCategory,
        colorValue: (color ?? CategoryBudgetEntry.defaultColorForIndex(index))
            .toARGB32(),
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> removeEntry(String id) async {
    _entries.removeWhere((e) => e.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> updateEntry(
    String id, {
    required String name,
    required double budget,
    ExpenseCategory? linkedCategory,
    Color? color,
  }) async {
    final index = _entries.indexWhere((e) => e.id == id);
    if (index < 0) return;

    final existing = _entries[index];
    _entries[index] = CategoryBudgetEntry(
      id: id,
      name: name.trim(),
      budget: budget,
      linkedCategory: linkedCategory ?? existing.linkedCategory,
      colorValue: color?.toARGB32() ?? existing.colorValue,
    );
    await _persist();
    notifyListeners();
  }

  double spentFor(CategoryBudgetEntry entry, {PeriodFilter period = PeriodFilter.month}) {
    if (entry.linkedCategory != null) {
      return TransactionRepository.instance.categorySpent(
        category: entry.linkedCategory!,
        period: period,
      );
    }

    final name = entry.name.toLowerCase();
    return TransactionRepository.instance
        .filtered(period: period, typeFilter: TransactionTypeFilter.debit)
        .where((t) {
          final merchant = (t.merchant ?? '').toLowerCase();
          final raw = t.rawText.toLowerCase();
          final category = t.category.label.toLowerCase();
          return category == name || merchant.contains(name) || raw.contains(name);
        })
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  Future<void> checkThresholds({PeriodFilter period = PeriodFilter.month}) async {
    final now = DateTime.now();
    final periodKey = '${period.name}_${now.year}_${now.month}';

    for (final entry in _entries) {
      if (entry.budget <= 0) continue;
      final spent = spentFor(entry, period: period);
      final ratio = spent / entry.budget;
      final alertId = '${entry.id}_$periodKey';

      if (ratio >= alertRatio && !_alertedKeys.contains(alertId)) {
        _alertedKeys.add(alertId);
        await _persistAlerts();
      }
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_entries.map((e) => e.toJson()).toList());
    await prefs.setString(_budgetKey, encoded);
  }

  Future<void> _persistAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_alertKey, _alertedKeys.toList());
  }

  /// Replaces budget entries from a backup (alerts reset).
  Future<void> replaceFromBackup(List<CategoryBudgetEntry> entries) async {
    _entries
      ..clear()
      ..addAll(entries);
    await _ensureColorsAssigned();
    _alertedKeys.clear();
    await _persist();
    await _persistAlerts();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seededKey, true);
    notifyListeners();
  }
}
