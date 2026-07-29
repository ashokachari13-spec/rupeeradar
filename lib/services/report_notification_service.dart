import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/period_filter.dart';
import 'notification_preferences_service.dart';
import 'profile_service.dart';
import 'reminder_notification_service.dart';
import 'transaction_repository.dart';

/// Schedules periodic spending report notifications (weekly / monthly / quarterly).
class ReportNotificationService {
  ReportNotificationService._();
  static final ReportNotificationService instance = ReportNotificationService._();

  static const _channelId = 'spending_reports';
  static const _channelName = 'Spending reports';
  static const _channelDescription =
      'Weekly, monthly, and quarterly spending summaries';

  static const _weeklyId = 910001;
  static const _monthlyId = 910002;
  static const _quarterlyId = 910003;

  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> initialize() async {
    await ReminderNotificationService.instance.initialize();
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.defaultImportance,
      ),
    );
  }

  Future<void> syncSchedules() async {
    await initialize();
    final prefs = NotificationPreferencesService.instance;

    if (prefs.weeklyReport) {
      await _schedule(
        id: _weeklyId,
        title: 'Weekly spending report',
        when: _nextWeekly(),
        period: PeriodFilter.week,
        repeat: DateTimeComponents.dayOfWeekAndTime,
      );
    } else {
      await _plugin.cancel(_weeklyId);
    }

    if (prefs.monthlyReport) {
      await _schedule(
        id: _monthlyId,
        title: 'Monthly spending report',
        when: _nextMonthly(),
        period: PeriodFilter.month,
        repeat: DateTimeComponents.dayOfMonthAndTime,
      );
    } else {
      await _plugin.cancel(_monthlyId);
    }

    if (prefs.quarterlyReport) {
      await _schedule(
        id: _quarterlyId,
        title: 'Quarterly spending report',
        when: _nextQuarterly(),
        period: PeriodFilter.quarter,
        repeat: null,
      );
    } else {
      await _plugin.cancel(_quarterlyId);
    }
  }

  Future<void> _schedule({
    required int id,
    required String title,
    required DateTime when,
    required PeriodFilter period,
    required DateTimeComponents? repeat,
  }) async {
    final prefs = NotificationPreferencesService.instance;
    final body = _buildBody(period);
    final deliveryNote = prefs.delivery == ReportDeliveryChannel.email
        ? _emailSuffix()
        : ' · In-app report';

    final scheduled = tz.TZDateTime(
      tz.local,
      when.year,
      when.month,
      when.day,
      when.hour,
      when.minute,
      when.second,
    );

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        '$body$deliveryNote',
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeat,
      );
      debugPrint('Report scheduled id=$id at $scheduled');
    } catch (e, st) {
      debugPrint('Failed to schedule report $id: $e\n$st');
    }
  }

  String _emailSuffix() {
    final email = ProfileService.instance.email.trim();
    if (email.isEmpty) {
      return ' · Email (add email in Profile)';
    }
    return ' · Email to $email';
  }

  String _buildBody(PeriodFilter period) {
    final repo = TransactionRepository.instance;
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final spent = repo.totalDebit(period: period);
    final received = repo.totalCredit(period: period);
    return 'Spent ${currency.format(spent)} · Received ${currency.format(received)}';
  }

  DateTime _nextWeekly() {
    final now = DateTime.now();
    var candidate = DateTime(now.year, now.month, now.day, 9);
    final daysUntilMonday = (DateTime.monday - candidate.weekday + 7) % 7;
    candidate = candidate.add(Duration(days: daysUntilMonday));
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  DateTime _nextMonthly() {
    final now = DateTime.now();
    var candidate = DateTime(now.year, now.month, 1, 9);
    if (!candidate.isAfter(now)) {
      candidate = DateTime(now.year, now.month + 1, 1, 9);
    }
    return candidate;
  }

  DateTime _nextQuarterly() {
    final now = DateTime.now();
    final quarterMonth = ((now.month - 1) ~/ 3) * 3 + 1;
    var candidate = DateTime(now.year, quarterMonth, 1, 9);
    if (!candidate.isAfter(now)) {
      candidate = DateTime(now.year, quarterMonth + 3, 1, 9);
    }
    return candidate;
  }
}
