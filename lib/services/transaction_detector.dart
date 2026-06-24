import '../models/transaction.dart';
import 'receipt_uid_extractor.dart';
import 'transaction_parser.dart';

/// Result of the pre-classification transaction gate.
class TransactionDetectionResult {
  const TransactionDetectionResult({
    required this.isTransaction,
    required this.confidence,
    this.signals = const [],
    this.rejectReason,
  });

  final bool isTransaction;
  final double confidence;
  final List<String> signals;
  final String? rejectReason;
}

/// Strict gate: decides whether text represents a real financial transaction
/// before debit/credit classification runs.
class TransactionDetector {
  TransactionDetector._();

  /// Minimum confidence to accept as a transaction.
  static const acceptThreshold = 0.50;

  static const _debitCreditKeywords = [
    'debited', 'credited', 'paid to', 'sent to', 'received from',
    'credited to', 'credited from', 'transferred to', 'transfer to',
    'withdrawn', 'deducted', 'deposited', 'upi dr', 'upi cr',
    'you paid', 'you sent', 'you received', 'money sent', 'money received',
    'paid rs', 'paid ₹', 'paid inr', 'sent rs', 'sent ₹', 'sent ₹',
    'received rs', 'received ₹', 'credited rs', 'credited ₹',
    'received', 'sent ', ' paid', 'recharge of',
    'has been debited', 'has been credited', 'debited by', 'credited by',
    'debited with', 'credited with', 'debited for', 'credited for',
    'added to your', 'added to paytm',
  ];

  static const _strongNegativePhrases = [
    'otp',
    'one time password',
    'one-time password',
    'verification code',
    'authentication code',
    'is the otp',
    'reward points',
    'cashback available',
    'offer unlocked',
    'scratch card',
    'refer and earn',
  ];

  static const _promotionalPhrases = [
    'cashback available',
    'offer unlocked',
    'reward points added',
    'reward point added',
    'points added',
    'claim your cashback',
    'claim now',
    'limited time offer',
    'you have won',
    'congratulations you',
    'tap to view',
    'check your rewards',
    'unlock your offer',
    'refer and earn',
    'scratch card',
    'spin and win',
  ];

  static const _genericSuccessMessages = [
    'payment successful',
    'recharge successful',
    'transaction successful',
    'transfer successful',
    'order successful',
    'payment done',
    'payment completed',
    'money sent successfully',
    'payment received successfully',
  ];

  static final _otpPattern = RegExp(
    r'\botp\b|one[\s-]?time password|verification code|authentication code|is the otp',
    caseSensitive: false,
  );

  static final _upiRefPattern = RegExp(
    r'\b(?:upi ref|utr|ref\.?\s*no)\b',
    caseSensitive: false,
  );

  static final _accountPattern = RegExp(
    r'\b(?:a/c|acct|account)\s*(?:no\.?|number|#)?\s*[x*]*\d',
    caseSensitive: false,
  );

  static final _balancePattern = RegExp(
    r'\b(?:avl|available)\s*(?:bal|balance)\b|\bbalance\s*(?:is|:)\s*(?:rs|₹|inr)',
    caseSensitive: false,
  );

  static final _currencyMarker = RegExp(
    r'₹|rs\.?|inr|\d+\s*/\-',
    caseSensitive: false,
  );

  static final _pointsAmountPattern = RegExp(
    r'\d+\s*(?:reward\s*)?points?\b|\bpoints?\s*(?:added|earned|collected)\s*\d*',
    caseSensitive: false,
  );

