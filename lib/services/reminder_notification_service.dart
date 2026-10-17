import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';

/// Schedules local notifications for borrow/lend (and other) reminders.
class ReminderNotificationService {
  ReminderNotificationService._();
  static final ReminderNotificationService instance =
      ReminderNotificationService._();

  static const _channelId = 'borrow_lend_reminders';
  static const _channelName = 'Borrow & Lend reminders';
  static const _channelDescription = 'Reminders for money you borrowed or lent';

  static const _ackChannelId = 'capture_acknowledgements';
  static const _ackChannelName = 'Capture acknowledgements';
  static const _ackChannelDescription =
      'Confirms when RupeeRadar has tracked a payment';

  static final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );

    await _android?.requestNotificationsPermission();
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      ),
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _ackChannelId,
        _ackChannelName,
        description: _ackChannelDescription,
        importance: Importance.defaultImportance,
      ),
    );

    _ready = true;
  }

  int _notifId(String transactionId) => transactionId.hashCode & 0x7fffffff;

  int _ackNotifId(String transactionId) =>
      ('ack_$transactionId'.hashCode) & 0x7fffffff;

  /// Soft confirmation after auto-capture.
  /// Own-package posts are ignored by the Android notification listener so
  /// this cannot create a duplicate transaction.
  Future<void> showCaptureAck(Transaction txn) async {
    try {
      await initialize();
      final kind = txn.isCredit ? 'Received' : 'Tracked';
      final merchant = (txn.merchant ?? '').trim();
      final body = [
        _money.format(txn.amount),
        if (merchant.isNotEmpty) merchant,
        txn.paymentSource.label,
        txn.category.label,
      ].join(' · ');

      await _plugin.show(
        _ackNotifId(txn.id),
        'RupeeRadar · $kind',
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _ackChannelId,
            _ackChannelName,
            channelDescription: _ackChannelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.status,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e, st) {
      debugPrint('Capture ack failed: $e\n$st');
    }
  }

  /// Wall-clock time in the app timezone (what the user picked in the picker).
  tz.TZDateTime _toTz(DateTime when) => tz.TZDateTime(
        tz.local,
        when.year,
        when.month,
        when.day,
        when.hour,
        when.minute,
        when.second,
      );

  Future<AndroidScheduleMode> _scheduleMode() async {
    final canExact = await _android?.canScheduleExactNotifications() ?? false;
    if (canExact) return AndroidScheduleMode.exactAllowWhileIdle;

    await _android?.requestExactAlarmsPermission();
    final granted = await _android?.canScheduleExactNotifications() ?? false;
    if (granted) return AndroidScheduleMode.exactAllowWhileIdle;

    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> scheduleForTransaction(Transaction txn) async {
    await initialize();
    final when = txn.reminderAt;
    if (when == null) {
      await cancelForTransaction(txn.id);
      return;
    }
    if (!when.isAfter(DateTime.now())) {
      debugPrint('Reminder in the past — skipping schedule');
      return;
    }

    final title = txn.category.isBorrowOrLend
        ? '${txn.category.label} reminder'
        : 'Payment reminder';
    final body = [
      if (txn.merchant != null && txn.merchant!.isNotEmpty) txn.merchant!,
      '₹${txn.amount.toStringAsFixed(txn.amount.truncateToDouble() == txn.amount ? 0 : 2)}',
      if (txn.category.isBorrowOrLend)
        'Follow up on this ${txn.category.label.toLowerCase()}',
    ].join(' · ');

    final scheduled = _toTz(when);
    final mode = await _scheduleMode();

    try {
      await _plugin.zonedSchedule(
        _notifId(txn.id),
        title,
        body,
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      debugPrint(
        'Reminder scheduled id=${_notifId(txn.id)} at $scheduled mode=$mode',
      );
    } catch (e, st) {
      debugPrint('Failed to schedule reminder: $e\n$st');
      rethrow;
    }
  }

  Future<void> cancelForTransaction(String transactionId) async {
    await initialize();
    await _plugin.cancel(_notifId(transactionId));
  }
}
