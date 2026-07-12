import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

enum ExpenseCategory {
  food,
  shopping,
  grocery,
  transport,
  bills,
  entertainment,
  health,
  transfer,
  salary,
  borrow,
  lend,
  other,
}

extension ExpenseCategoryX on ExpenseCategory {
  String get label => S.current.categoryLabel(this);

  IconData get icon => switch (this) {
        ExpenseCategory.food => Icons.restaurant,
        ExpenseCategory.shopping => Icons.shopping_bag,
        ExpenseCategory.grocery => Icons.local_grocery_store,
        ExpenseCategory.transport => Icons.directions_car,
        ExpenseCategory.bills => Icons.receipt_long,
        ExpenseCategory.entertainment => Icons.movie,
        ExpenseCategory.health => Icons.medical_services,
        ExpenseCategory.transfer => Icons.swap_horiz,
        ExpenseCategory.salary => Icons.work,
        ExpenseCategory.borrow => Icons.call_received,
        ExpenseCategory.lend => Icons.call_made,
        ExpenseCategory.other => Icons.category,
      };

  Color get color => switch (this) {
        ExpenseCategory.food => const Color(0xFFE65100),
        ExpenseCategory.shopping => const Color(0xFF6A1B9A),
        ExpenseCategory.grocery => const Color(0xFF2E7D32),
        ExpenseCategory.transport => const Color(0xFF0277BD),
        ExpenseCategory.bills => const Color(0xFF455A64),
        ExpenseCategory.entertainment => const Color(0xFFC2185B),
        ExpenseCategory.health => const Color(0xFF00838F),
        ExpenseCategory.transfer => const Color(0xFF5D4037),
        ExpenseCategory.salary => const Color(0xFF388E3C),
        ExpenseCategory.borrow => const Color(0xFF00897B),
        ExpenseCategory.lend => const Color(0xFF5E35B1),
        ExpenseCategory.other => const Color(0xFF757575),
      };

  /// Categories tracked on the Borrow & Lend home dashboard (not expense pie).
  bool get isBorrowOrLend =>
      this == ExpenseCategory.borrow || this == ExpenseCategory.lend;

  static List<ExpenseCategory> get selectable => ExpenseCategory.values;
}

class CategoryTotals {
  const CategoryTotals({
    required this.category,
    this.debitTotal = 0,
    this.creditTotal = 0,
    this.count = 0,
  });

  final ExpenseCategory category;
  final double debitTotal;
  final double creditTotal;
  final int count;

  double get spent => debitTotal;
}
