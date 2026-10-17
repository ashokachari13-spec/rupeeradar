import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/transaction.dart';
import 'notification_ingest_guard.dart';
import 'receipt_uid_extractor.dart';
import 'transaction_parser.dart';

/// Reads persisted Android notification queue and marks items processed.
class NotificationQueueService {
  NotificationQueueService._();
  static final NotificationQueueService instance = NotificationQueueService._();

  static const _methodChannel =
      MethodChannel('com.example.expense_intelligence/notifications');

  Future<List<QueuedNotification>> fetchPending() async {
    try {
      final result =
          await _methodChannel.invokeMethod<List<dynamic>>('getPendingNotifications');
      if (result == null) return [];
      return result.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        return QueuedNotification.fromMap(map);
      }).toList();
    } on PlatformException catch (e) {
      debugPrint('NotificationQueueService.fetchPending failed: $e');
      return [];
    }
  }

  Future<void> markProcessed(
    List<int> ids, {
    String status = 'processed',
  }) async {
    if (ids.isEmpty) return;
    try {
      await _methodChannel.invokeMethod<void>('markNotificationsProcessed', {
        'ids': ids,
        'status': status,
      });
    } on PlatformException catch (e) {
      debugPrint('NotificationQueueService.markProcessed failed: $e');
    }
  }
}

class QueuedNotification {
  const QueuedNotification({
    required this.queueId,
    required this.packageName,
    required this.title,
    required this.text,
    required this.postTime,
    this.bigText = '',
    this.fingerprint = '',
  });

  factory QueuedNotification.fromMap(Map<String, dynamic> map) {
    return QueuedNotification(
      queueId: (map['queueId'] as num?)?.toInt() ?? 0,
      packageName: map['packageName'] as String? ?? '',
      title: map['title'] as String? ?? '',
      text: map['text'] as String? ?? '',
      bigText: map['bigText'] as String? ?? '',
      postTime: (map['postTime'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      fingerprint: map['fingerprint'] as String? ?? '',
    );
  }

  final int queueId;
  final String packageName;
  final String title;
  final String text;
  final String bigText;
  final int postTime;
  final String fingerprint;

  Transaction? parse() {
    return NotificationPayloadParser.parse(
      title: title,
      text: text,
      packageName: packageName,
      postTime: postTime,
    );
  }
}

class NotificationPayloadParser {
  static Transaction? parse({
    required String title,
    required String text,
    required String packageName,
    required int postTime,
  }) {
    // Defense in depth: ignore RupeeRadar's own posts.
    if (packageName == 'com.example.expense_intelligence') {
      return null;
    }

    final capturedAt = DateTime.now();
    final transaction = TransactionParser.parse(
      text: text,
      title: title,
      captureChannel: CaptureChannel.notification,
      timestamp: DateTime.fromMillisecondsSinceEpoch(postTime),
      packageName: packageName,
    );
    if (transaction == null) return null;

    final enriched = TransactionParser.enrich(
      transaction.copyWith(capturedAt: capturedAt),
    );
    final withUid = enriched.transactionUid != null
        ? enriched
        : enriched.copyWith(
            transactionUid: ReceiptUidExtractor.extractTransactionUid(
              enriched.rawText,
            ),
          );

    if (NotificationIngestGuard.instance.shouldSkip(withUid)) return null;
    return withUid;
  }
}
