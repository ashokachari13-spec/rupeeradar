import '../models/transaction.dart';

/// Suppresses push-notification ingestion while a receipt share is being processed
/// and shortly after, so OCR raw text remains the source of truth.
class ReceiptIngestGuard {
  ReceiptIngestGuard._();
  static final ReceiptIngestGuard instance = ReceiptIngestGuard._();

  static const _suppressWindow = Duration(minutes: 3);

  bool _processingShare = false;
  final List<_ReceiptAnchor> _anchors = [];

  bool get isProcessingShare => _processingShare;

  void beginShareProcessing() {
    _processingShare = true;
  }

  void endShareProcessing() {
    _processingShare = false;
  }

  void registerReceipt(Transaction receipt) {
    _processingShare = false;
    _anchors.removeWhere(
      (a) => DateTime.now().difference(a.registeredAt) > _suppressWindow,
    );
    _anchors.add(
      _ReceiptAnchor(
        amount: receipt.amount,
        type: receipt.type,
        transactionUid: receipt.transactionUid,
        receiptFingerprint: receipt.receiptFingerprint,
        registeredAt: DateTime.now(),
      ),
    );
  }

  bool shouldSuppressNotification(Transaction notification) {
    if (_processingShare) return true;

    _prune();
    for (final anchor in _anchors) {
      if (anchor.matches(notification)) return true;
    }
    return false;
  }

  void _prune() {
    _anchors.removeWhere(
      (a) => DateTime.now().difference(a.registeredAt) > _suppressWindow,
    );
  }
}

class _ReceiptAnchor {
  _ReceiptAnchor({
    required this.amount,
    required this.type,
    required this.registeredAt,
    this.transactionUid,
    this.receiptFingerprint,
  });

  final double amount;
  final TransactionType type;
  final String? transactionUid;
  final String? receiptFingerprint;
  final DateTime registeredAt;

  bool matches(Transaction notification) {
    if (DateTime.now().difference(registeredAt) > ReceiptIngestGuard._suppressWindow) {
      return false;
    }
    if (transactionUid != null &&
        notification.transactionUid != null &&
        transactionUid == notification.transactionUid) {
      return true;
    }
    if ((notification.amount - amount).abs() > 0.01) return false;
    if (notification.type != type) return false;
    return true;
  }
}
