import 'expense_category.dart';

class CategoryBudgetEntry {
  CategoryBudgetEntry({
    required this.id,
    required this.name,
    required this.budget,
    this.linkedCategory,
  });

  final String id;
  final String name;
  final double budget;
  final ExpenseCategory? linkedCategory;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'budget': budget,
        'linkedCategory': linkedCategory?.name,
      };

  factory CategoryBudgetEntry.fromJson(Map<String, dynamic> json) {
    return CategoryBudgetEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      budget: (json['budget'] as num).toDouble(),
      linkedCategory: json['linkedCategory'] != null
          ? ExpenseCategory.values.byName(json['linkedCategory'] as String)
          : null,
    );
  }
}
