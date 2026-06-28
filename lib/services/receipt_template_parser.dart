import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_app_kind.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';
import 'google_pay_receipt_rules.dart';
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
  });

  final double? amount;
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
    final isCredit = RegExp(r'money\s+received', caseSensitive: false).hasMatch(fullText);

    final amount = isCredit
        ? (ReceiptTextUtils.amountNearLabel(
              lines,
              RegExp(r'money\s+received', caseSensitive: false),
              searchLines: 4,
            ) ??
            ReceiptTextUtils.pickLargestFontAmount(
              lines,
              allowLine: (line) =>
                  !RegExp(r'rupees\s+.+\s+only', caseSensitive: false).hasMatch(line.text),
            ))
        : (ReceiptTextUtils.amountNearLabel(
              lines,
              RegExp(r'paid\s+successfully', caseSensitive: false),
            ) ??
            ReceiptTextUtils.pickLargestFontAmount(
              lines,
              allowLine: (line) =>
                  !RegExp(r'rupees\s+.+\s+only', caseSensitive: false).hasMatch(line.text),
            ));
    final type = isCredit ? TransactionType.credit : TransactionType.debit;

    final String? merchant;
    if (isCredit) {
      merchant = ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'from:\s*([^\n]+)', caseSensitive: false),
          ) ??
          ReceiptTextUtils.lineAfterLabel(
            lines,
            RegExp(r'^from:\s*(.*)$', caseSensitive: false),
          ) ??
          ReceiptTextUtils.lineAfterLabel(
            lines,
            RegExp(r'^from\b', caseSensitive: false),
          );
    } else {
      merchant = ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'to:\s*([^\n]+)', caseSensitive: false),
          ) ??
          ReceiptTextUtils.lineAfterLabel(
            lines,
            RegExp(r'^to:\s*(.*)$', caseSensitive: false),
          ) ??
          ReceiptTextUtils.lineAfterLabel(
            lines,
            RegExp(r'^to\b', caseSensitive: false),
          );
    }

    final uid = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'upi\s+ref\s+no[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = isCredit ? 0.86 : 0.84;
    if (cleanMerchant != null) confidence += 0.08;
    if (uid != null) confidence += 0.05;
    if (amount == null) confidence = (confidence * 0.75).clamp(0, 0.84);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
      paymentSource: PaymentSource.paytm,
      confidence: confidence.clamp(0, 1),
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

    final amount = PhonePeReceiptRules.strictAmount(lines, type);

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
    if (amount == null) confidence = (confidence * 0.75).clamp(0, 0.84);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: PhonePeReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.phonePe,
      confidence: confidence.clamp(0, 1),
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

    final amount = GooglePayReceiptRules.strictAmount(lines, type);

    final merchant = GooglePayReceiptRules.strictMerchant(lines, type);
    final uid = GooglePayReceiptRules.strictUid(fullText, lines);

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = type == TransactionType.credit ? 0.90 : 0.92;
    if (cleanMerchant != null) confidence += 0.06;
    if (uid != null) confidence += 0.02;
    if (amount == null) confidence = (confidence * 0.75).clamp(0, 0.84);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: GooglePayReceiptRules.strictTimestamp(fullText),
      paymentSource: PaymentSource.googlePay,
      confidence: confidence.clamp(0, 1),
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  static TemplateParseMatch? _parseBhim(List<OcrLine> lines, String fullText) {
    final amount = ReceiptTextUtils.amountNearLabel(
          lines,
          RegExp(r'paid\s+to', caseSensitive: false),
          searchLines: 3,
        ) ??
        ReceiptTextUtils.pickLargestFontAmount(
          lines,
          requireCurrency: true,
        );

    final merchant = ReceiptTextUtils.lineAfterLabel(
          lines,
          RegExp(r'^banking\s+name\b', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'banking\s+name[:\s]*([^\n]+)', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'paid\s+to\s+([^\n₹]+)', caseSensitive: false),
        );

    String? uid = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'transaction\s+id[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );
    if (uid == null) {
      final idIndex = lines.indexWhere(
        (l) => RegExp(r'^transaction\s+id\b', caseSensitive: false).hasMatch(l.text.trim()),
      );
      if (idIndex >= 0 && idIndex + 1 < lines.length) {
        final next = lines[idIndex + 1].text.trim();
        if (ReceiptTextUtils.isBareReferenceNumber(next)) uid = next;
      }
    }

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = 0.88;
    if (cleanMerchant != null) confidence += 0.07;
    if (uid != null) confidence += 0.05;
    if (amount == null) confidence = (confidence * 0.75).clamp(0, 0.84);

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: TransactionType.debit,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
      paymentSource: PaymentSource.bhimUpi,
      confidence: confidence.clamp(0, 1),
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: TransactionType.debit,
      ),
    );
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
