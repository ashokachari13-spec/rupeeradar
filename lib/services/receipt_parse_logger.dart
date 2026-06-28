import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_app_kind.dart';
import 'receipt_parse_result.dart';

/// Debug logging for receipt OCR → parse pipeline.
/// Filter in terminal: adb logcat -s ReceiptOCR
/// Or in `flutter run` console: search for [ReceiptOCR]
class ReceiptParseLogger {
  ReceiptParseLogger._();

  static const tag = 'ReceiptOCR';

  /// Set false to silence logs in debug builds.
  static bool enabled = kDebugMode;

  static void section(String title) {
    if (!enabled) return;
    _emit('──── $title ────');
  }

  static void info(String message) {
    if (!enabled) return;
    _emit(message);
  }

  static void warn(String message) {
    if (!enabled) return;
    _emit('⚠ $message');
  }

  static void logShareStarted(String imagePath) {
    section('1. Share received');
    info('imagePath=$imagePath');
  }

  static void logOcrDocument(OcrDocument document) {
    section('2. ML Kit OCR output');
    info('lineCount=${document.lines.length}');
    info('maxLineHeight=${document.maxLineHeight.toStringAsFixed(1)}');
    info('fullText (${document.fullText.length} chars):');
    _emitMultiline(document.fullText);
  }

  static void logOcrLines(List<OcrLine> lines, {required String label}) {
    section(label);
    if (lines.isEmpty) {
      info('(no lines)');
      return;
    }
    for (final line in lines) {
      info(
        '[${line.lineIndex}] h=${line.height.toStringAsFixed(0)} '
        'top=${line.top.toStringAsFixed(0)} | ${line.text}',
      );
    }
  }

  static void logNormalizedText(String raw, String normalized) {
    if (raw == normalized) {
      info('normalize: no changes');
      return;
    }
    section('3. After rupee/normalize cleanup');
    info('normalizedText (${normalized.length} chars):');
    _emitMultiline(normalized);
  }

  static void logAppDetection(ReceiptAppKind app, String normalizedSample) {
    section('4. App detection');
    info('detectedApp=${app.name}');
    info('textSample=${_oneLine(normalizedSample, max: 200)}');
  }

  static void logTemplateMatch({
    required ReceiptAppKind app,
    double? amount,
    String? merchant,
    required TransactionType type,
    String? transactionUid,
    required double confidence,
    String? note,
  }) {
    section('5. Template parser');
    info('app=${app.name}');
    info('amount=${amount ?? "(missing)"}');
    info('merchant=${merchant ?? "(none)"}');
    info('type=${type.name}');
    info('transactionUid=${transactionUid ?? "(none)"}');
    info('confidence=${(confidence * 100).toStringAsFixed(0)}%');
    if (note != null) info('note=$note');
  }

  static void logGenericFallback({
    required double amount,
    String? merchant,
    required TransactionType type,
    required double confidence,
  }) {
    section('5. Generic parser (no template match)');
    info('amount=$amount');
    info('merchant=${merchant ?? "(none)"}');
    info('type=${type.name}');
    info('confidence=${(confidence * 100).toStringAsFixed(0)}%');
  }

  static void logParseFailed({required String reason}) {
    section('5. Parse failed');
    warn(reason);
  }

  static void logFinalResult(ReceiptParseResult? result) {
    section('6. Final result');
    if (result == null) {
      warn('result=null');
      return;
    }
    info('app=${result.app.name}');
    info('confidence=${(result.confidence * 100).toStringAsFixed(0)}%');
    info('parseNotes=${result.parseNotes ?? "(none)"}');
    final txn = result.transaction;
    if (txn == null) {
      warn('transaction=null (user must enter manually)');
      return;
    }
    info('amount=${txn.amount}');
    info('merchant=${txn.merchant ?? "(none)"}');
    info('type=${txn.type.name}');
    info('paymentSource=${txn.paymentSource.name}');
    info('category=${txn.category.name}');
    info('transactionUid=${txn.transactionUid ?? "(none)"}');
    info('timestamp=${txn.timestamp.toIso8601String()}');
  }

  static void logError(Object error, [StackTrace? stackTrace]) {
    section('ERROR');
    warn('$error');
    if (stackTrace != null && kDebugMode) {
      _emitMultiline(stackTrace.toString());
    }
  }

  static void _emit(String message) {
    developer.log(message, name: tag);
    debugPrint('[$tag] $message');
  }

  static void _emitMultiline(String text) {
    for (final line in text.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      _emit('  | $line');
    }
  }

  static String _oneLine(String text, {int max = 120}) {
    final one = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (one.length <= max) return one;
    return '${one.substring(0, max)}...';
  }
}
