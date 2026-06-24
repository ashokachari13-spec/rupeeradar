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

    test('GPay receipt OCR — From header + Sent using + To: detail is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Google Pay\nFrom Pundala Murali\n₹2\nCompleted\n'
          'To: PUNUGOTI ASHOKACHARI\nSent using Paytm UPI',
          packageName: 'com.google.android.apps.nbu.paisa.user',
        ),
        TransactionType.credit,
      );
    });

    test('PhonePe receipt OCR — Received from is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Transaction Successful\n10:04 pm on 21 Jun 2026\nReceived from\n'
          'Murali Thammudu\nCredited to\nXXXXXX4938\n₹1',
          packageName: 'com.phonepe.app',
        ),
        TransactionType.credit,
      );
    });

    test('Paytm receipt OCR — Money Received + To: detail is credit', () {
      expect(
        TransactionTypeClassifier.classify(
          'paytm\nMoney Received\n₹2\nFrom: Mr POONDLA MURALI\nTo: Punugoti Ashokachari',
          packageName: 'net.one97.paytm',
        ),
        TransactionType.credit,
      );
    });

    test('PhonePe receipt OCR — Paid to is debit', () {
      expect(
        TransactionTypeClassifier.classify(
          'Transaction Successful\nPaid to\nRAVI SHETTY\nDebited from\nXXXXXX4938\n₹90',
          packageName: 'com.phonepe.app',
        ),
        TransactionType.debit,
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
      expect(txn!.amount, 500);
      expect(txn.type, TransactionType.debit);
    });

    test('parses bank SMS debited by INR', () {
      final txn = TransactionParser.parse(
        text:
            'Dear Customer, Acct XX4938 debited by INR 15.00 on 24-JUN-26 UPI/zomato@hdfcbank',
        captureChannel: CaptureChannel.sms,
        timestamp: DateTime.now(),
        sender: 'VM-HDFCBK',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 15);
      expect(txn.type, TransactionType.debit);
    });

    test('parses Paytm money received SMS', () {
      final txn = TransactionParser.parse(
        text:
            'Money Received! Rs.2.00 added to your Paytm Wallet from Mr POONDLA MURALI',
        captureChannel: CaptureChannel.sms,
        timestamp: DateTime.now(),
        sender: 'AD-PAYTMB',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 2);
      expect(txn.type, TransactionType.credit);
    });

    test('parses Rs has been debited SMS', () {
      final txn = TransactionParser.parse(
        text: 'Rs.15.00 has been debited from your A/c **4938 on 24-Jun-26',
        captureChannel: CaptureChannel.sms,
        timestamp: DateTime.now(),
        sender: 'VM-SBIINB',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 15);
    });

    test('picks txn amount over available balance in SMS', () {
      final txn = TransactionParser.parse(
        text: 'INR 15.00 debited from a/c *4938. Avl Bal INR 50000',
        captureChannel: CaptureChannel.sms,
        timestamp: DateTime.now(),
        sender: 'VM-HDFCBK',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 15);
    });
  });
}
