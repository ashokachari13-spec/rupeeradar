import 'package:flutter/foundation.dart';

import '../models/transaction.dart';

/// Weighted feature classifier for Indian payment SMS / notification text.
/// High-priority credit/debit rules run first, then app templates, then scoring.
class TransactionTypeClassifier {
  static const _debitPhrases = [
    (r'you\s+(?:have\s+)?paid', 12),
    (r'payment\s+(?:of\s+)?(?:rs\.?|inr|₹)?[\d,.]+\s+(?:to|for)\b', 12),
    (r'(?:rs\.?|inr|₹)\s*[\d,.]+\s+(?:debited|deducted|withdrawn)', 14),
    (r'\bdebited\s+(?:from|to)\b', 14),
    (r'\b(?:paid|sent|transfer(?:red|ring)?)\s+(?:rs\.?|inr|₹)?[\d,.]+\s+to\s+(?!you\b)', 13),
    (r'\bupi\s*dr\b', 12),
    (r'\bamount\s+(?:deducted|debited)\b', 11),
    (r'\bauto[\s-]?debit\b', 11),
    (r'\bpurchase[d]?\b', 8),
    (r'\bspent\b', 9),
    (r'\btxn\s+debit\b', 10),
    (r'\bdr\b', 4),
  ];

  static const _creditPhrases = [
    (r'you\s+(?:have\s+)?received', 12),
    (r'(?:rs\.?|inr|₹)\s*[\d,.]+\s+(?:credited|deposited|refunded)', 14),
    (r'\bcredited\s+(?:to|in|for)\b', 14),
    (r'\breceived\s+(?:rs\.?|inr|₹)?[\d,.]+\s+from\b', 13),
    (r'\breceived\s+from\b', 11),
    (r'\bupi\s*cr\b', 12),
    (r'\bcashback\s+credited\b', 11),
    (r'\bsalary\s+credit(?:ed)?\b', 14),
    (r'\binterest\s+credit\b', 11),
    (r'\brefund(?:ed)?\s+(?:to|credited)\b', 10),
    (r'\bdeposited\b', 9),
    (r'\bcr\b', 4),
  ];

  static const _spendContextPhrases = [
    (r'\bmerchant\s+payment\b', 8),
  ];

  static const _creditContextPhrases = [
    (r'\bmoney\s+received\b', 10),
    (r'\bcredit\s+alert\b', 9),
    (r'\brefund\s+(?:processed|received|credited)\b', 10),
    (r'\bcashback\s+(?:received|credited)\b', 9),
  ];

  static const _packageDebitBias = {
    'in.swiggy.android': 8,
    'com.application.zomato': 8,
    'com.grofers.customerapp': 8,
    'com.zeptoconsumerapp': 8,
    'com.flipkart.android': 6,
    'in.amazon.mShop.android.shopping': 6,
  };

  static final _creditPriorityPatterns = [
    RegExp(r'\bmoney\s+received\b', caseSensitive: false),
    RegExp(r'\breceived\s+from\b', caseSensitive: false),
    RegExp(r'\bcredited\s+to\b', caseSensitive: false),
    RegExp(
      r'from\s+(?!.*(?:@|\())[^\n]{2,60}\n(?:[^\n]+\n){0,4}?completed\b',
      caseSensitive: false,
    ),
    RegExp(r'\b(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b', caseSensitive: false),
    RegExp(r'\b(?:sent|paid)\s+to\s+you\b', caseSensitive: false),
    RegExp(r'\bpaid\s+you\b(?:\s+(?:₹|rs\.?|inr)?\s*[\d,.]+)?', caseSensitive: false),
    RegExp(r'\b(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+you\b', caseSensitive: false),
    RegExp(r'\breceived\s+(?:₹|rs\.?|inr)?\s*[\d,.]+', caseSensitive: false),
    RegExp(r'\b(?:₹|rs\.?|inr)\s*[\d,.]+\s+(?:credited|deposited|refunded)\b', caseSensitive: false),
    RegExp(r'\b(?:rs\.?|inr)\s*[\d,.]+\s+(?:credited|deposited|refunded)\b', caseSensitive: false),
    RegExp(r'\bcashback\s+credited\b', caseSensitive: false),
    RegExp(r'\brefund\s+credited\b', caseSensitive: false),
    RegExp(r'\bsalary\s+credited\b', caseSensitive: false),
    RegExp(r'\bcredited\s+(?:to|in|for)\b', caseSensitive: false),
    RegExp(r'\byou\s+(?:have\s+)?received\b', caseSensitive: false),
    RegExp(r'\bcredited\s+(?:₹|rs\.?|inr)?\s*[\d,.]+', caseSensitive: false),
  ];

