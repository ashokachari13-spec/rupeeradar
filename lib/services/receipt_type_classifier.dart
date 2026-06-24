import '../models/transaction.dart';
import 'ocr_line_extractor.dart';

/// Receipt-specific spent/received classification (higher priority than generic parser).
class ReceiptTypeClassifier {
  static final _creditPriorityPatterns = [
    RegExp(r'\bmoney\s+received\b', caseSensitive: false),
    RegExp(r'\breceived\s+from\b', caseSensitive: false),
    RegExp(r'\bpayment\s+received\b', caseSensitive: false),
    RegExp(r'\byou\s+(?:have\s+)?received\b', caseSensitive: false),
    RegExp(r'\bcredited\s+to\b', caseSensitive: false),
  ];

  static final _debitPriorityPatterns = [
    RegExp(r'\byou\s+(?:have\s+)?paid\b', caseSensitive: false),
    RegExp(r'\bpaid\s+to\b', caseSensitive: false),
    RegExp(r'\bdebited\s+from\b', caseSensitive: false),
    RegExp(r'\bpaid\s+successfully\b', caseSensitive: false),
    RegExp(r'\bmoney\s+sent\b', caseSensitive: false),
  ];

  static final _creditPatterns = [
    RegExp(r'credited\s+(?:to|in|from)', caseSensitive: false),
    RegExp(r'incoming\s+(?:payment|transfer)', caseSensitive: false),
    RegExp(r'added\s+to\s+(?:your\s+)?(?:bank|account|wallet)', caseSensitive: false),
    RegExp(r'refund(?:ed)?\s+(?:to|received)', caseSensitive: false),
  ];

  static final _debitPatterns = [
    RegExp(r'sent\s+to\b', caseSensitive: false),
    RegExp(r'payment\s+sent', caseSensitive: false),
    RegExp(r'transfer(?:red|ring)?\s+to', caseSensitive: false),
  ];

  static TransactionType classify(String text, {List<OcrLine>? lines}) {
    final lower = text.toLowerCase();

    if (_hasCreditPriority(lower, lines)) {
      return TransactionType.credit;
    }

    if (_hasDebitPriority(lower, lines)) {
      return TransactionType.debit;
    }

    var creditScore = 0;
    var debitScore = 0;

    for (final pattern in _creditPatterns) {
      if (pattern.hasMatch(lower)) creditScore += 10;
    }
    for (final pattern in _debitPatterns) {
      if (pattern.hasMatch(lower)) debitScore += 10;
    }

    final inCreditContext = _isCreditReceiptContext(lower, lines);

    if (lines != null) {
      for (final line in lines) {
        final lineLower = line.text.toLowerCase().trim();

        if (RegExp(r'^received\s+from\b').hasMatch(lineLower) ||
            RegExp(r'^money\s+received\b').hasMatch(lineLower) ||
            RegExp(r'^credited\s+to\b').hasMatch(lineLower)) {
          creditScore += 20;
        }

        if (_isGpayCreditStyleFromLine(line.text.trim())) {
          creditScore += 15;
        } else if (lineLower.startsWith('from:') || lineLower.startsWith('from ')) {
          if (!lineLower.contains('@') && !lineLower.contains('(')) {
            creditScore += 10;
          }
        }

        if (inCreditContext && _isDetailToLine(lineLower)) continue;
        if (lineLower.contains('paid to') || _isDetailToLine(lineLower)) {
          debitScore += 15;
        }
        if (RegExp(r'^received\b').hasMatch(lineLower)) creditScore += 8;
        if (RegExp(r'^paid\b').hasMatch(lineLower)) debitScore += 8;
      }

      if (_hasGpayCreditHeaderFrom(lines) &&
          !RegExp(r'you\s+paid|paid\s+to', caseSensitive: false).hasMatch(lower)) {
        creditScore += 20;
      }
      if (_hasGpayDebitDetailFrom(lines)) debitScore += 15;
    }

    if (creditScore == 0 &&
        debitScore == 0 &&
        RegExp(r'payment\s+successful|transaction\s+successful', caseSensitive: false)
            .hasMatch(lower)) {
      if (lower.contains('received from') || lower.contains('money received')) {
        return TransactionType.credit;
      }
      if (lower.contains('paid to') || lower.contains('debited from')) {
        return TransactionType.debit;
      }
    }

    if (creditScore > debitScore) return TransactionType.credit;
    if (debitScore > creditScore) return TransactionType.debit;

    if (lower.contains('received')) return TransactionType.credit;
    if (lower.contains('paid') ||
        (lower.contains('sent') &&
            !RegExp(r'sent\s+using\b', caseSensitive: false).hasMatch(lower))) {
      return TransactionType.debit;
    }

    return TransactionType.debit;
  }

