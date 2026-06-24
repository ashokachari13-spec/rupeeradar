import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/sms_message.dart';
import '../models/transaction.dart';
import 'receipt_uid_extractor.dart';
import 'transaction_detector.dart';
import 'transaction_parser.dart';

class SmsService {
  SmsService._();
  static final SmsService instance = SmsService._();

  static const _methodChannel =
      MethodChannel('com.example.expense_intelligence/notifications');
  static const _eventChannel =
      EventChannel('com.example.expense_intelligence/sms_stream');

  StreamSubscription<dynamic>? _subscription;
  final _controller = StreamController<Transaction>.broadcast();

  Stream<Transaction> get onTransaction => _controller.stream;

  Future<List<SmsMessage>> getInboxSms() async {
    try {
      final result =
          await _methodChannel.invokeMethod<List<dynamic>>('getInboxSms');
      if (result == null) return [];

      return result.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        return SmsMessage(
          address: map['address'] as String?,
          body: map['body'] as String?,
          date: (map['date'] as num?)?.toInt(),
        );
      }).toList();
    } on PlatformException {
      return [];
    }
  }

  void startListening() {
    _subscription ??= _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is! Map) return;
        final map = Map<String, dynamic>.from(event);
        final transaction = _parseIncoming(map);
        if (transaction != null) {
          _controller.add(transaction);
        }
      },
      onError: (_) {},
    );
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  Transaction? parseMessage(SmsMessage sms) {
    return _parseIncoming({
      'address': sms.address,
      'body': sms.body,
      'date': sms.date,
    });
  }

  Transaction? _parseIncoming(Map<String, dynamic> map) {
    final body = map['body'] as String? ?? '';
    if (body.trim().isEmpty) return null;
    if (!TransactionDetector.isTransactionText(
      text: body,
      channel: CaptureChannel.sms,
      sender: map['address'] as String?,
    )) {
      return null;
    }

    final postTime = map['date'] as int? ?? DateTime.now().millisecondsSinceEpoch;
    final capturedAt = DateTime.now();
    final transaction = TransactionParser.parse(
      text: body,
      captureChannel: CaptureChannel.sms,
      timestamp: DateTime.fromMillisecondsSinceEpoch(postTime),
      sender: map['address'] as String?,
    );
    if (transaction == null) {
      if (kDebugMode) {
        final amount = TransactionParser.extractAmount(body);
        debugPrint(
          '[SmsService] parse failed sender=${map['address']} '
          'amountExtracted=$amount body=${body.length > 120 ? '${body.substring(0, 120)}...' : body}',
        );
      }
      return null;
    }

    final enriched = TransactionParser.enrich(
      transaction.copyWith(capturedAt: capturedAt),
    );
    return enriched.transactionUid != null
        ? enriched
        : enriched.copyWith(
            transactionUid: ReceiptUidExtractor.extractTransactionUid(
              enriched.rawText,
            ),
          );
  }

  void dispose() {
    stopListening();
    _controller.close();
  }
}
