import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_amount_resolver.dart';
import 'receipt_app_kind.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';
import 'bhim_receipt_rules.dart';
import 'google_pay_receipt_rules.dart';
import 'paytm_receipt_rules.dart';
import 'phone_pe_receipt_rules.dart';
import 'transaction_parser.dart';

/// Fields extracted by an app-specific receipt template.
class TemplateParseMatch {
  const TemplateParseMatch({
    this.amount,
    this.merchant,
    required this.type,
    this.transactionUid,
    this.transactionAt,
    required this.paymentSource,
    required this.confidence,
    required this.category,
    this.amountAlternatives = const [],
    this.amountNote,
  });

  final double? amount;

  /// Other plausible amounts when OCR could not settle the value (₹ vs 7).
  final List<double> amountAlternatives;
  final String? amountNote;
  final String? merchant;
  final TransactionType type;
  final String? transactionUid;
  final DateTime? transactionAt;
  final PaymentSource paymentSource;
  final double confidence;
  final ExpenseCategory category;
}

class ReceiptTemplateParser {
  static TemplateParseMatch? parse(
    ReceiptAppKind app,
    List<OcrLine> lines,
    String fullText,
  ) {
    return switch (app) {
      ReceiptAppKind.paytm => _parsePaytm(lines, fullText),
      ReceiptAppKind.phonePe => _parsePhonePe(lines, fullText),
      ReceiptAppKind.googlePay => _parseGooglePay(lines, fullText),
      ReceiptAppKind.bhim => _parseBhim(lines, fullText),
      ReceiptAppKind.unknown => null,
    };
  }

