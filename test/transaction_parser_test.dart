import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/transaction_parser.dart';
import 'package:expense_intelligence/services/transaction_type_classifier.dart';

void main() {
  group('TransactionTypeClassifier', () {
    test('GPay payment is debit', () {
      expect(
        TransactionTypeClassifier.classify(
          'You paid ₹500.00 to MERCHANT via Google Pay',
          packageName: 'com.google.android.apps.nbu.paisa.user',
        ),
        TransactionType.debit,
      );
    });

    test('GPay paid you is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Mr POONDLA MURALI paid you ₹2.00 Sent using Paytm UPI',
          packageName: 'com.google.android.apps.nbu.paisa.user',
        ),
        TransactionType.credit,
      );
    });

    test('PhonePe received is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Received Rs 1200 from JOHN DOE on PhonePe',
          packageName: 'com.phonepe.app',
        ),
        TransactionType.credit,
      );
    });

    test('Paytm sent is debit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Money sent successfully. Paid Rs 250 to Shop Name',
          packageName: 'net.one97.paytm',
        ),
        TransactionType.debit,
      );
    });

    test('Swiggy order received is debit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Payment of Rs 350 received for your Swiggy order',
          packageName: 'in.swiggy.android',
        ),
        TransactionType.debit,
      );
    });

    test('PhonePe sent to you is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Murali Thammudu sent ₹3 to you. sent ₹3 to you.',
          packageName: 'com.phonepe.app',
        ),
        TransactionType.credit,
      );
    });

    test('PhonePe money transfer sent to person is debit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Money transfer successful ₹1 has been sent to punugoti ashok',
          packageName: 'com.phonepe.app',
        ),
        TransactionType.debit,
      );
    });

    test('Amazon refund credited is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Amazon refund credited ₹500 to your account',
          packageName: 'in.amazon.mShop.android.shopping',
        ),
        TransactionType.credit,
      );
    });

    test('Bank SMS credited is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Your a/c no. XXXXXXXXXXX7690 is credited for Rs.1.00 on 21/06/2026',
          sender: 'VM-APGB-T',
        ),
        TransactionType.credit,
      );
    });
  });

  group('TransactionParser amount extraction', () {
    test('parses rupee symbol amount', () {
      final txn = TransactionParser.parse(
        text: 'Paid ₹1,250.50 to merchant via UPI',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.phonepe.app',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 1250.50);
    });

    test('parses BHIM debit', () {
      final txn = TransactionParser.parse(
        text: 'Rs 500 debited from A/c **1234 on BHIM UPI',
        captureChannel: CaptureChannel.sms,
        timestamp: DateTime.now(),
      );
      expect(txn, isNotNull);
      expect(txn!.type, TransactionType.debit);
    });
  });
}
