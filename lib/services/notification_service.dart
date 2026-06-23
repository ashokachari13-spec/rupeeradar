import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/transaction.dart';
import 'notification_queue_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _methodChannel =
      MethodChannel('com.example.expense_intelligence/notifications');
  static const _eventChannel =
      EventChannel('com.example.expense_intelligence/notification_stream');

  StreamSubscription<dynamic>? _subscription;
  final _controller = StreamController<NotificationProcessResult>.broadcast();
  final _processedQueueIds = <int>{};
  Future<void> _pendingQueueChain = Future.value();

  Stream<NotificationProcessResult> get onNotificationProcessed =>
      _controller.stream;

  /// Backward-compatible stream of successfully parsed transactions.
  Stream<Transaction> get onTransaction =>
      onNotificationProcessed.where((r) => r.transaction != null).map((r) => r.transaction!);

  Future<bool> isNotificationAccessEnabled() async {
    try {
      final result =
          await _methodChannel.invokeMethod<bool>('isNotificationAccessEnabled');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> openNotificationSettings() async {
    await _methodChannel.invokeMethod<void>('openNotificationSettings');
  }

  void startListening() {
    _subscription ??= _eventChannel.receiveBroadcastStream().listen(
      (event) async {
        if (event is! Map) return;
        final map = Map<String, dynamic>.from(event);
        await _handlePayload(map);
      },
      onError: (_) {},
    );
  }

  Future<void> processPendingQueue() {
    _pendingQueueChain = _pendingQueueChain.then((_) async {
      final pending = await NotificationQueueService.instance.fetchPending();
      for (final item in pending) {
        if (!_claimQueueId(item.queueId)) continue;
        await _processQueuedItem(item);
      }
    });
    return _pendingQueueChain;
  }

  Future<void> _handlePayload(Map<String, dynamic> map) async {
    final queueId = (map['queueId'] as num?)?.toInt();
    if (queueId != null && !_claimQueueId(queueId)) return;

    debugPrint('NotificationService: package=${map['packageName']} queueId=$queueId');

    final transaction = NotificationPayloadParser.parse(
      title: map['title'] as String? ?? '',
      text: map['text'] as String? ?? '',
      packageName: map['packageName'] as String? ?? '',
      postTime: map['postTime'] as int? ?? DateTime.now().millisecondsSinceEpoch,
    );

    if (transaction == null) {
      if (queueId != null) {
        await _markQueueId(queueId, 'rejected');
      }
      return;
    }

    _controller.add(NotificationProcessResult(transaction: transaction, queueId: queueId));

    if (queueId != null) {
      await _markQueueId(queueId, 'processed');
    }
  }

  Future<void> _processQueuedItem(QueuedNotification item) async {
    final transaction = item.parse();
    if (transaction == null) {
      await _markQueueId(item.queueId, 'rejected');
      return;
    }

    _controller.add(
      NotificationProcessResult(transaction: transaction, queueId: item.queueId),
    );
    await _markQueueId(item.queueId, 'processed');
  }

  bool _claimQueueId(int queueId) {
    if (_processedQueueIds.contains(queueId)) return false;
    _processedQueueIds.add(queueId);
    return true;
  }

  Future<void> _markQueueId(int queueId, String status) async {
    _processedQueueIds.add(queueId);
    await NotificationQueueService.instance.markProcessed([queueId], status: status);
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  void dispose() {
    stopListening();
    _controller.close();
  }
}

class NotificationProcessResult {
  const NotificationProcessResult({this.transaction, this.queueId});

  final Transaction? transaction;
  final int? queueId;
}