  static final _debitPriorityPatterns = [
    RegExp(r'\bauto[\s-]?debit\b', caseSensitive: false),
    RegExp(r'\b(?:debited|deducted|withdrawn)\b', caseSensitive: false),
    RegExp(r'\byou\s+(?:have\s+)?paid\b', caseSensitive: false),
    RegExp(r'\bhas been sent to\s+(?!you\b)', caseSensitive: false),
    RegExp(r'\b(?:paid|sent)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+(?!you\b)', caseSensitive: false),
    RegExp(r'\btransfer\s+successful\b.*\bsent\s+to\s+(?!you\b)', caseSensitive: false),
    RegExp(r'received\s+for\s+your\s+\w+\s+order', caseSensitive: false),
  ];

  static TransactionType classify(
    String text, {
    String? packageName,
    String? merchant,
    String? sender,
  }) {
    final lower = text.toLowerCase();

    if (_matchesAny(_creditPriorityPatterns, lower)) {
      return _finalize(text, 0, 0, TransactionType.credit, reason: 'credit_priority');
    }

    if (_matchesAny(_debitPriorityPatterns, lower) && !_hasReceiptCreditAnchor(lower)) {
      return _finalize(text, 0, 0, TransactionType.debit, reason: 'debit_priority');
    }

    final template = _classifyFromAppTemplate(text, packageName: packageName);
    if (template != null) {
      return _finalize(text, 0, 0, template, reason: 'app_template');
    }

    var debitScore = 0.0;
    var creditScore = 0.0;

    for (final (pattern, weight) in _debitPhrases) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) {
        debitScore += weight;
      }
    }
    for (final (pattern, weight) in _creditPhrases) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) {
        creditScore += weight;
      }
    }
    for (final (pattern, weight) in _spendContextPhrases) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) {
        debitScore += weight;
      }
    }
    for (final (pattern, weight) in _creditContextPhrases) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lower)) {
        creditScore += weight;
      }
    }

    if (RegExp(r'\bto\s+ac\s', caseSensitive: false).hasMatch(lower)) {
      creditScore += 6;
    }
    if (RegExp(r'\bfrom\s+ac\s', caseSensitive: false).hasMatch(lower)) {
      debitScore += 6;
    }

    if (RegExp(
      r'received\s+(?:from|inr|rs|₹|money)|money\s+received',
      caseSensitive: false,
    ).hasMatch(lower)) {
      creditScore += 8;
    } else if (RegExp(
      r'received\s+for\s+your\s+\w+\s+order',
      caseSensitive: false,
    ).hasMatch(lower)) {
      debitScore += 10;
    }

    if (RegExp(r'\bpaid\b', caseSensitive: false).hasMatch(lower) &&
        !RegExp(r'\bpaid\s+(?:to\s+)?you\b', caseSensitive: false).hasMatch(lower)) {
      debitScore += 4;
    }
    if (RegExp(r'\bsent\b', caseSensitive: false).hasMatch(lower) &&
        !RegExp(r'\bsent\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b', caseSensitive: false)
            .hasMatch(lower) &&
        !RegExp(r'\bsent\s+to\s+you\b', caseSensitive: false).hasMatch(lower) &&
        !RegExp(r'\bsent\s+using\b', caseSensitive: false).hasMatch(lower)) {
      debitScore += 4;
    }

    if (_hasReceiptCreditAnchor(lower)) {
      creditScore += 12;
      if (RegExp(r'\bto:\s', caseSensitive: false).hasMatch(lower)) {
        debitScore = (debitScore - 8).clamp(0, double.infinity);
      }
    }

    if (packageName != null &&
        _packageDebitBias.containsKey(packageName) &&
        !_hasExplicitCreditSignal(lower)) {
      if (creditScore < 8) debitScore += _packageDebitBias[packageName]!;
    }

    if (_isBankSender(sender)) {
      if (lower.contains('debited') && !lower.contains('credited')) debitScore += 10;
      if (lower.contains('credited')) creditScore += 10;
    }

    const spendMerchants = [
      'swiggy', 'zomato', 'blinkit', 'zepto', 'uber', 'ola', 'flipkart', 'amazon',
    ];
    final merchantLower = (merchant ?? '').toLowerCase();
    if (!_hasExplicitCreditSignal(lower) &&
        spendMerchants.any((m) => lower.contains(m) || merchantLower.contains(m))) {
      if (creditScore < 8) debitScore += 2;
    }

    TransactionType result;
    if (debitScore > creditScore) {
      result = TransactionType.debit;
    } else if (creditScore > debitScore) {
      result = TransactionType.credit;
    } else if (lower.contains('credited') ||
        RegExp(r'\breceived\s+from\b', caseSensitive: false).hasMatch(lower) ||
        lower.contains('refund') ||
        lower.contains('salary')) {
      result = TransactionType.credit;
    } else if (lower.contains('debited') ||
        lower.contains('deducted') ||
        (lower.contains('paid') && !RegExp(r'\bpaid\s+(?:to\s+)?you\b').hasMatch(lower))) {
      result = TransactionType.debit;
    } else {
      result = TransactionType.debit;
    }

    return _finalize(text, debitScore, creditScore, result, reason: 'scoring');
  }

  static TransactionType? _classifyFromAppTemplate(String text, {String? packageName}) {
    final lower = text.toLowerCase();

    if (RegExp(r'received\s+for\s+your\s+\w+\s+order', caseSensitive: false)
        .hasMatch(lower)) {
      return TransactionType.debit;
    }

    final incomingPayment = RegExp(
      r'(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b|'
      r'(?:sent|paid)\s+to\s+you\b|'
      r'\bpaid\s+you\b(?:\s+(?:₹|rs\.?|inr)?\s*[\d,.]+)?',
      caseSensitive: false,
    );
    if (incomingPayment.hasMatch(lower)) {
      return TransactionType.credit;
    }

    final outgoingPayment = RegExp(
      r'\bhas been sent to\s+(?!you\b)|'
      r'(?:paid|sent)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+(?!you\b)',
      caseSensitive: false,
    );
    if (outgoingPayment.hasMatch(lower)) {
      return TransactionType.debit;
    }

    final gpayDebit = RegExp(
      r'you\s+(?:have\s+)?paid|payment\s+made|(?:sent|paid)\s+(?:₹|rs\.?|inr)\s*[\d,.]+\s+to\s+(?!you\b)',
      caseSensitive: false,
    );
    final gpayCredit = RegExp(
      r'you\s+(?:have\s+)?received|received\s+from|received\s+₹|received\s+rs|money\s+received|'
      r'from\s+(?!.*(?:@|\())[^\n]{2,60}\n(?:[^\n]+\n){0,4}?completed|'
      r'(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b|'
      r'\bpaid\s+you\b(?:\s+(?:₹|rs\.?|inr)?\s*[\d,.]+)?',
      caseSensitive: false,
    );

    final phonePeDebit = RegExp(
      r'\bhas been sent to\s+(?!you\b)|'
      r'\bpaid\s+to\b|'
      r'\bdebited\s+from\b|'
      r'(?:paid|sent|debited)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+(?!you\b)|'
      r'money\s+(?:sent|debited)|debit\s+alert|transfer\s+successful.*sent\s+to\s+(?!you\b)',
      caseSensitive: false,
    );
    final phonePeCredit = RegExp(
      r'\breceived\s+from\b|'
      r'\bcredited\s+to\b|'
      r'(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b|'
      r'(?:received|credited)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+|money\s+received|credit\s+alert',
      caseSensitive: false,
    );

    final paytmDebit = RegExp(
      r'(?:paid|sent|debited|transfer(?:red|ring))\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+(?!you\b)|'
      r'(?:paid|sent|debited)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+|money\s+sent',
      caseSensitive: false,
    );
    final paytmCredit = RegExp(
      r'(?:sent|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+\s+to\s+you\b|'
      r'(?:received|credited|added)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+|money\s+received',
      caseSensitive: false,
    );

    final bhimDebit = RegExp(
      r'(?:debited|deducted|paid)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+|upi\s*dr',
      caseSensitive: false,
    );
    final bhimCredit = RegExp(
      r'(?:credited|received|deposited)\s+(?:₹|rs\.?|inr)?\s*[\d,.]+|upi\s*cr',
      caseSensitive: false,
    );

    final isGPay = packageName == 'com.google.android.apps.nbu.paisa.user' ||
        lower.contains('google pay') ||
        lower.contains('gpay');
    final isPhonePe = packageName == 'com.phonepe.app' ||
        lower.contains('phonepe') ||
        lower.contains('phone pe');
    final isPaytm = packageName == 'net.one97.paytm' || lower.contains('paytm');
    final isBhim = lower.contains('bhim') ||
        packageName == 'in.org.npci.upiapp' ||
        packageName == 'com.mobikwik_new';

    if (isGPay || isPhonePe || isPaytm || isBhim) {
      var d = 0;
      var c = 0;
      if (gpayDebit.hasMatch(lower) ||
          phonePeDebit.hasMatch(lower) ||
          paytmDebit.hasMatch(lower) ||
          bhimDebit.hasMatch(lower)) {
        d++;
      }
      if (gpayCredit.hasMatch(lower) ||
          phonePeCredit.hasMatch(lower) ||
          paytmCredit.hasMatch(lower) ||
          bhimCredit.hasMatch(lower)) {
        c++;
      }
      if (d > 0 && c == 0) return TransactionType.debit;
      if (c > 0 && d == 0) return TransactionType.credit;
      if (d > c) return TransactionType.debit;
      if (c > d) return TransactionType.credit;
    }

    return null;
  }

  static bool _matchesAny(List<RegExp> patterns, String lower) {
    return patterns.any((p) => p.hasMatch(lower));
  }

  static bool _hasExplicitCreditSignal(String lower) {
    return _matchesAny(_creditPriorityPatterns, lower) ||
        _hasReceiptCreditAnchor(lower) ||
        lower.contains('refund credited') ||
        lower.contains('cashback credited');
  }

  /// Receipt OCR anchors that mean money was received (ignore detail "To:" lines).
  static bool _hasReceiptCreditAnchor(String lower) {
    return RegExp(r'\bmoney\s+received\b|\breceived\s+from\b', caseSensitive: false)
            .hasMatch(lower) ||
        RegExp(
          r'from\s+(?!.*(?:@|\())[^\n]{2,60}\n(?:[^\n]+\n){0,4}?completed\b',
          caseSensitive: false,
        ).hasMatch(lower);
  }

  static bool _isBankSender(String? sender) {
    if (sender == null) return false;
    final lower = sender.toLowerCase();
    return lower.contains('hdfc') ||
        lower.contains('sbi') ||
        lower.contains('icici') ||
        lower.contains('axis') ||
        lower.contains('kotak') ||
        lower.contains('bob') ||
        lower.contains('pnb') ||
        lower.contains('bank');
  }

  static TransactionType _finalize(
    String text,
    double debitScore,
    double creditScore,
    TransactionType type, {
    required String reason,
  }) {
    debugPrint('TransactionTypeClassifier [$reason]');
    debugPrint('TEXT: $text');
    debugPrint('DEBIT SCORE: $debitScore');
    debugPrint('CREDIT SCORE: $creditScore');
    debugPrint('FINAL TYPE: ${type.name}');
    return type;
  }
}
