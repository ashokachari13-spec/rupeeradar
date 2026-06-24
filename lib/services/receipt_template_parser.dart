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
    if (amount == null) return null;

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
    final type = isCredit ? TransactionType.credit : TransactionType.debit;
    var confidence = isCredit ? 0.86 : 0.84;
    if (cleanMerchant != null) confidence += 0.08;
    if (uid != null) confidence += 0.05;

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
    final receivedFromIndex = lines.indexWhere(
      (l) => RegExp(r'^received\s+from\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    final paidToIndex = lines.indexWhere(
      (l) => RegExp(r'^paid\s+to\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    final isCredit = receivedFromIndex >= 0 &&
        (paidToIndex < 0 || receivedFromIndex <= paidToIndex);

    final amount = ReceiptTextUtils.pickPhonePeHeaderAmount(lines);
    if (amount == null) return null;

    String? merchant;
    if (isCredit) {
      merchant = _extractPhonePeCreditSender(lines, fullText);
    } else {
      if (paidToIndex >= 0 && paidToIndex + 1 < lines.length) {
        final name = lines[paidToIndex + 1].text.trim();
        if (name.length >= 2 &&
            ReceiptTextUtils.amountFromLine(name) == null &&
            !name.contains('@') &&
            !ReceiptTextUtils.isRejectLine(name)) {
          merchant = name;
        }
      }
      merchant ??= ReceiptTextUtils.lineAfterLabel(
        lines,
        RegExp(r'^paid\s+to\b', caseSensitive: false),
      );
    }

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
    final type = isCredit ? TransactionType.credit : TransactionType.debit;
    var confidence = isCredit ? 0.88 : 0.86;
    if (cleanMerchant != null) confidence += 0.08;
    if (uid != null) confidence += 0.05;
    if (isCredit ? receivedFromIndex >= 0 : paidToIndex >= 0) confidence += 0.03;

    return TemplateParseMatch(
      amount: amount,
      merchant: cleanMerchant,
      type: type,
      transactionUid: uid?.toUpperCase(),
      transactionAt: ReceiptUidExtractor.extractTransactionDateTime(fullText),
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
    final lower = fullText.toLowerCase();
    final isCredit = _isGooglePayCredit(lower, lines);
    final isDebit = !isCredit;

    final amount = ReceiptTextUtils.pickGooglePayAmount(lines);
    if (amount == null) return null;

    final merchant = isCredit
        ? _extractGooglePayCreditSender(lines, fullText)
        : _extractGooglePayDebitMerchant(fullText, lines);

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

  static bool _isGooglePayCredit(String lower, List<OcrLine> lines) {
    if (RegExp(r'you\s+paid|paid\s+to|sent\s+to|payment\s+sent', caseSensitive: false)
        .hasMatch(lower)) {
      return false;
    }

    // Debit details card: "From {you} (State Bank…)" — not a received-money header.
    if (_hasGooglePayDebitDetailFrom(lines)) return false;

    // Credit header: simple "From {sender}" above Completed / amount (not bank details).
    if (_hasGooglePayCreditHeaderFrom(lines)) return true;

    if (RegExp(r'money\s+received|payment\s+received|received\s+from', caseSensitive: false)
        .hasMatch(lower)) {
      return true;
    }

    return false;
  }

  static bool _hasGooglePayCreditHeaderFrom(List<OcrLine> lines) {
    final completedTop = lines
        .where(
          (l) => RegExp(r'^completed\b', caseSensitive: false).hasMatch(l.text.trim()),
        )
        .map((l) => l.top)
        .fold<double?>(null, (min, t) => min == null || t < min ? t : min);

    for (final line in lines) {
      if (completedTop != null && line.top > completedTop + 30) continue;
      if (_isGooglePayCreditStyleFromLine(line.text.trim())) return true;
    }
    return false;
  }

  static bool _hasGooglePayDebitDetailFrom(List<OcrLine> lines) {
    for (final line in lines) {
      final trimmed = line.text.trim();
      if (!RegExp(r'^from\b', caseSensitive: false).hasMatch(trimmed)) continue;
      if (trimmed.contains('(') ||
          trimmed.contains('@') ||
          RegExp(
            r'state\s+bank|bank\s+of|\bsbi\b|\bhdfc\b|\baxis\b|\bicici\b',
            caseSensitive: false,
          ).hasMatch(trimmed)) {
        return true;
      }
    }
    return false;
  }

  static bool _isGooglePayCreditStyleFromLine(String line) {
    final match = RegExp(r'^from\s+(.+)$', caseSensitive: false).firstMatch(line);
    if (match == null) return false;
    final name = match.group(1)!.trim();
    if (name.length < 2) return false;
    if (name.contains('@') || name.contains('(')) return false;
    if (RegExp(
      r'\bbank\b|\bsbi\b|\bhdfc\b|\baxis\b|\bicici\b',
      caseSensitive: false,
    ).hasMatch(name)) {
      return false;
    }
    return true;
  }

  /// Sender on GPay credit receipts — "From Pundala Murali", not "To: {your name}".
  static String? _extractGooglePayCreditSender(List<OcrLine> lines, String fullText) {
    for (final line in lines) {
      final trimmed = line.text.trim();
      if (!_isGooglePayCreditStyleFromLine(trimmed)) continue;
      final inline = RegExp(r'^from\s+(.+)$', caseSensitive: false).firstMatch(trimmed);
      final name = inline?.group(1)?.trim();
      if (name != null && name.length >= 2) return name;
    }

    return ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'from:\s*([^\n•]+)', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'from\s+([A-Za-z][^\n•]+)', caseSensitive: false),
        );
  }

  static String? _extractGooglePayDebitMerchant(String fullText, List<OcrLine> lines) {
    for (final line in lines) {
      final trimmed = line.text.trim();
      final toMatch = RegExp(r'^to:?\s*(.+)$', caseSensitive: false).firstMatch(trimmed);
      if (toMatch != null) {
        final name = toMatch.group(1)!.trim();
        if (name.length >= 2 && !name.contains('@')) return name;
      }
    }

    return ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'(?:you\s+)?paid\s+to[:\s]+([^\n]+)', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'to:?\s*([^\n@]+)', caseSensitive: false),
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
    if (receivedFromIndex >= 0 && receivedFromIndex + 1 < lines.length) {
      final name = lines[receivedFromIndex + 1].text.trim();
      if (name.length >= 2 &&
          ReceiptTextUtils.amountFromLine(name) == null &&
          !name.contains('@') &&
          !RegExp(r'^\+?\d{10,}$').hasMatch(name.replaceAll(RegExp(r'[\s-]'), '')) &&
          !ReceiptTextUtils.isRejectLine(name)) {
        displayName = name;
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
