import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_app_kind.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';
import 'transaction_parser.dart';

/// Fields extracted by an app-specific receipt template.
class TemplateParseMatch {
  const TemplateParseMatch({
    required this.amount,
    this.merchant,
    required this.type,
    this.transactionUid,
    this.transactionAt,
    required this.paymentSource,
    required this.confidence,
    required this.category,
  });

  final double amount;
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
    final amount = ReceiptTextUtils.amountNearLabel(
          lines,
          RegExp(r'paid\s+successfully', caseSensitive: false),
        ) ??
        ReceiptTextUtils.pickLargestFontAmount(
          lines,
          allowLine: (line) =>
              !RegExp(r'rupees\s+.+\s+only', caseSensitive: false).hasMatch(line.text),
        );
    if (amount == null) return null;

    final merchant = ReceiptTextUtils.firstMatch(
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

    final uid = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'upi\s+ref\s+no[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = 0.84;
    if (cleanMerchant != null) confidence += 0.08;
    if (uid != null) confidence += 0.05;

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: TransactionType.debit,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
      paymentSource: PaymentSource.paytm,
      confidence: confidence.clamp(0, 1),
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: TransactionType.debit,
      ),
    );
  }

  static TemplateParseMatch? _parsePhonePe(List<OcrLine> lines, String fullText) {
    final paidToIndex = lines.indexWhere(
      (l) => RegExp(r'^paid\s+to\b', caseSensitive: false).hasMatch(l.text.trim()),
    );

    double? amount;
    String? merchant;

    if (paidToIndex >= 0) {
      for (var i = paidToIndex; i < (paidToIndex + 4).clamp(0, lines.length); i++) {
        final line = lines[i];
        final lineAmount = ReceiptTextUtils.amountFromLine(line.text);
        if (lineAmount != null && amount == null) amount = lineAmount;

        if (i == paidToIndex + 1) {
          final name = line.text.trim();
          if (name.length >= 2 &&
              ReceiptTextUtils.amountFromLine(name) == null &&
              !line.text.contains('@')) {
            merchant = name;
          }
        }
      }
    }

    amount ??= ReceiptTextUtils.pickLargestFontAmount(
      lines,
      allowLine: (line) =>
          !RegExp(r'debited\s+from', caseSensitive: false).hasMatch(line.text),
    );
    if (amount == null) return null;

    merchant ??= ReceiptTextUtils.lineAfterLabel(
      lines,
      RegExp(r'^paid\s+to\b', caseSensitive: false),
    );

    final uid = ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'utr[:\s#-]*([0-9]{8,})', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(
            r'phonepe\s+transaction\s+id[:\s#-]*([A-Za-z0-9]{8,})',
            caseSensitive: false,
          ),
        );

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = 0.86;
    if (cleanMerchant != null) confidence += 0.08;
    if (uid != null) confidence += 0.05;
    if (paidToIndex >= 0) confidence += 0.03;

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: TransactionType.debit,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
      paymentSource: PaymentSource.phonePe,
      confidence: confidence.clamp(0, 1),
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: TransactionType.debit,
      ),
    );
  }

  static TemplateParseMatch? _parseGooglePay(List<OcrLine> lines, String fullText) {
    final lower = fullText.toLowerCase();
    final isCredit = _isGooglePayCredit(lower);
    final isDebit = !isCredit;

    final amount = ReceiptTextUtils.pickLargestFontAmount(
      lines,
      requireCurrency: true,
    );
    if (amount == null) return null;

    String? merchant;
    if (isCredit) {
      merchant = ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'from:\s*([^\n•]+)', caseSensitive: false),
          ) ??
          ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'from\s+([A-Za-z][^\n•]+)', caseSensitive: false),
          );
    } else {
      merchant = ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'(?:you\s+)?paid\s+to[:\s]+([^\n]+)', caseSensitive: false),
          ) ??
          ReceiptTextUtils.firstMatch(
            fullText,
            RegExp(r'to:\s*([^\n]+)', caseSensitive: false),
          );
    }

    final uid = ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'upi\s+transaction\s+id[:\s#-]*([0-9]{8,})', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(
            r'google\s+transaction\s+id[:\s#-]*([A-Za-z0-9]{6,})',
            caseSensitive: false,
          ),
        );

    final cleanMerchant = _cleanMerchant(merchant);
    var confidence = isCredit ? 0.82 : 0.86;
    if (cleanMerchant != null) confidence += 0.1;
    if (uid != null) confidence += 0.05;

    final type = isDebit ? TransactionType.debit : TransactionType.credit;
    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
      paymentSource: PaymentSource.googlePay,
      confidence: confidence.clamp(0, 1),
      category: TransactionParser.detectCategory(
        fullText,
        merchant: cleanMerchant,
        type: type,
      ),
    );
  }

  static bool _isGooglePayCredit(String lower) {
    if (RegExp(r'you\s+paid|paid\s+to|sent\s+to|payment\s+sent', caseSensitive: false)
        .hasMatch(lower)) {
      return false;
    }
    if (RegExp(r'money\s+received|payment\s+received|received\s+from', caseSensitive: false)
        .hasMatch(lower)) {
      return true;
    }
    // GPay credit screen: "From X" header + "Completed" + "To: YOUR NAME"
    return RegExp(r'\bfrom\b', caseSensitive: false).hasMatch(lower) &&
        RegExp(r'\bcompleted\b', caseSensitive: false).hasMatch(lower) &&
        RegExp(r'to:\s*', caseSensitive: false).hasMatch(lower);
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
    if (amount == null) return null;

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
