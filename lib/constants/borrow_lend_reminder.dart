/// Default delay before a borrow/lend reminder notification.
///
/// Production default is 15 days. Temporarily set to 1 minute for testing.
class BorrowLendReminderConfig {
  BorrowLendReminderConfig._();

  // TODO: restore to `Duration(days: 15)` before release.
  static const Duration delay = Duration(minutes: 1);

  /// Human-readable label for UI copy.
  static String get delayLabel {
    if (delay.inDays >= 1) return '${delay.inDays} days';
    if (delay.inHours >= 1) return '${delay.inHours} hours';
    return '${delay.inMinutes} minute${delay.inMinutes == 1 ? '' : 's'}';
  }
}
