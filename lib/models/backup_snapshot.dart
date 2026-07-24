import 'dart:convert';

import '../models/category_budget_entry.dart';
import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/period_filter.dart';
import '../models/transaction.dart';
import '../services/transaction_repository.dart';

/// Versioned snapshot of user data for Google Drive / local backup.
/// Does not include PIN or biometric secrets.
class BackupSnapshot {
  const BackupSnapshot({
    required this.schemaVersion,
    required this.exportedAt,
    required this.appName,
    required this.transactions,
    required this.profile,
    required this.categoryBudgets,
    this.filters,
    this.languageCode,
    this.themeMode,
  });

  static const currentSchemaVersion = 1;
  static const appLabel = 'RupeeRadar';

  final int schemaVersion;
  final DateTime exportedAt;
  final String appName;
  final List<Transaction> transactions;
  final BackupProfile profile;
  final List<CategoryBudgetEntry> categoryBudgets;
  final BackupFilters? filters;
  final String? languageCode;
  final String? themeMode;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'appName': appName,
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'profile': profile.toJson(),
        'categoryBudgets': categoryBudgets.map((e) => e.toJson()).toList(),
        if (filters != null) 'filters': filters!.toJson(),
        if (languageCode != null) 'languageCode': languageCode,
        if (themeMode != null) 'themeMode': themeMode,
      };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupSnapshot.fromJson(Map<String, dynamic> json) {
    final version = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version < 1 || version > currentSchemaVersion) {
      throw const FormatException('Unsupported backup schema version');
    }
    if (json['appName'] != appLabel) {
      throw const FormatException('Not a RupeeRadar backup file');
    }

    final txList = (json['transactions'] as List<dynamic>? ?? [])
        .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
        .toList();
    final budgets = (json['categoryBudgets'] as List<dynamic>? ?? [])
        .map((e) => CategoryBudgetEntry.fromJson(e as Map<String, dynamic>))
        .toList();

    return BackupSnapshot(
      schemaVersion: version,
      exportedAt: DateTime.parse(json['exportedAt'] as String),
      appName: json['appName'] as String,
      transactions: txList,
      profile: BackupProfile.fromJson(
        json['profile'] as Map<String, dynamic>? ?? {},
      ),
      categoryBudgets: budgets,
      filters: json['filters'] is Map<String, dynamic>
          ? BackupFilters.fromJson(json['filters'] as Map<String, dynamic>)
          : null,
      languageCode: json['languageCode'] as String?,
      themeMode: json['themeMode'] as String?,
    );
  }

  factory BackupSnapshot.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON');
    }
    return BackupSnapshot.fromJson(decoded);
  }
}

class BackupProfile {
  const BackupProfile({
    required this.name,
    required this.email,
    this.dateOfBirthMs,
    this.setupComplete = true,
  });

  final String name;
  final String email;
  final int? dateOfBirthMs;
  final bool setupComplete;

  /// Default / empty profile — typical right after a fresh install.
  bool get isUnset =>
      (name.trim().isEmpty || name == 'RupeeRadar User') &&
      email.trim().isEmpty &&
      dateOfBirthMs == null;

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'dateOfBirthMs': dateOfBirthMs,
        'setupComplete': setupComplete,
      };

  factory BackupProfile.fromJson(Map<String, dynamic> json) => BackupProfile(
        name: json['name'] as String? ?? 'RupeeRadar User',
        email: json['email'] as String? ?? '',
        dateOfBirthMs: (json['dateOfBirthMs'] as num?)?.toInt(),
        setupComplete: json['setupComplete'] as bool? ?? true,
      );
}

class BackupFilters {
  const BackupFilters({
    required this.period,
    required this.typeFilter,
    this.source,
    this.category,
    required this.chartGranularity,
    this.selectedYear,
  });

  final PeriodFilter period;
  final TransactionTypeFilter typeFilter;
  final PaymentSource? source;
  final ExpenseCategory? category;
  final ChartGranularity chartGranularity;
  final int? selectedYear;

  Map<String, dynamic> toJson() => {
        'period': period.name,
        'typeFilter': typeFilter.name,
        'source': source?.name,
        'category': category?.name,
        'chartGranularity': chartGranularity.name,
        'selectedYear': selectedYear,
      };

  factory BackupFilters.fromJson(Map<String, dynamic> json) {
    PaymentSource? source;
    final sourceName = json['source'] as String?;
    if (sourceName != null && sourceName != 'all') {
      source = PaymentSource.values.byName(sourceName);
    }
    ExpenseCategory? category;
    final categoryName = json['category'] as String?;
    if (categoryName != null && categoryName != 'all') {
      category = ExpenseCategory.values.byName(categoryName);
    }
    return BackupFilters(
      period: PeriodFilter.values.byName(json['period'] as String),
      typeFilter: TransactionTypeFilter.values.byName(json['typeFilter'] as String),
      source: source,
      category: category,
      chartGranularity:
          ChartGranularity.values.byName(json['chartGranularity'] as String),
      selectedYear: (json['selectedYear'] as num?)?.toInt(),
    );
  }
}
