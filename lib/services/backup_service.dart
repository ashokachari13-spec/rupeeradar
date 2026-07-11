import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_language.dart';
import '../models/backup_snapshot.dart';
import '../models/period_filter.dart';
import 'category_threshold_service.dart';
import 'filter_preferences_service.dart';
import 'locale_service.dart';
import 'profile_service.dart';
import 'theme_service.dart';
import 'transaction_repository.dart';

/// Builds and applies local backup snapshots. Does not talk to Google Drive.
class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  static const _lastBackupAtKey = 'drive_backup_last_at';
  static const _lastBackupAccountKey = 'drive_backup_last_account';

  DateTime? _lastBackupAt;
  String? _lastBackupAccount;

  DateTime? get lastBackupAt => _lastBackupAt;
  String? get lastBackupAccount => _lastBackupAccount;

  Future<void> loadMeta() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastBackupAtKey);
    _lastBackupAt = raw == null ? null : DateTime.tryParse(raw);
    _lastBackupAccount = prefs.getString(_lastBackupAccountKey);
  }

  Future<void> recordSuccessfulBackup({required String accountEmail}) async {
    _lastBackupAt = DateTime.now();
    _lastBackupAccount = accountEmail;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBackupAtKey, _lastBackupAt!.toIso8601String());
    await prefs.setString(_lastBackupAccountKey, accountEmail);
  }

  BackupSnapshot buildSnapshot() {
    final profile = ProfileService.instance;
    final filters = FilterPreferencesService.instance;
    final theme = ThemeService.instance;
    final locale = LocaleService.instance;

    return BackupSnapshot(
      schemaVersion: BackupSnapshot.currentSchemaVersion,
      exportedAt: DateTime.now(),
      appName: BackupSnapshot.appLabel,
      transactions: List.of(TransactionRepository.instance.transactions),
      profile: BackupProfile(
        name: profile.name,
        email: profile.email,
        dateOfBirthMs: profile.dateOfBirth?.millisecondsSinceEpoch,
        setupComplete: profile.isSetupComplete,
      ),
      categoryBudgets: List.of(CategoryThresholdService.instance.entries),
      filters: BackupFilters(
        period: filters.periodFilter,
        typeFilter: filters.typeFilter,
        source: filters.sourceFilter,
        category: filters.categoryFilter,
        chartGranularity: filters.chartGranularity,
        selectedYear:
            filters.periodFilter == PeriodFilter.year ? filters.selectedYear : null,
      ),
      languageCode: locale.language.code,
      themeMode: switch (theme.themeMode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
  }

  /// Replaces local user data with [snapshot]. PIN / app lock are not restored.
  Future<void> restoreSnapshot(BackupSnapshot snapshot) async {
    await TransactionRepository.instance.replaceFromBackup(snapshot.transactions);

    final dob = snapshot.profile.dateOfBirthMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(snapshot.profile.dateOfBirthMs!);
    await ProfileService.instance.restoreFromBackup(
      name: snapshot.profile.name,
      email: snapshot.profile.email,
      dateOfBirth: dob,
      setupComplete: snapshot.profile.setupComplete,
    );

    await CategoryThresholdService.instance
        .replaceFromBackup(snapshot.categoryBudgets);

    final filters = snapshot.filters;
    if (filters != null) {
      await FilterPreferencesService.instance.restoreFromBackup(
        period: filters.period,
        typeFilter: filters.typeFilter,
        source: filters.source,
        category: filters.category,
        chartGranularity: filters.chartGranularity,
        selectedYear: filters.selectedYear,
      );
    }

    if (snapshot.languageCode != null) {
      await LocaleService.instance
          .setLanguage(AppLanguage.fromCode(snapshot.languageCode));
    }

    if (snapshot.themeMode != null) {
      final mode = switch (snapshot.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      await ThemeService.instance.setThemeMode(mode);
    }
  }
}
