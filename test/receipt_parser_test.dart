import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/expense_category.dart';
import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/deduplication_service.dart';
import 'package:expense_intelligence/services/ocr_line_extractor.dart';
import 'package:expense_intelligence/services/receipt_app_detector.dart';
import 'package:expense_intelligence/services/receipt_app_kind.dart';
import 'package:expense_intelligence/services/receipt_parser.dart';
import 'package:expense_intelligence/services/receipt_type_classifier.dart';
import 'package:expense_intelligence/services/receipt_uid_extractor.dart';
import 'package:expense_intelligence/services/transaction_parser.dart';

OcrDocument _doc(String fullText, List<OcrLine> lines) =>
    OcrDocument(fullText: fullText, lines: lines);

void main() {
  group('ReceiptAppDetector', () {
    test('detects Paytm receipt', () {
      expect(
        ReceiptAppDetector.detect('paytm Paid Successfully UPI Ref No 301855032423'),
        ReceiptAppKind.paytm,
      );
    });

    test('detects PhonePe receipt', () {
      expect(
        ReceiptAppDetector.detect('PhonePe Transaction Successful PhonePe Transaction ID'),
        ReceiptAppKind.phonePe,
      );
    });

    test('detects Google Pay receipt', () {
      expect(
        ReceiptAppDetector.detect('Google Pay UPI transaction ID Google transaction ID'),
        ReceiptAppKind.googlePay,
      );
    });

    test('detects BHIM receipt', () {
      expect(
        ReceiptAppDetector.detect('BHIM Paid to Google Banking Name Google Play'),
        ReceiptAppKind.bhim,
      );
    });
  });

  group('ReceiptParser app templates', () {
    test('Paytm paid receipt — Flipkart ₹206', () {
      final doc = _doc(
        'paytm\nPaid Successfully\n₹206\nRupees Two Hundred Six Only\nTo: Flipkart\nUPI Ref No: 301855032423\n11:55 PM, 02 May 2026',
        [
          const OcrLine(text: 'paytm', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid Successfully', height: 18, top: 20, lineIndex: 1),
          const OcrLine(text: '₹206', height: 52, top: 45, lineIndex: 2),
          const OcrLine(text: 'Rupees Two Hundred Six Only', height: 12, top: 100, lineIndex: 3),
          const OcrLine(text: 'To: Flipkart', height: 16, top: 130, lineIndex: 4),
          const OcrLine(text: 'UPI Ref No: 301855032423', height: 14, top: 160, lineIndex: 5),
          const OcrLine(text: '11:55 PM, 02 May 2026', height: 12, top: 190, lineIndex: 6),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.confidence, greaterThan(0.8));
      expect(result.app, ReceiptAppKind.paytm);
      expect(result.transaction!.amount, 206);
      expect(result.transaction!.merchant, 'Flipkart');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.paymentSource, PaymentSource.paytm);
      expect(result.transaction!.transactionUid, '301855032423');
    });

    test('PhonePe paid receipt — RAVI SHETTY ₹90', () {
      final doc = _doc(
        'PhonePe\nTransaction Successful\n10:13 am on 23 Jun 2026\nPaid to\nRAVI SHETTY\npaytmqr2810050501011a63vxna6f3v@paytm\n₹90\nUTR: 395725631358',
        [
          const OcrLine(text: 'PhonePe', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Transaction Successful', height: 18, top: 15, lineIndex: 1),
          const OcrLine(text: '10:13 am on 23 Jun 2026', height: 12, top: 40, lineIndex: 2),
          const OcrLine(text: 'Paid to', height: 16, top: 65, lineIndex: 3),
          const OcrLine(text: 'RAVI SHETTY', height: 20, top: 85, lineIndex: 4),
          const OcrLine(text: 'paytmqr2810050501011a63vxna6f3v@paytm', height: 12, top: 110, lineIndex: 5),
          const OcrLine(text: '₹90', height: 44, top: 135, lineIndex: 6),
          const OcrLine(text: 'UTR: 395725631358', height: 12, top: 185, lineIndex: 7),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.phonePe);
      expect(result.transaction!.amount, 90);
      expect(result.transaction!.merchant, 'RAVI SHETTY');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.paymentSource, PaymentSource.phonePe);
      expect(result.transaction!.transactionUid, '395725631358');
    });

    test('Google Pay paid receipt — Swiggy ₹250', () {
      final doc = _doc(
        'Google Pay\nYou paid\n₹250\nCompleted\nTo: Swiggy\nUPI transaction ID 617271958995',
        [
          const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'You paid', height: 16, top: 20, lineIndex: 1),
          const OcrLine(text: '₹250', height: 48, top: 45, lineIndex: 2),
          const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
          const OcrLine(text: 'To: Swiggy', height: 16, top: 130, lineIndex: 4),
          const OcrLine(text: 'UPI transaction ID 617271958995', height: 12, top: 160, lineIndex: 5),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.googlePay);
      expect(result.transaction!.amount, 250);
      expect(result.transaction!.merchant, 'Swiggy');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.paymentSource, PaymentSource.googlePay);
      expect(result.transaction!.transactionUid, '617271958995');
    });

    test('Google Pay credit receipt — received ₹2', () {
      final doc = _doc(
        'Google Pay\nFrom Pundala Murali\n₹2\nCompleted\nTo: PUNUGOTI ASHOKACHARI\nUPI transaction ID 617271958995',
        [
          const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'From Pundala Murali', height: 16, top: 20, lineIndex: 1),
          const OcrLine(text: '₹2', height: 48, top: 45, lineIndex: 2),
          const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
          const OcrLine(text: 'To: PUNUGOTI ASHOKACHARI', height: 16, top: 130, lineIndex: 4),
          const OcrLine(text: 'UPI transaction ID 617271958995', height: 12, top: 160, lineIndex: 5),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.googlePay);
      expect(result.transaction!.amount, 2);
      expect(result.transaction!.merchant, 'Pundala Murali');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.paymentSource, PaymentSource.googlePay);
    });

    test('Paytm OCR rupee misread ?206', () {
      final doc = _doc(
        'paytm\nPaid Successfully\n?206\nTo: Flipkart\nUPI Ref No: 301855032423',
        [
          const OcrLine(text: 'paytm', height: 12, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid Successfully', height: 16, top: 20, lineIndex: 1),
          const OcrLine(text: '?206', height: 44, top: 45, lineIndex: 2),
          const OcrLine(text: 'To: Flipkart', height: 14, top: 100, lineIndex: 3),
          const OcrLine(text: 'UPI Ref No: 301855032423', height: 12, top: 130, lineIndex: 4),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 206);
      expect(result.transaction!.merchant, 'Flipkart');
    });

    test('BHIM paid receipt — Google Play ₹159', () {
      final doc = _doc(
        'BHIM\nPaid to Google\n₹159.00\nBanking Name\nGoogle Play\nTransaction ID\n449065841726\n21st Jun 26, 02:14 pm',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid to Google', height: 18, top: 20, lineIndex: 1),
          const OcrLine(text: '₹159.00', height: 50, top: 45, lineIndex: 2),
          const OcrLine(text: 'Banking Name', height: 12, top: 100, lineIndex: 3),
          const OcrLine(text: 'Google Play', height: 18, top: 120, lineIndex: 4),
          const OcrLine(text: 'Transaction ID', height: 12, top: 150, lineIndex: 5),
          const OcrLine(text: '449065841726', height: 14, top: 170, lineIndex: 6),
          const OcrLine(text: '21st Jun 26, 02:14 pm', height: 12, top: 200, lineIndex: 7),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.bhim);
      expect(result.transaction!.amount, 159);
      expect(result.transaction!.merchant, 'Google Play');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.paymentSource, PaymentSource.bhimUpi);
      expect(result.transaction!.transactionUid, '449065841726');
    });

    test('does not pick UTR as amount on Paytm receipt', () {
      final doc = _doc(
        'paytm Paid Successfully ₹206 UPI Ref No: 301855032423',
        [
          const OcrLine(text: 'paytm', height: 12, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid Successfully', height: 14, top: 20, lineIndex: 1),
          const OcrLine(text: '₹206', height: 40, top: 40, lineIndex: 2),
          const OcrLine(text: '301855032423', height: 40, top: 90, lineIndex: 3),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result!.transaction!.amount, 206);
    });
  });

  group('ReceiptParser geometry', () {
    test('picks largest-font amount line over UTR', () {
      final doc = _doc(
        'Payment Successful\n₹ 500\nUTR 123456789012\nPaid to Shop',
        [
          const OcrLine(text: 'Payment Successful', height: 18, top: 0, lineIndex: 0),
          const OcrLine(text: '₹ 500', height: 48, top: 30, lineIndex: 1),
          const OcrLine(text: 'UTR 123456789012', height: 14, top: 90, lineIndex: 2),
          const OcrLine(text: 'Paid to Shop', height: 16, top: 120, lineIndex: 3),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 500);
      expect(result.transaction!.type, TransactionType.debit);
    });
  });

  group('ReceiptTypeClassifier', () {
    test('money received is credit', () {
      expect(
        ReceiptTypeClassifier.classify('Payment Successful\nMoney Received\n₹100'),
        TransactionType.credit,
      );
    });

    test('paid to is debit', () {
      expect(
        ReceiptTypeClassifier.classify('Payment Successful\n₹100\nPaid to Shop'),
        TransactionType.debit,
      );
    });
  });

  group('ReceiptUidExtractor', () {
    test('extracts UTR and fingerprint', () {
      const text = 'Paid to Shop UTR 987654321098 Amount Rs 100';
      expect(ReceiptUidExtractor.extractTransactionUid(text), '987654321098');
      final fp = ReceiptUidExtractor.buildFingerprint(
        amount: 100,
        type: 'debit',
        transactionUid: '987654321098',
      );
      expect(fp, startsWith('uid:'));
    });

    test('parses BHIM ordinal date', () {
      final dt = ReceiptUidExtractor.extractTransactionDateTime('21st Jun 26, 02:14 pm');
      expect(dt, isNotNull);
      expect(dt!.year, 2026);
      expect(dt.month, 6);
      expect(dt.day, 21);
    });
  });

  group('TransactionParser small amounts', () {
    test('PhonePe received 2/- notification', () {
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

  group('DeduplicationService', () {
    test('blocks same transaction UID', () {
      final a = Transaction(
        id: '1',
        amount: 100,
        type: TransactionType.debit,
        rawText: 'Paid',
        captureChannel: CaptureChannel.receipt,
        paymentSource: PaymentSource.phonePe,
        category: ExpenseCategory.other,
        timestamp: DateTime(2026, 6, 20, 10, 0),
        transactionUid: 'ABC123456789',
      );
      final b = a.copyWith(id: '2');
      expect(DeduplicationService.isDuplicate(a, b), isTrue);
    });

    test('does not merge different merchants with same amount', () {
      final a = Transaction(
        id: '1',
        amount: 100,
        type: TransactionType.debit,
        merchant: 'Shop A',
        rawText: 'Paid Rs 100 to Shop A',
        captureChannel: CaptureChannel.notification,
        paymentSource: PaymentSource.phonePe,
        category: ExpenseCategory.other,
        packageName: 'com.phonepe.app',
        timestamp: DateTime(2026, 6, 20, 10, 0),
      );
      final b = Transaction(
        id: '2',
        amount: 100,
        type: TransactionType.debit,
        merchant: 'Shop B',
        rawText: 'Paid Rs 100 to Shop B',
        captureChannel: CaptureChannel.notification,
        paymentSource: PaymentSource.googlePay,
        category: ExpenseCategory.other,
        packageName: 'com.google.android.apps.nbu.paisa.user',
        timestamp: DateTime(2026, 6, 20, 10, 2),
      );

      expect(DeduplicationService.isDuplicate(a, b), isFalse);
    });

    test('merges duplicate payment-app notification updates', () {
      final a = Transaction(
        id: '1',
        amount: 500,
        type: TransactionType.debit,
        rawText: 'Payment Successful ₹500',
        captureChannel: CaptureChannel.notification,
        paymentSource: PaymentSource.phonePe,
        category: ExpenseCategory.other,
        packageName: 'com.phonepe.app',
        timestamp: DateTime(2026, 6, 20, 10, 0),
      );
      final b = Transaction(
        id: '2',
        amount: 500,
        type: TransactionType.debit,
        rawText: 'Paid to Shop Name UTR 123456789012',
        captureChannel: CaptureChannel.notification,
        paymentSource: PaymentSource.phonePe,
        category: ExpenseCategory.other,
        packageName: 'com.phonepe.app',
        timestamp: DateTime(2026, 6, 20, 10, 0, 5),
        transactionUid: '123456789012',
      );

      expect(DeduplicationService.isDuplicate(a, b), isTrue);
    });
  });
}
