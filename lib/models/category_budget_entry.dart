import 'package:flutter/material.dart';

import 'expense_category.dart';

class CategoryBudgetEntry {
  CategoryBudgetEntry({
    required this.id,
    required this.name,
    required this.budget,
    this.linkedCategory,
    this.colorValue,
  });

  final String id;
  final String name;
  final double budget;
  final ExpenseCategory? linkedCategory;

  /// ARGB color for the donut slice; null → use default palette / category color.
  final int? colorValue;

  /// Colors users can pick for budget categories / donut slices.
  static const selectableColors = <Color>[
    Color(0xFF2DD4BF), // teal
    Color(0xFFA855F7), // purple
    Color(0xFFF97316), // orange
    Color(0xFF38BDF8), // sky
    Color(0xFFEC4899), // pink
    Color(0xFF22C55E), // green
    Color(0xFFFBBF24), // amber
    Color(0xFF818CF8), // indigo
    Color(0xFFEF4444), // red
    Color(0xFF14B8A6), // teal dark
    Color(0xFF8B5CF6), // violet
    Color(0xFF3B82F6), // blue
    Color(0xFFF59E0B), // amber dark
    Color(0xFF10B981), // emerald
    Color(0xFFF43F5E), // rose
    Color(0xFF64748B), // slate
  ];

  Color get chartColor {
    if (colorValue != null) return Color(colorValue!);
    if (linkedCategory != null) return linkedCategory!.color;
    return selectableColors.first;
  }

  static Color defaultColorForIndex(int index) =>
      selectableColors[index % selectableColors.length];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'budget': budget,
        'linkedCategory': linkedCategory?.name,
        'colorValue': colorValue,
      };

  factory CategoryBudgetEntry.fromJson(Map<String, dynamic> json) {
    return CategoryBudgetEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      budget: (json['budget'] as num).toDouble(),
      linkedCategory: json['linkedCategory'] != null
          ? ExpenseCategory.values.byName(json['linkedCategory'] as String)
          : null,
      colorValue: (json['colorValue'] as num?)?.toInt(),
    );
  }

  CategoryBudgetEntry copyWith({
    String? id,
    String? name,
    double? budget,
    ExpenseCategory? linkedCategory,
    int? colorValue,
    bool clearLinkedCategory = false,
  }) {
    return CategoryBudgetEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      budget: budget ?? this.budget,
      linkedCategory:
          clearLinkedCategory ? null : (linkedCategory ?? this.linkedCategory),
      colorValue: colorValue ?? this.colorValue,
    );
  }
}