  static TemplateParseMatch? _parsePaytm(List<OcrLine> lines, String fullText) {
    final type = PaytmReceiptRules.strictType(lines);
    if (type == null) return null;

    final resolved = PaytmReceiptRules.strictAmount(lines, type, fullText);
    final amount = resolved.amount;
    final merchant = PaytmReceiptRules.strictMerchant(lines, type);
    final uid = PaytmReceiptRules.strictUid(fullText, lines);

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = type == TransactionType.credit ? 0.90 : 0.88;
    if (cleanMerchant != null) confidence += 0.06;
    if (uid != null) confidence += 0.04;
    confidence = _applyAmountConfidence(confidence, resolved);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: PaytmReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.paytm,
      confidence: confidence.clamp(0, 1),
      amountAlternatives: resolved.alternatives,
      amountNote: resolved.note,
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  static TemplateParseMatch? _parsePhonePe(List<OcrLine> lines, String fullText) {
    final type = PhonePeReceiptRules.strictType(lines);
    if (type == null) return null;

    final resolved = PhonePeReceiptRules.strictAmount(lines, type);
    final amount = resolved.amount;

    var merchant = PhonePeReceiptRules.strictMerchant(lines, type);
    if (type == TransactionType.credit) {
      if (merchant == null || _looksGarbledPersonName(merchant)) {
        merchant = _extractPhonePeCreditSender(lines, fullText);
      }
    }

    final uid = PhonePeReceiptRules.strictUid(fullText);

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = type == TransactionType.credit ? 0.92 : 0.90;
    if (cleanMerchant != null) confidence += 0.06;
    if (uid != null) confidence += 0.02;
    confidence = _applyAmountConfidence(confidence, resolved);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: PhonePeReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.phonePe,
      confidence: confidence.clamp(0, 1),
      amountAlternatives: resolved.alternatives,
      amountNote: resolved.note,
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  static TemplateParseMatch? _parseGooglePay(List<OcrLine> lines, String fullText) {
    final type = GooglePayReceiptRules.strictType(lines);
    if (type == null) return null;

    final resolved = GooglePayReceiptRules.strictAmount(lines, type);
    final amount = resolved.amount;

    final merchant = GooglePayReceiptRules.strictMerchant(lines, type);
    final uid = GooglePayReceiptRules.strictUid(fullText, lines);

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = type == TransactionType.credit ? 0.90 : 0.92;
    if (cleanMerchant != null) confidence += 0.06;
    if (uid != null) confidence += 0.02;
    confidence = _applyAmountConfidence(confidence, resolved);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: GooglePayReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.googlePay,
      confidence: confidence.clamp(0, 1),
      amountAlternatives: resolved.alternatives,
      amountNote: resolved.note,
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  static TemplateParseMatch? _parseBhim(List<OcrLine> lines, String fullText) {
    final type = BhimReceiptRules.strictType(lines, fullText);
    if (type == null) return null;

    final resolved = BhimReceiptRules.strictAmount(lines, type);
    final amount = resolved.amount;
    final merchant = BhimReceiptRules.strictMerchant(lines, type);
    final uid = BhimReceiptRules.strictUid(fullText, lines);

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = type == TransactionType.credit ? 0.90 : 0.88;
    if (cleanMerchant != null) confidence += 0.06;
    if (uid != null) confidence += 0.04;
    confidence = _applyAmountConfidence(confidence, resolved);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: BhimReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.bhimUpi,
      confidence: confidence.clamp(0, 1),
      amountAlternatives: resolved.alternatives,
      amountNote: resolved.note,
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  /// Template layout match is not the same as a trustworthy amount: cap
  /// confidence whenever the amount is missing, ambiguous or unconfirmed so
  /// the review sheet asks the user to check it.
  static double _applyAmountConfidence(double confidence, AmountResolution resolved) {
    if (resolved.amount == null) return (confidence * 0.75).clamp(0, 0.84);
    if (resolved.isAmbiguous) return confidence.clamp(0, 0.7);
    if (resolved.note != null) return confidence.clamp(0, 0.8);
    return confidence;
  }

  static String? _extractPhonePeCreditSender(List<OcrLine> lines, String fullText) {
    final bankingName = ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'banking\s+name\s*:?\s*([^\n]+)', caseSensitive: false),
        ) ??
        ReceiptTextUtils.lineAfterLabel(
          lines,
          RegExp(r'banking\s+name\s*:?\s*(.+)$', caseSensitive: false),
        );

    final receivedFromIndex = lines.indexWhere(
      (l) => RegExp(r'^received\s+from\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    String? displayName;
    if (receivedFromIndex >= 0) {
      for (var i = receivedFromIndex + 1;
          i < lines.length && i <= receivedFromIndex + 3;
          i++) {
        final name = lines[i].text.trim();
        if (name.length >= 2 &&
            !PhonePeReceiptRules.lineLooksLikeAmount(name) &&
            !name.contains('@') &&
            !RegExp(r'^\+?\d{10,}$').hasMatch(name.replaceAll(RegExp(r'[\s-]'), '')) &&
            !ReceiptTextUtils.isRejectLine(name)) {
          displayName = name;
          break;
        }
      }
    }

    if (displayName != null && !_looksGarbledPersonName(displayName)) {
      return displayName;
    }
    if (bankingName != null && bankingName.trim().length >= 2) {
      return bankingName.trim();
    }
    return displayName ??
        ReceiptTextUtils.lineAfterLabel(
          lines,
          RegExp(r'^received\s+from\b', caseSensitive: false),
        );
  }

  /// OCR sometimes glues digits to a name (e.g. "Ganesh 10d" from ₹2 near the header).
  static bool _looksGarbledPersonName(String name) {
    if (RegExp(r'\d{1,3}[a-zA-Z]{1,2}$').hasMatch(name.trim())) return true;
    if (RegExp(r'\s+\d{1,2}$').hasMatch(name.trim())) return true;
    return false;
  }

  static String? _cleanMerchant(String? raw) {
    if (raw == null) return null;
    var value = raw.trim();
    value = value.split(RegExp(r'\s+(?:on|via|upi|vpa)\b', caseSensitive: false)).first;
    value = value.split('•').first.trim();
    value = value.split(RegExp(r'\s+google\s+pay\b', caseSensitive: false)).first.trim();
    if (value.length < 2 || value.length > 60) return null;
    if (value.contains('@')) return null;
    return value;
  }
}
