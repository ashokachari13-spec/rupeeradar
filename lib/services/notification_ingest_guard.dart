import '../models/transaction.dart';

/// Drops duplicate payment-app notification events before they reach the repository.
class NotificationIngestGuard {
  NotificationIngestGuard._();
  static final NotificationIngestGuard instance = NotificationIngestGuard._();

  static const _window = Duration(minutes: 3);

  final List<_SeenNotification> _recent = [];

  bool shouldSkip(Transaction transaction) {
    _prune();

    final key = _keyFor(transaction);
    for (final seen in _recent) {
      if (seen.key == key) return true;
      if (seen.matches(transaction)) return true;
    }

    _recent.add(_SeenNotification(key: key, transaction: transaction));
    return false;
  }

  void _prune() {
    _recent.removeWhere(
      (s) => DateTime.now().difference(s.seenAt) > _window,
    );
  }

  String _keyFor(Transaction transaction) {
    final minuteBucket =
        transaction.timestamp.millisecondsSinceEpoch ~/ 60000;
    return [
      transaction.packageName ?? '',
      transaction.type.name,
      transaction.amount.toStringAsFixed(2),
      transaction.transactionUid ?? '',
      minuteBucket,
    ].join('|');
  }
}

class _SeenNotification {
  _SeenNotification({required this.key, required this.transaction})
      : seenAt = DateTime.now();

  final String key;
  final Transaction transaction;
  final DateTime seenAt;

  bool matches(Transaction incoming) {
    if (DateTime.now().difference(seenAt) > NotificationIngestGuard._window) {
      return false;
    }
    if (incoming.captureChannel != CaptureChannel.notification) return false;
    if (transaction.captureChannel != CaptureChannel.notification) return false;
    if (incoming.packageName != transaction.packageName) return false;
    if (incoming.type != transaction.type) return false;
    if ((incoming.amount - transaction.amount).abs() > 0.01) return false;

    final secondsApart =
        incoming.timestamp.difference(transaction.timestamp).inSeconds.abs();
    if (secondsApart > 180) return false;

    if (incoming.transactionUid != null &&
        transaction.transactionUid != null &&
        incoming.transactionUid != transaction.transactionUid) {
      return false;
    }

    return true;
  }
}
