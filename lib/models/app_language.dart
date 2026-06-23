import 'package:flutter/material.dart';

enum AppLanguage {
  english('en', 'English'),
  telugu('te', 'తెలుగు'),
  kannada('kn', 'ಕನ್ನಡ'),
  tamil('ta', 'தமிழ்'),
  malayalam('ml', 'മലയാളം'),
  hindi('hi', 'हिन्दी'),
  marathi('mr', 'मराठी');

  const AppLanguage(this.code, this.label);

  final String code;
  final String label;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.english,
    );
  }

  static List<Locale> get supportedLocales =>
      AppLanguage.values.map((lang) => lang.locale).toList();
}
