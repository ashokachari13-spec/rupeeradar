import '../models/transaction.dart';

enum DuplicateReason {
  none,
  transactionUid,
  receiptFingerprint,
  general,
}

class AddResult {
  const AddResult._({
    this.transaction,
    this.duplicateReason = DuplicateReason.none,
    this.replacedNotification = false,
  });

  const AddResult.added(Transaction transaction, {bool replacedNotification = false})
      : this._(
          transaction: transaction,
          replacedNotification: replacedNotification,
        );

  const AddResult.duplicate(DuplicateReason reason)
      : this._(duplicateReason: reason);

  final Transaction? transaction;
  final DuplicateReason duplicateReason;
  final bool replacedNotification;

  bool get isAdded => transaction != null;
  bool get isDuplicate => duplicateReason != DuplicateReason.none;

  String get message {
    if (isAdded && replacedNotification) {
      return 'Receipt applied — replaced notification entry with OCR details';
    }
    if (isAdded) return 'Transaction added from receipt';
    return switch (duplicateReason) {
      DuplicateReason.none => 'Transaction added',
      DuplicateReason.transactionUid =>
        'This receipt was already tracked (same UTR/reference number)',
      DuplicateReason.receiptFingerprint => 'This receipt was already tracked',
      DuplicateReason.general => 'Duplicate transaction — already in history',
    };
  }
}
