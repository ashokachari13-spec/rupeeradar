import 'dart:async';

import 'package:flutter/services.dart';

import '../models/transaction.dart';
import 'receipt_ingest_guard.dart';
import 'receipt_ocr_service.dart';
import 'receipt_parse_logger.dart';
import 'receipt_parse_result.dart';
import 'transaction_parser.dart';

class ShareIntentService {
  ShareIntentService._();
  static final ShareIntentService instance = ShareIntentService._();

  static const _channel =
      MethodChannel('com.example.expense_intelligence/share');

  final _controller = StreamController<ShareParseResult>.broadcast();
  bool _handlingShare = false;

  Stream<ShareParseResult> get onShareReceived => _controller.stream;

  void initialize() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onShareText':
          final text = call.arguments as String? ?? '';
          await _handleText(text);
          break;
        case 'onShareStarted':
          ReceiptIngestGuard.instance.beginShareProcessing();
          break;
        case 'onShareImage':
          final path = call.arguments as String? ?? '';
          ReceiptIngestGuard.instance.beginShareProcessing();
          await _handleImage(path);
          break;
        case 'onShareError':
          final message = call.arguments as String? ?? 'Share failed';
          ReceiptIngestGuard.instance.endShareProcessing();
          _controller.add(ShareParseResult.failed(message));
          break;
      }
    });
    _channel.invokeMethod<void>('getInitialShare');
  }

  Future<void> _handleText(String text) async {
    if (_handlingShare) return;
    if (text.trim().isEmpty) {
      _controller.add(const ShareParseResult.failed('No text found in shared content'));
      return;
    }

    final transaction = TransactionParser.parse(
      text: text,
      captureChannel: CaptureChannel.receipt,
      timestamp: DateTime.now(),
    );

    if (transaction != null) {
      _controller.add(ShareParseResult.success(
        transaction.copyWith(capturedAt: DateTime.now()),
      ));
    } else {
      _controller.add(const ShareParseResult.failed(
        'Could not parse transaction from shared text. Try sharing the payment success screenshot instead.',
      ));
    }
  }

  Future<void> _handleImage(String path) async {
    if (path.isEmpty) {
      _controller.add(const ShareParseResult.failed(
        'Could not read the shared image. Try sharing the screenshot again.',
      ));
      return;
    }

    if (_handlingShare) return;
    _handlingShare = true;

    try {
      ReceiptParseLogger.section('0. Share image handler');
      ReceiptParseLogger.info('path=$path');
      final parseResult = await ReceiptOcrService.instance.parseReceiptImage(path);
      if (parseResult == null || parseResult.rawOcrText.trim().isEmpty) {
        ReceiptParseLogger.warn('Opening review sheet with empty OCR');
        _finishShare();
        _controller.add(const ShareParseResult.failed(
          'Could not read text from screenshot. Open the payment success screen and share again.',
        ));
        return;
      }

      _controller.add(ShareParseResult.review(parseResult));
    } catch (e, st) {
      ReceiptParseLogger.logError(e, st);
      _finishShare();
      _controller.add(ShareParseResult.failed('Failed to parse receipt: $e'));
    }
  }

  void completeImageShare() {
    _finishShare();
  }

  void _finishShare() {
    _handlingShare = false;
    ReceiptIngestGuard.instance.endShareProcessing();
  }

  void dispose() {
    _controller.close();
  }
}

class ShareParseResult {
  const ShareParseResult._({
    this.transaction,
    this.error,
    this.receiptParseResult,
    this.fromImage = false,
  });

  const ShareParseResult.success(Transaction transaction)
      : this._(transaction: transaction);

  const ShareParseResult.failed(String message) : this._(error: message);

  const ShareParseResult.review(ReceiptParseResult result)
      : this._(receiptParseResult: result, fromImage: true);

  final Transaction? transaction;
  final String? error;
  final ReceiptParseResult? receiptParseResult;
  final bool fromImage;

  bool get isSuccess => transaction != null;
  bool get needsReview => fromImage && receiptParseResult != null;
}
