import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'receipt_uid_extractor.dart';

class DeduplicationService {
  static const _windowMinutes = 15;
  /// Cross-channel (SMS ↔ notification) match window — covers near-simultaneous arrival.
  static const _crossChannelMinutes = 15;

  static bool isDuplicate(Transaction existing, Transaction incoming) {
    // Strongest duplicate signals
    if (incoming.transactionUid != null &&
        existing.transactionUid != null &&
        existing.transactionUid == incoming.transactionUid) {
      return true;
    }

    if (incoming.receiptFingerprint != null &&
        existing.receiptFingerprint != null &&
        existing.receiptFingerprint == incoming.receiptFingerprint) {
      return true;
    }

    // Different transaction types can never be duplicates
    if (existing.type != incoming.type) return false;

    // Different amounts can never be duplicates
    if ((existing.amount - incoming.amount).abs() > 0.01) return false;

    final minutesApart =
        existing.timestamp.difference(incoming.timestamp).inMinutes.abs();

    if (minutesApart > _windowMinutes) return false;

    // Same app notification updates
    if (_isSameAppNotificationDuplicate(
      existing,
      incoming,
      minutesApart,
    )) {
      return true;
    }

    // SMS + Notification for same transaction
    if (_isCrossChannelPaymentDuplicate(
      existing,
      incoming,
      minutesApart,
    )) {
      return true;
    }

    // Receipt + Notification for same transaction
    if (_isReceiptNotificationEcho(
      existing,
      incoming,
      minutesApart,
    )) {
      return true;
    }

    return false;
  }

  /// Handles:
  /// "Paid ₹500"
  /// "Payment Successful ₹500"
  /// sent by same app for same payment.
  static bool _isSameAppNotificationDuplicate(
    Transaction existing,
    Transaction incoming,
    int minutesApart,
  ) {
    if (existing.captureChannel != CaptureChannel.notification ||
        incoming.captureChannel != CaptureChannel.notification) {
      return false;
    }

    if (!_packagesMatch(existing, incoming)) {
      return false;
    }

    // If both have transaction IDs, they must match.
    if (existing.transactionUid != null &&
        incoming.transactionUid != null) {
      return existing.transactionUid == incoming.transactionUid;
    }

    // Without UTR / Txn ID, be extremely conservative.
    if (minutesApart > 2) {
      return false;
    }

    return _rawTextHighlySimilar(
      existing.rawText,
      incoming.rawText,
    );
  }

  static bool _isReceiptNotificationEcho(
    Transaction existing,
    Transaction incoming,
    int minutesApart,
  ) {
    if (minutesApart > 2) {
      return false;
    }

    final channels = {
      existing.captureChannel,
      incoming.captureChannel,
    };

    if (!channels.contains(CaptureChannel.receipt) ||
        !channels.contains(CaptureChannel.notification)) {
      return false;
    }

    return _rawTextHighlySimilar(
      existing.rawText,
      incoming.rawText,
    );
  }

  /// Same payment often arrives as BOTH bank SMS and UPI-app notification.
  /// Texts differ a lot, so match on amount (already checked) + time window +
  /// shared identity signals (UID, merchant, VPA, UPI ref tokens).
  static bool _isCrossChannelPaymentDuplicate(
    Transaction existing,
    Transaction incoming,
    int minutesApart,
  ) {
    if (minutesApart > _crossChannelMinutes) {
      return false;
    }

    final channels = {
      existing.captureChannel,
      incoming.captureChannel,
    };

    if (!channels.contains(CaptureChannel.notification) ||
        !channels.contains(CaptureChannel.sms)) {
      return false;
    }

    // Shared / extracted transaction reference.
    final uidA = existing.transactionUid ??
        ReceiptUidExtractor.extractTransactionUid(existing.rawText);
    final uidB = incoming.transactionUid ??
        ReceiptUidExtractor.extractTransactionUid(incoming.rawText);
    if (uidA != null && uidB != null && uidA == uidB) {
      return true;
    }

    // Merchant overlap (e.g. "ZOMATO" in both).
    if (_merchantsOverlap(existing.merchant, incoming.merchant) ||
        _merchantInRaw(existing.merchant, incoming.rawText) ||
        _merchantInRaw(incoming.merchant, existing.rawText)) {
      return true;
    }

    // Shared strong tokens: VPA, long refs, account last-4, UPI ids.
    if (_strongTokenOverlap(existing.rawText, incoming.rawText)) {
      return true;
    }

    // Moderate text similarity (word overlap / substring).
    if (_rawTextSimilar(existing.rawText, incoming.rawText)) {
      return true;
    }

    // Near-simultaneous SMS + app notification with same amount/type is almost
    // always one payment (bank SMS text and GPay/PhonePe text rarely match).
    return minutesApart <= 5;
  }

  static bool _merchantsOverlap(String? a, String? b) {
    final left = _normalizeMerchant(a);
    final right = _normalizeMerchant(b);
    if (left == null || right == null) return false;
    if (left == right) return true;
    if (left.length >= 4 && right.contains(left)) return true;
    if (right.length >= 4 && left.contains(right)) return true;
    return false;
  }

