import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/backup_snapshot.dart';
import 'package:expense_intelligence/models/expense_category.dart';
import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/models/transaction.dart';

void main() {
  test('BackupSnapshot round-trips profile name, email, and birthday', () {
    final snapshot = BackupSnapshot(
      schemaVersion: BackupSnapshot.currentSchemaVersion,
      exportedAt: DateTime(2026, 7, 11, 12, 0),
      appName: BackupSnapshot.appLabel,
      transactions: [
        Transaction(
          id: 'tx1',
          amount: 2413.95,
          type: TransactionType.debit,
          merchant: 'Redbus',
          rawText: 'Paytm Paid Successfully',
          captureChannel: CaptureChannel.receipt,
          paymentSource: PaymentSource.paytm,
          category: ExpenseCategory.transport,
          timestamp: DateTime(2025, 10, 14, 14, 6),
          transactionUid: 'REF243831005',
        ),
      ],
      profile: const BackupProfile(
        name: 'Ashok',
        email: 'ashok@example.com',
        dateOfBirthMs: 694224000000,
        setupComplete: true,
      ),
      categoryBudgets: const [],
    );

    final restored = BackupSnapshot.fromJsonString(snapshot.toJsonString());
    expect(restored.transactions, hasLength(1));
    expect(restored.transactions.first.amount, 2413.95);
    expect(restored.transactions.first.transactionUid, 'REF243831005');
    expect(restored.profile.name, 'Ashok');
    expect(restored.profile.email, 'ashok@example.com');
    expect(restored.profile.dateOfBirthMs, 694224000000);
    expect(restored.profile.isUnset, isFalse);
    expect(restored.appName, 'RupeeRadar');
  });

  test('BackupProfile.isUnset detects default empty profile', () {
    expect(
      const BackupProfile(name: 'RupeeRadar User', email: '').isUnset,
      isTrue,
    );
    expect(
      const BackupProfile(name: 'Ashok', email: '', dateOfBirthMs: 1).isUnset,
      isFalse,
    );
  });

  test('BackupSnapshot rejects foreign app files', () {
    expect(
      () => BackupSnapshot.fromJson({
        'schemaVersion': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'appName': 'OtherApp',
        'transactions': [],
        'profile': {},
        'categoryBudgets': [],
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
