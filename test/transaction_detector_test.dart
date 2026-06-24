import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/transaction_detector.dart';
import 'package:expense_intelligence/services/transaction_parser.dart';

void main() {
  group('TransactionDetector promotional rejections', () {
    for (final text in [
      'Payment Successful',
      'Recharge Successful',
      'Transaction Successful',
      'Cashback Available',
      'Offer Unlocked',
      'Reward Points Added',
      'Tap to view your cashback',
    ]) {
      test('rejects: $text', () {
        final result = TransactionDetector.detect(
          text: text,
          packageName: 'com.phonepe.app',
        );
        expect(result.isTransaction, isFalse, reason: text);
      });
    }
  });

  group('TransactionDetector GPay', () {
    test('accepts paid to merchant', () {
      final result = TransactionDetector.detect(
        text: 'You paid ₹250.00 to Swiggy via Google Pay',
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
      expect(result.isTransaction, isTrue);
      expect(result.confidence, greaterThanOrEqualTo(0.50));
    });

    test('rejects payment successful banner', () {
      expect(
        TransactionDetector.detect(
          text: 'Payment Successful',
          packageName: 'com.google.android.apps.nbu.paisa.user',
        ).isTransaction,
        isFalse,
      );
    });

    test('parses as debit transaction', () {
      final txn = TransactionParser.parse(
        text: 'You paid ₹250 to Swiggy via Google Pay',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 250);
      expect(txn.type, TransactionType.debit);
    });
  });

  group('TransactionDetector PhonePe', () {
    test('accepts money received with amount', () {
      final result = TransactionDetector.detect(
        text: 'Received Rs 1200 from JOHN DOE on PhonePe',
        packageName: 'com.phonepe.app',
      );
      expect(result.isTransaction, isTrue);
    });

    test('rejects offer unlocked', () {
      expect(
        TransactionDetector.detect(
          text: 'Offer Unlocked! Complete 3 payments to win rewards',
          packageName: 'com.phonepe.app',
        ).isTransaction,
        isFalse,
      );
    });

    test('parses small received amount', () {
      final txn = TransactionParser.parse(
        text: 'Money received Rs 2/- from JOHN DOE on PhonePe',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.phonepe.app',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 2);
      expect(txn.type, TransactionType.credit);
    });
  });

  group('TransactionDetector Paytm', () {
    test('accepts paid with merchant', () {
      final result = TransactionDetector.detect(
        text: 'Money sent successfully. Paid Rs 250 to Shop Name',
        packageName: 'net.one97.paytm',
      );
      expect(result.isTransaction, isTrue);
    });

    test('rejects recharge successful without amount', () {
      expect(
        TransactionDetector.detect(
          text: 'Recharge Successful',
          packageName: 'net.one97.paytm',
        ).isTransaction,
        isFalse,
      );
    });

    test('accepts recharge with amount', () {
      expect(
        TransactionDetector.detect(
          text: 'Your recharge of Rs 299 is successful',
          packageName: 'net.one97.paytm',
        ).isTransaction,
        isTrue,
      );
    });
  });

  group('TransactionDetector OTP rejection', () {
    test('rejects Zomato OTP with transaction amount', () {
      final result = TransactionDetector.detect(
        text: '699785 is the OTP for Trxn. of INR 240.84 at ZOMATO',
        packageName: 'com.google.android.apps.messaging',
      );
      expect(result.isTransaction, isFalse);
      expect(result.rejectReason, 'otp_message');
    });

    test('rejects verification code message', () {
      final result = TransactionDetector.detect(
        text: 'Your verification code is 123456 for payment of Rs 500',
        packageName: 'com.phonepe.app',
      );
      expect(result.isTransaction, isFalse);
      expect(result.rejectReason, 'otp_message');
    });
  });

  group('TransactionDetector PhonePe credit/debit', () {
    test('accepts sent to you credit notification', () {
      final result = TransactionDetector.detect(
        text: 'sent ₹1 to you.',
        packageName: 'com.phonepe.app',
      );
      expect(result.isTransaction, isTrue);
    });

    test('GPay paid you is credit', () {
      final txn = TransactionParser.parse(
        text: 'Mr POONDLA MURALI paid you ₹2.00 Sent using Paytm UPI',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 2);
      expect(txn.type, TransactionType.credit);
    });

    test('parses sent to you as credit', () {
      final txn = TransactionParser.parse(
        text: 'sent ₹3 to you.',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.phonepe.app',
      );
      expect(txn, isNotNull);
      expect(txn!.amount, 3);
      expect(txn.type, TransactionType.credit);
    });

    test('accepts paid to merchant debit', () {
      final result = TransactionDetector.detect(
        text: '₹250 paid to Swiggy',
        packageName: 'com.phonepe.app',
      );
      expect(result.isTransaction, isTrue);
    });

    test('parses paid to merchant as debit', () {
      final txn = TransactionParser.parse(
        text: '₹250 paid to Swiggy',
        captureChannel: CaptureChannel.notification,
        timestamp: DateTime.now(),
        packageName: 'com.phonepe.app',
      );
      expect(txn, isNotNull);
      expect(txn!.type, TransactionType.debit);
    });
  });

  group('TransactionDetector bank debit/credit', () {
    test('accepts bank debit SMS', () {
      final result = TransactionDetector.detect(
        text: 'Rs 500 debited from A/c **1234 on 20-06-26 UPI/123456789012',
        channel: CaptureChannel.sms,
        sender: 'VM-HDFCBK',
      );
      expect(result.isTransaction, isTrue);
    });

    test('accepts bank credit SMS', () {
      final result = TransactionDetector.detect(
        text: 'INR 5000 credited to your A/c XX1234. Avl Bal Rs 25000',
        channel: CaptureChannel.sms,
        sender: 'AD-SBIINB',
      );
      expect(result.isTransaction, isTrue);
    });

    test('accepts debited by INR bank SMS', () {
      final result = TransactionDetector.detect(
        text: 'Acct XX4938 debited by INR 15.00 on 24-JUN-26',
        channel: CaptureChannel.sms,
        sender: 'VM-HDFCBK',
      );
      expect(result.isTransaction, isTrue);
    });

    test('rejects promotional bank SMS', () {
      expect(
        TransactionDetector.detect(
          text: 'Get 10% cashback on your next UPI payment. Offer unlocked!',
          channel: CaptureChannel.sms,
          sender: 'VM-HDFCBK',
        ).isTransaction,
        isFalse,
      );
    });
  });

  group('TransactionDetector cashback and promotional', () {
    test('rejects cashback available', () {
      expect(
        TransactionDetector.detect(
          text: 'Cashback Available! Get Rs 50 on your next payment',
          packageName: 'com.phonepe.app',
        ).isTransaction,
        isFalse,
      );
    });

    test('rejects scratch card promo', () {
      expect(
        TransactionDetector.detect(
          text: 'Scratch card unlocked! Win up to Rs 1000 cashback',
          packageName: 'net.one97.paytm',
        ).isTransaction,
        isFalse,
      );
    });
  });

  group('TransactionDetector amount-only rejection', () {
    test('rejects bare amount without transaction keywords', () {
      final result = TransactionDetector.detect(
        text: 'INR 240.84 at ZOMATO',
        packageName: 'com.phonepe.app',
      );
      expect(result.isTransaction, isFalse);
      expect(result.rejectReason, anyOf('amount_only', 'insufficient_evidence'));
    });
  });

  group('TransactionDetector reward points false positive', () {
    test('rejects points-only message', () {
      expect(
        TransactionDetector.detect(
          text: '500 reward points added to your wallet',
          packageName: 'net.one97.paytm',
        ).isTransaction,
        isFalse,
      );
    });
  });

  group('TransactionDetector receipt bypass', () {
    test('allows receipt channel without strict gate', () {
      expect(
        TransactionDetector.detect(
          text: 'Payment Successful',
          channel: CaptureChannel.receipt,
        ).isTransaction,
        isTrue,
      );
    });
  });
}