  static bool _merchantInRaw(String? merchant, String raw) {
    final m = _normalizeMerchant(merchant);
    if (m == null || m.length < 4) return false;
    return _normalize(raw).contains(m);
  }

  static String? _normalizeMerchant(String? value) {
    if (value == null) return null;
    final cleaned = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (cleaned.length < 3) return null;
    return cleaned;
  }

  static bool _strongTokenOverlap(String a, String b) {
    final left = _strongTokens(a);
    final right = _strongTokens(b);
    if (left.isEmpty || right.isEmpty) return false;
    return left.intersection(right).isNotEmpty;
  }

  /// Tokens that uniquely identify a payment across SMS and app notifications.
  static Set<String> _strongTokens(String text) {
    final out = <String>{};
    final lower = text.toLowerCase();

    // VPA: name@oksbi, user@ybl, etc.
    for (final m in RegExp(r'\b[a-z0-9._-]{3,}@[a-z0-9]{2,}\b')
        .allMatches(lower)) {
      out.add(m.group(0)!);
    }

    // Explicit UTR / UPI / txn refs (reuse extractor).
    final uid = ReceiptUidExtractor.extractTransactionUid(text);
    if (uid != null) out.add(uid.toLowerCase());

    // Long alphanumerics that look like refs (not phone-like).
    for (final m in RegExp(r'\b[a-z0-9]{10,}\b').allMatches(lower)) {
      final t = m.group(0)!;
      if (!RegExp(r'^\d{10}$').hasMatch(t)) {
        out.add(t);
      }
    }

    // Account / card last 4: XX1234, ending 1650, a/c ..1234
    for (final m in RegExp(
      r'(?:xx+|x{2,}|\*{2,}|\.{2,}|ending|a/?c\s*(?:no\.?)?)\s*([0-9]{4})\b',
      caseSensitive: false,
    ).allMatches(lower)) {
      out.add('last4:${m.group(1)}');
    }

    return out;
  }

  static Transaction pickPreferred(
    Transaction existing,
    Transaction incoming,
  ) {
    if (incoming.captureChannel == CaptureChannel.receipt) {
      return incoming.copyWith(
        id: existing.id,
        capturedAt: incoming.capturedAt ?? existing.capturedAt,
        packageName: incoming.packageName ?? existing.packageName,
      );
    }

    if (existing.captureChannel == CaptureChannel.receipt) {
      return existing;
    }

    int channelRank(CaptureChannel channel) => switch (channel) {
          CaptureChannel.notification => 3,
          CaptureChannel.receipt => 4,
          CaptureChannel.sms => 2,
          CaptureChannel.manual => 1,
        };

    final existingRank = channelRank(existing.captureChannel);
    final incomingRank = channelRank(incoming.captureChannel);

    final preferred =
        incomingRank > existingRank ? incoming : existing;

    final fallback =
        incomingRank > existingRank ? existing : incoming;

    return preferred.copyWith(
      merchant: preferred.merchant ?? fallback.merchant,
      paymentSource: preferred.paymentSource == PaymentSource.other
          ? fallback.paymentSource
          : preferred.paymentSource,
      rawText: preferred.rawText.length >= fallback.rawText.length
          ? preferred.rawText
          : fallback.rawText,
      packageName: preferred.packageName ?? fallback.packageName,
      transactionUid:
          preferred.transactionUid ?? fallback.transactionUid,
    );
  }

  static bool _rawTextSimilar(String a, String b) {
    final leftNorm = _normalize(a);
    final rightNorm = _normalize(b);

    if (leftNorm.isEmpty || rightNorm.isEmpty) return false;
    if (leftNorm == rightNorm) return true;

    final shorter =
        leftNorm.length < rightNorm.length ? leftNorm : rightNorm;
    final longer =
        leftNorm.length >= rightNorm.length ? leftNorm : rightNorm;
    if (shorter.length >= 12 && longer.contains(shorter)) {
      return true;
    }

    // Word tokens from original text (normalize strips spaces).
    Set<String> words(String value) => value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 3)
        .toSet();

    final leftTokens = words(a);
    final rightTokens = words(b);
    if (leftTokens.isEmpty || rightTokens.isEmpty) return false;

    final overlap = leftTokens.intersection(rightTokens).length;
    final minSize = leftTokens.length < rightTokens.length
        ? leftTokens.length
        : rightTokens.length;
    return overlap >= (minSize * 0.5).ceil();
  }

  static bool _rawTextHighlySimilar(
    String a,
    String b,
  ) {
    final left = _normalize(a);
    final right = _normalize(b);

    if (left.isEmpty || right.isEmpty) {
      return false;
    }

    if (left == right) {
      return true;
    }

    final shorter =
        left.length < right.length ? left : right;

    final longer =
        left.length >= right.length ? left : right;

    if (shorter.length < 20) {
      return false;
    }

    return longer.contains(shorter);
  }

  static bool _packagesMatch(
    Transaction a,
    Transaction b,
  ) {
    if (a.packageName == null ||
        b.packageName == null) {
      return false;
    }

    return a.packageName == b.packageName;
  }

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }
}
