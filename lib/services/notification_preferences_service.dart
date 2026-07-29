import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReportDeliveryChannel { inApp, email }

enum ReportCadence { off, weekly, monthly, quarterly }

/// User preferences for sending report notifications.
class NotificationPreferencesService extends ChangeNotifier {
  NotificationPreferencesService._();
  static final NotificationPreferencesService instance =
      NotificationPreferencesService._();

  static const _weeklyKey = 'notif_report_weekly';
  static const _monthlyKey = 'notif_report_monthly';
  static const _quarterlyKey = 'notif_report_quarterly';
  static const _deliveryKey = 'notif_report_delivery';

  bool _weeklyReport = false;
  bool _monthlyReport = false;
  bool _quarterlyReport = false;
  ReportDeliveryChannel _delivery = ReportDeliveryChannel.inApp;

  bool get weeklyReport => _weeklyReport;
  bool get monthlyReport => _monthlyReport;
  bool get quarterlyReport => _quarterlyReport;
  ReportDeliveryChannel get delivery => _delivery;

  bool get anyReportEnabled =>
      _weeklyReport || _monthlyReport || _quarterlyReport;

  ReportCadence get cadence {
    if (_weeklyReport) return ReportCadence.weekly;
    if (_monthlyReport) return ReportCadence.monthly;
    if (_quarterlyReport) return ReportCadence.quarterly;
    return ReportCadence.off;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _weeklyReport = prefs.getBool(_weeklyKey) ?? false;
    _monthlyReport = prefs.getBool(_monthlyKey) ?? false;
    _quarterlyReport = prefs.getBool(_quarterlyKey) ?? false;
    final raw = prefs.getString(_deliveryKey);
    _delivery = raw == ReportDeliveryChannel.email.name
        ? ReportDeliveryChannel.email
        : ReportDeliveryChannel.inApp;
    notifyListeners();
  }

  Future<void> setWeeklyReport(bool value) async {
    _weeklyReport = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_weeklyKey, value);
    notifyListeners();
  }

  Future<void> setMonthlyReport(bool value) async {
    _monthlyReport = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_monthlyKey, value);
    notifyListeners();
  }

  Future<void> setQuarterlyReport(bool value) async {
    _quarterlyReport = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_quarterlyKey, value);
    notifyListeners();
  }

  Future<void> setCadence(ReportCadence value) async {
    _weeklyReport = value == ReportCadence.weekly;
    _monthlyReport = value == ReportCadence.monthly;
    _quarterlyReport = value == ReportCadence.quarterly;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_weeklyKey, _weeklyReport);
    await prefs.setBool(_monthlyKey, _monthlyReport);
    await prefs.setBool(_quarterlyKey, _quarterlyReport);
    notifyListeners();
  }

  Future<void> setDelivery(ReportDeliveryChannel value) async {
    _delivery = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deliveryKey, value.name);
    notifyListeners();
  }
}
