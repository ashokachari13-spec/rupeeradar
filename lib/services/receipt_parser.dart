import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_app_detector.dart';
import 'receipt_app_kind.dart';
import 'receipt_parse_logger.dart';
import 'receipt_parse_result.dart';
import 'receipt_template_parser.dart';
import 'receipt_text_utils.dart';
import 'receipt_type_classifier.dart';
import 'receipt_uid_extractor.dart';
import 'recurring_detector.dart';
import 'transaction_parser.dart';

/// Parses OCR text from payment-app receipt screenshots.
class ReceiptParser {
  static const _receiptKeywords = [
    'paid', 'payment', 'successful', 'success', 'sent', 'received',
    'transfer', 'upi', 'transaction', 'debited', 'credited', 'money',
    'phonepe', 'paytm', 'gpay', 'google pay', 'google', 'tez', 'paisa',
    'bhim', 'phone pe', 'amount', 'total', 'merchant', 'vpa', 'completed', 'done',
  ];

  static ReceiptParseResult? parse(String rawOcrText) {
    return parseDocument(plainTextDocument(rawOcrText));
  }

  static ReceiptParseResult? parseDocument(OcrDocument document) {
    final ocrRawText = document.fullText.trim();
    if (ocrRawText.isEmpty) {
      ReceiptParseLogger.logParseFailed(reason: 'Empty OCR document');
      return null;
    }

    final normalized = ReceiptTextUtils.normalize(ocrRawText);
    final lines = ReceiptTextUtils.normalizeLines(document);
    ReceiptParseLogger.logNormalizedText(ocrRawText, normalized);
    ReceiptParseLogger.logOcrLines(lines, label: '3b. Normalized OCR lines');

    final app = ReceiptAppDetector.detect(normalized);
    ReceiptParseLogger.logAppDetection(app, normalized);

    final template = ReceiptTemplateParser.parse(app, lines, normalized);
    if (template != null) {
      final amountMissing = template.amount == null || template.amount! <= 0;
      final notes = amountMissing
          ? 'Matched ${app.name} receipt template — amount not detected, please enter'
          : template.amountNote != null
              ? 'Matched ${app.name} receipt template — ${template.amountNote}'
              : 'Matched ${app.name} receipt template';
      ReceiptParseLogger.logTemplateMatch(
        app: app,
        amount: template.amount,
        merchant: template.merchant,
        type: template.type,
        transactionUid: template.transactionUid,
        confidence: template.confidence,
        note: amountMissing ? 'amount missing' : null,
      );
      return _buildResult(
        ocrRawText: ocrRawText,
        normalized: normalized,
        lines: lines,
        app: app,
        amount: template.amount,
        merchant: template.merchant,
        type: template.type,
        transactionUid: template.transactionUid,
        transactionAt: template.transactionAt,
        paymentSource: template.paymentSource,
        confidence: template.confidence,
        category: template.category,
        parseNotes: notes,
        amountAlternatives: template.amountAlternatives,
      );
    }

    final generic = _parseGeneric(lines, normalized);
    if (generic == null) {
      ReceiptParseLogger.logParseFailed(
        reason: 'No template match and generic parser found no amount',
      );
      return null;
    }

    ReceiptParseLogger.logGenericFallback(
      amount: generic.amount,
      merchant: generic.merchant,
      type: generic.type,
      confidence: generic.confidence,
    );

    return _buildResult(
      ocrRawText: ocrRawText,
      normalized: normalized,
      lines: lines,
      app: app,
      amount: generic.amount,
      merchant: generic.merchant,
      type: generic.type,
      transactionUid: generic.transactionUid,
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(normalized),
      paymentSource: TransactionParser.detectPaymentSource(text: normalized),
      confidence: generic.confidence,
      parseNotes: 'Generic receipt parser',
    );
  }

