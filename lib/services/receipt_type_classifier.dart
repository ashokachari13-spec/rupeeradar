import '../models/transaction.dart';
import 'ocr_line_extractor.dart';

/// Receipt-specific spent/received classification (higher priority than generic parser).
class ReceiptTypeClassifier {
  static final _creditPatterns = [
    RegExp(r'money\s+received', caseSensitive: false),
    RegExp(r'received\s+from', caseSensitive: false),
    RegExp(r'payment\s+received', caseSensitive: false),
    RegExp(r'credited\s+(?:to|in|from)', caseSensitive: false),
    RegExp(r'you\s+(?:have\s+)?received', caseSensitive: false),
    RegExp(r'incoming\s+(?:payment|transfer)', caseSensitive: false),
    RegExp(r'added\s+to\s+(?:your\s+)?(?:bank|account|wallet)', caseSensitive: false),
    RegExp(r'refund(?:ed)?\s+(?:to|received)', caseSensitive: false),
  ];

  static final _debitPatterns = [
    RegExp(r'paid\s+to', caseSensitive: false),
    RegExp(r'sent\s+to', caseSensitive: false),
    RegExp(r'money\s+sent', caseSensitive: false),
    RegExp(r'payment\s+sent', caseSensitive: false),
    RegExp(r'transfer(?:red|ring)?\s+to', caseSensitive: false),
    RegExp(r'you\s+(?:have\s+)?paid', caseSensitive: false),
    RegExp(r'debited\s+from', caseSensitive: false),
    RegExp(r'paid\s+successfully', caseSensitive: false),
  ];

  static TransactionType classify(String text, {List<OcrLine>? lines}) {
    final lower = text.toLowerCase();
    var creditScore = 0;
    var debitScore = 0;

    for (final pattern in _creditPatterns) {
      if (pattern.hasMatch(lower)) creditScore += 10;
    }
    for (final pattern in _debitPatterns) {
      if (pattern.hasMatch(lower)) debitScore += 10;
    }

    if (lines != null) {
      for (final line in lines) {
        final lineLower = line.text.toLowerCase();
        if (lineLower.contains('received from') || lineLower.startsWith('from ')) {
          creditScore += 15;
        }
        if (lineLower.contains('paid to') || lineLower.startsWith('to ')) {
          debitScore += 15;
        }
        if (RegExp(r'^received\b').hasMatch(lineLower)) creditScore += 8;
        if (RegExp(r'^paid\b').hasMatch(lineLower)) debitScore += 8;
      }
    }

    // "Payment Successful" appears on both PhonePe credit and debit screens — neutral.
    if (creditScore == 0 &&
        debitScore == 0 &&
        RegExp(r'payment\s+successful', caseSensitive: false).hasMatch(lower)) {
      if (lower.contains('from')) return TransactionType.credit;
      if (lower.contains(' to ')) return TransactionType.debit;
    }

    if (creditScore > debitScore) return TransactionType.credit;
    if (debitScore > creditScore) return TransactionType.debit;

    if (lower.contains('received')) return TransactionType.credit;
    if (lower.contains('paid') || lower.contains('sent')) return TransactionType.debit;

    return TransactionType.debit;
  }
}
