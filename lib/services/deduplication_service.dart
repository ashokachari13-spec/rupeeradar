import '../models/payment_source.dart';
import '../models/transaction.dart';

class DeduplicationService {
  static const _windowMinutes = 15;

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

  static bool _isCrossChannelPaymentDuplicate(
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

    if (!channels.contains(CaptureChannel.notification) ||
        !channels.contains(CaptureChannel.sms)) {
      return false;
    }

    return _rawTextHighlySimilar(
      existing.rawText,
      incoming.rawText,
    );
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
    final left = _normalize(a);
    final right = _normalize(b);

    if (left.isEmpty || right.isEmpty) return false;
    if (left == right) return true;

    final shorter =
        left.length < right.length ? left : right;

    final longer =
        left.length >= right.length ? left : right;

    if (shorter.length >= 12 &&
        longer.contains(shorter)) {
      return true;
    }

    final leftTokens = left
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 3)
        .toSet();

    final rightTokens = right
        .split(RegExp(r'\s+'))
        .where((t) => t.length > 3)
        .toSet();

    if (leftTokens.isEmpty || rightTokens.isEmpty) {
      return false;
    }

    final overlap =
        leftTokens.intersection(rightTokens).length;

    final minSize = leftTokens.length < rightTokens.length
        ? leftTokens.length
        : rightTokens.length;

    return overlap >= (minSize * 0.6).ceil();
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