  static TransactionDetectionResult detect({
    required String text,
    String? title,
    CaptureChannel channel = CaptureChannel.notification,
    String? packageName,
    String? sender,
  }) {
    if (channel == CaptureChannel.receipt || channel == CaptureChannel.manual) {
      return const TransactionDetectionResult(
        isTransaction: true,
        confidence: 1.0,
        signals: ['channel_bypass'],
      );
    }

    final combined = [title, text]
        .where((s) => s != null && s.trim().isNotEmpty)
        .join(' ')
        .trim();
    if (combined.isEmpty) {
      return _reject('empty_text');
    }

    final lower = combined.toLowerCase();
    final normalized = lower.replaceAll(RegExp(r'[^\w\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    if (_otpPattern.hasMatch(lower)) {
      return _reject('otp_message');
    }

    if (_matchesStrongNegative(lower)) {
      return _reject('promotional_phrase');
    }

    if (_isGenericSuccessOnly(normalized)) {
      return _reject('generic_success_only');
    }

    if (_matchesPromotionalPhrase(lower)) {
      return _reject('promotional_phrase');
    }

    var score = 0.0;
    final signals = <String>[];

    final amount = TransactionParser.extractAmount(combined);
    final hasDebitCredit = _hasDebitCreditKeyword(lower);
    final hasValidAmount = amount != null &&
        amount > 0 &&
        !_isPointsOnlyAmount(combined, amount) &&
        (_hasCurrencyMarker(combined) || hasDebitCredit);

    if (hasValidAmount) {
      score += 0.30;
      signals.add('amount');
    }

    if (_hasDebitCreditKeyword(lower)) {
      score += 0.35;
      signals.add('debit_credit_keyword');
    }

    if (_accountPattern.hasMatch(combined)) {
      score += 0.20;
      signals.add('account');
    }

    if (_upiRefPattern.hasMatch(combined) ||
        ReceiptUidExtractor.extractTransactionUid(combined) != null) {
      score += 0.20;
      signals.add('utr');
    }

    if (TransactionParser.extractMerchant(combined) != null) {
      score += 0.10;
      signals.add('merchant');
    }

    if (_balancePattern.hasMatch(lower)) {
      score += 0.15;
      signals.add('balance');
    }

    if (sender != null && TransactionParser.isLikelyBankSender(sender)) {
      score += 0.10;
      signals.add('bank_sender');
    }

    if (_isGenericSuccessOnly(normalized) || _looksLikeSuccessBannerOnly(lower)) {
      score -= 0.50;
      signals.add('generic_success_penalty');
    }

    if (_matchesPromotionalPhrase(lower)) {
      score -= 0.50;
      signals.add('promotional_penalty');
    }

    final hasStrongPositive = signals.any((s) => s != 'amount' && s != 'merchant');

    if (!hasValidAmount && !hasDebitCredit) {
      return TransactionDetectionResult(
        isTransaction: false,
        confidence: score.clamp(0.0, 1.0),
        signals: signals,
        rejectReason: 'insufficient_evidence',
      );
    }

    if (hasValidAmount && !hasStrongPositive && !hasDebitCredit) {
      return TransactionDetectionResult(
        isTransaction: false,
        confidence: score.clamp(0.0, 1.0),
        signals: signals,
        rejectReason: 'amount_only',
      );
    }

    if (score < acceptThreshold) {
      return TransactionDetectionResult(
        isTransaction: false,
        confidence: score.clamp(0.0, 1.0),
        signals: signals,
        rejectReason: 'below_threshold',
      );
    }

    return TransactionDetectionResult(
      isTransaction: true,
      confidence: score.clamp(0.0, 1.0),
      signals: signals,
    );
  }

  static bool isTransactionText({
    required String text,
    String? title,
    CaptureChannel channel = CaptureChannel.notification,
    String? sender,
  }) {
    return detect(
      text: text,
      title: title,
      channel: channel,
      sender: sender,
    ).isTransaction;
  }

  static TransactionDetectionResult _reject(String reason) {
    return TransactionDetectionResult(
      isTransaction: false,
      confidence: 0.0,
      rejectReason: reason,
    );
  }

  static bool _isGenericSuccessOnly(String normalized) {
    if (_genericSuccessMessages.contains(normalized)) return true;
    return RegExp(
      r'^(?:payment|recharge|transaction|transfer|order)\s+(?:successful|done|completed)$',
    ).hasMatch(normalized);
  }

  static bool _looksLikeSuccessBannerOnly(String lower) {
    if (!_currencyMarker.hasMatch(lower) && ! _hasDebitCreditKeyword(lower)) {
      return RegExp(
        r'\b(?:payment|recharge|transaction|transfer)\s+(?:successful|done|completed)\b',
      ).hasMatch(lower);
    }
    return false;
  }

  static bool _matchesPromotionalPhrase(String lower) {
    return _promotionalPhrases.any(lower.contains);
  }

  static bool _matchesStrongNegative(String lower) {
    return _strongNegativePhrases.any(lower.contains);
  }

  static bool _hasDebitCreditKeyword(String lower) {
    return _debitCreditKeywords.any(lower.contains);
  }

  static bool _hasCurrencyMarker(String text) {
    return _currencyMarker.hasMatch(text);
  }

  static bool _isPointsOnlyAmount(String text, double amount) {
    if (!_pointsAmountPattern.hasMatch(text.toLowerCase())) return false;
    if (_hasCurrencyMarker(text) && _hasDebitCreditKeyword(text.toLowerCase())) {
      return false;
    }
    final amountToken = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    final nearPoints = RegExp(
      '$amountToken\\s*(?:reward\\s*)?points?|points?\\s*(?:added|earned)?\\s*$amountToken',
      caseSensitive: false,
    ).hasMatch(text);
    return nearPoints || (!_hasCurrencyMarker(text) && _pointsAmountPattern.hasMatch(text));
  }
}