  static bool _hasCreditPriority(String lower, List<OcrLine>? lines) {
    if (_creditPriorityPatterns.any((p) => p.hasMatch(lower))) {
      // "Credited to" alone appears on both flows; pair with received-from for safety.
      if (RegExp(r'\bcredited\s+to\b', caseSensitive: false).hasMatch(lower) &&
          !RegExp(r'\breceived\s+from\b', caseSensitive: false).hasMatch(lower) &&
          RegExp(r'\b(?:paid\s+to|debited\s+from)\b', caseSensitive: false).hasMatch(lower)) {
        return false;
      }
      return true;
    }

    if (lines != null && _hasGpayCreditHeaderFrom(lines)) {
      return !RegExp(r'\byou\s+paid\b|\bpaid\s+to\b', caseSensitive: false).hasMatch(lower);
    }

    return false;
  }

  static bool _hasDebitPriority(String lower, List<OcrLine>? lines) {
    if (_debitPriorityPatterns.any((p) => p.hasMatch(lower))) {
      return true;
    }
    if (lines != null && _hasGpayDebitDetailFrom(lines)) {
      return true;
    }
    return false;
  }

  static bool _isCreditReceiptContext(String lower, List<OcrLine>? lines) {
    if (RegExp(r'\bmoney\s+received\b|\breceived\s+from\b', caseSensitive: false)
        .hasMatch(lower)) {
      return true;
    }
    if (lines != null && _hasGpayCreditHeaderFrom(lines)) {
      return !RegExp(r'\byou\s+paid\b|\bpaid\s+to\b', caseSensitive: false).hasMatch(lower);
    }
    return false;
  }

  static bool _isDetailToLine(String lineLower) {
    return RegExp(r'^to[:\s]', caseSensitive: false).hasMatch(lineLower);
  }

  static bool _hasGpayCreditHeaderFrom(List<OcrLine> lines) {
    final completedTop = lines
        .where(
          (l) => RegExp(r'^completed\b', caseSensitive: false).hasMatch(l.text.trim()),
        )
        .map((l) => l.top)
        .fold<double?>(null, (min, t) => min == null || t < min ? t : min);

    for (final line in lines) {
      if (completedTop != null && line.top > completedTop + 30) continue;
      if (_isGpayCreditStyleFromLine(line.text.trim())) return true;
    }
    return false;
  }

  static bool _hasGpayDebitDetailFrom(List<OcrLine> lines) {
    for (final line in lines) {
      final trimmed = line.text.trim();
      if (!RegExp(r'^from\b', caseSensitive: false).hasMatch(trimmed)) continue;
      if (trimmed.contains('(') ||
          trimmed.contains('@') ||
          RegExp(
            r'state\s+bank|bank\s+of|\bsbi\b|\bhdfc\b',
            caseSensitive: false,
          ).hasMatch(trimmed)) {
        return true;
      }
    }
    return false;
  }

  static bool _isGpayCreditStyleFromLine(String line) {
    final match = RegExp(r'^from\s+(.+)$', caseSensitive: false).firstMatch(line);
    if (match == null) return false;
    final name = match.group(1)!.trim();
    if (name.length < 2 || name.contains('@') || name.contains('(')) return false;
    if (RegExp(r'\bbank\b|\bsbi\b|\bhdfc\b', caseSensitive: false).hasMatch(name)) {
      return false;
    }
    return true;
  }
}