  static ReceiptParseResult _buildResult({
    required String ocrRawText,
    required String normalized,
    required List<OcrLine> lines,
    required ReceiptAppKind app,
    double? amount,
    String? merchant,
    required TransactionType type,
    String? transactionUid,
    DateTime? transactionAt,
    required PaymentSource paymentSource,
    required double confidence,
    ExpenseCategory? category,
    String? parseNotes,
    List<double> amountAlternatives = const [],
  }) {
    final resolvedAmount = (amount != null && amount > 0) ? amount : 0.0;
    final txnAt = transactionAt ?? ReceiptUidExtractor.extractTransactionDateTime(normalized) ?? DateTime.now();
    final resolvedCategory = category ??
        TransactionParser.detectCategory(
          normalized,
          merchant: merchant,
          type: type,
        );
    final fingerprint = ReceiptUidExtractor.buildFingerprint(
      amount: resolvedAmount > 0 ? resolvedAmount : 1,
      type: type.name,
      merchant: merchant,
      transactionUid: transactionUid,
      transactionAt: txnAt,
    );

    final transaction = Transaction(
      id: Transaction.generateId(),
      amount: resolvedAmount,
      type: type,
      merchant: merchant,
      rawText: ocrRawText,
      captureChannel: CaptureChannel.receipt,
      paymentSource: paymentSource,
      category: resolvedCategory,
      timestamp: txnAt,
      capturedAt: DateTime.now(),
      transactionUid: transactionUid,
      receiptFingerprint: fingerprint,
      isAutoDebit: RecurringDetector.isAutoDebitText(normalized),
    );

    return ReceiptParseResult(
      transaction: transaction,
      rawOcrText: ocrRawText,
      confidence: confidence,
      app: app,
      parseNotes: parseNotes,
      amountAlternatives: amountAlternatives,
    );
  }

  static _GenericParse? _parseGeneric(List<OcrLine> lines, String normalized) {
    if (!_looksLikeReceipt(normalized)) return null;

    final amount = _extractAmountFromLines(lines, normalized);
    if (amount == null || amount <= 0) return null;

    final merchant = _extractMerchant(normalized, lines);
    final type = ReceiptTypeClassifier.classify(normalized, lines: lines);
    final transactionUid = ReceiptUidExtractor.extractTransactionUid(normalized);

    var confidence = 0.55;
    if (merchant != null) confidence += 0.1;
    if (transactionUid != null) confidence += 0.1;
    if (ReceiptTextUtils.amountWithCurrency.hasMatch(normalized)) confidence += 0.1;

    return _GenericParse(
      amount: amount,
      merchant: merchant,
      type: type,
      transactionUid: transactionUid,
      confidence: confidence.clamp(0, 0.75),
    );
  }

  static bool _looksLikeReceipt(String text) {
    final lower = text.toLowerCase();
    return _receiptKeywords.any(lower.contains) ||
        RegExp(r'(?:₹|rs\.?|inr)\s*\d', caseSensitive: false).hasMatch(text);
  }

  static double? _extractAmountFromLines(List<OcrLine> lines, String fullText) {
    return ReceiptTextUtils.pickLargestFontAmount(lines);
  }

  static String? _extractMerchant(String text, List<OcrLine> lines) {
    for (final pattern in [
      RegExp(r'(?:paid to|sent to|transfer(?:red|ring)? to)\s*[:\-]?\s*(.+)$',
          caseSensitive: false),
      RegExp(r'(?:received from|from)\s*[:\-]?\s*(.+)$', caseSensitive: false),
      RegExp(r'to:\s*(.+)$', caseSensitive: false),
    ]) {
      for (final line in lines) {
        final match = pattern.firstMatch(line.text);
        if (match != null) {
          final value = match.group(1)?.trim();
          if (value != null && value.length >= 2 && value.length <= 60) {
            return value.split(RegExp(r'\s+(?:on|via|upi|vpa)\b', caseSensitive: false)).first;
          }
        }
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].text.toLowerCase();
      if (lower.contains('paid to') || lower.contains('received from')) {
        if (i + 1 < lines.length) {
          final next = lines[i + 1].text.trim();
          if (next.length >= 2 &&
              next.length <= 60 &&
              !RegExp(r'^\d').hasMatch(next) &&
              !ReceiptTextUtils.isRejectLine(next)) {
            return next;
          }
        }
      }
    }

    return null;
  }
}

class _GenericParse {
  _GenericParse({
    required this.amount,
    this.merchant,
    required this.type,
    this.transactionUid,
    required this.confidence,
  });

  final double amount;
  final String? merchant;
  final TransactionType type;
  final String? transactionUid;
  final double confidence;
}
