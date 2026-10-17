import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/expense_category.dart';
import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/deduplication_service.dart';
import 'package:expense_intelligence/services/ocr_line_extractor.dart';
import 'package:expense_intelligence/services/receipt_app_detector.dart';
import 'package:expense_intelligence/services/receipt_app_kind.dart';
import 'package:expense_intelligence/services/receipt_parser.dart';
import 'package:expense_intelligence/services/receipt_text_utils.dart';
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

    test('BHIM template wins over Paytm when Banking Name + Paid to present', () {
      expect(
        ReceiptAppDetector.detect(
          'Banking Name\nGoogle Play\nPaid to Google\n'
          'UPI Ref No: 120010941796\nBHARAT INTERFACE FOR MONEY\nBHIM | UPI',
        ),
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

    test('Google Pay credit receipt — From Pundala Murali ₹2 (user sample)', () {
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
      expect(result.transaction!.transactionUid, '617271958995');
    });

    test('Google Pay credit is not misclassified as debit when To: line present', () {
      expect(
        ReceiptTypeClassifier.classify(
          'Google Pay\nFrom Pundala Murali\n₹2\nCompleted\nTo: PUNUGOTI ASHOKACHARI',
          lines: [
            const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
            const OcrLine(text: 'From Pundala Murali', height: 16, top: 20, lineIndex: 1),
            const OcrLine(text: '₹2', height: 48, top: 45, lineIndex: 2),
            const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
            const OcrLine(text: 'To: PUNUGOTI ASHOKACHARI', height: 16, top: 130, lineIndex: 4),
          ],
        ),
        TransactionType.credit,
      );
    });

    test('Google Pay debit receipt — Zomato ₹15 (user sample)', () {
      final doc = _doc(
        'Google Pay\nBEYOND HORIZONS TRAVEL PRIVATE LIMIT\n₹15\nCompleted\n'
        '24 Jun 2026, 5:53 am\nFrom PUNUGOTI ASHOKACHARI (State Bank of India)\n'
        'ashokachari0412@oksbi\nTo Zomato\nzomato.eternaltsp.payu@hdfcbank\n'
        'UPI transaction ID 617587697825\nGoogle transaction ID CICAgNjt2piAVQ',
        [
          const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'BEYOND HORIZONS TRAVEL PRIVATE LIMIT', height: 16, top: 15, lineIndex: 1),
          const OcrLine(text: '₹15', height: 52, top: 40, lineIndex: 2),
          const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
          const OcrLine(text: '24 Jun 2026, 5:53 am', height: 12, top: 120, lineIndex: 4),
          const OcrLine(text: 'From PUNUGOTI ASHOKACHARI (State Bank of India)', height: 14, top: 150, lineIndex: 5),
          const OcrLine(text: 'ashokachari0412@oksbi', height: 12, top: 170, lineIndex: 6),
          const OcrLine(text: 'To Zomato', height: 16, top: 200, lineIndex: 7),
          const OcrLine(text: 'zomato.eternaltsp.payu@hdfcbank', height: 12, top: 220, lineIndex: 8),
          const OcrLine(text: 'UPI transaction ID 617587697825', height: 12, top: 250, lineIndex: 9),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.googlePay);
      expect(result.transaction!.amount, 15);
      expect(result.transaction!.merchant, 'Zomato');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.transactionUid, '617587697825');
    });

    test('Google Pay strict rules — RECEIVED sample (From Gs GANESH ₹500)', () {
      final doc = _doc(
        'From Gs GANESH\n+91 93607 02739\n500\n125294086320\n'
        '25 Jun 2026, 6:13 pm\nState Bank of India 4938\nUPI transaction ID\n'
        'Completed\nTo: PUNUGOTI ASHOKACHARI\nFrom: RAJAGANESH GS (HDFC Bank)\n'
        'Google Pay • ashokachari0412@oksbi\nGoogle transaction ID\nCICAgNjdqJHYRW',
        [
          const OcrLine(text: 'From Gs GANESH', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '+91 93607 02739', height: 28, top: 75, lineIndex: 1),
          const OcrLine(text: '500', height: 44, top: 120, lineIndex: 2),
          const OcrLine(text: '125294086320', height: 28, top: 170, lineIndex: 3),
          const OcrLine(text: '25 Jun 2026, 6:13 pm', height: 28, top: 210, lineIndex: 4),
          const OcrLine(text: 'State Bank of India 4938', height: 28, top: 250, lineIndex: 5),
          const OcrLine(text: 'UPI transaction ID', height: 25, top: 290, lineIndex: 6),
          const OcrLine(text: 'Completed', height: 25, top: 330, lineIndex: 7),
          const OcrLine(text: 'To: PUNUGOTI ASHOKACHARI', height: 28, top: 370, lineIndex: 8),
          const OcrLine(text: 'From: RAJAGANESH GS (HDFC Bank)', height: 28, top: 410, lineIndex: 9),
          const OcrLine(text: 'Google transaction ID', height: 25, top: 450, lineIndex: 10),
          const OcrLine(text: 'CICAgNjdqJHYRW', height: 28, top: 490, lineIndex: 11),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.googlePay);
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.amount, 500);
      expect(result.transaction!.merchant, 'Gs GANESH');
      expect(result.transaction!.transactionUid, '125294086320');
    });

    test('Google Pay strict rules — RECEIVED without OCR amount pre-fills fields', () {
      final doc = _doc(
        'From Murali Pundla\n+9178424 03035\n21 Jun 2026, 10:05 pm\n'
        'UPI transaction ID\nTesting\nState Bank of India 4938\n653814828496\n'
        'Completed\nTo: PUNUGOTI ASHOKACHARI\nFrom: Mr POONDLA MURALI1 (Bank Of Maharashtra)\n'
        'Google transaction ID\nCICAgNiNrfW8OQ',
        [
          const OcrLine(text: 'From Murali Pundla', height: 32, top: 390, lineIndex: 0),
          const OcrLine(text: '+9178424 03035', height: 37, top: 444, lineIndex: 1),
          const OcrLine(text: '21 Jun 2026, 10:05 pm', height: 35, top: 969, lineIndex: 2),
          const OcrLine(text: 'UPI transaction ID', height: 37, top: 1285, lineIndex: 3),
          const OcrLine(text: 'Testing', height: 41, top: 743, lineIndex: 4),
          const OcrLine(text: 'State Bank of India 4938', height: 33, top: 1146, lineIndex: 5),
          const OcrLine(text: '653814828496', height: 30, top: 1351, lineIndex: 6),
          const OcrLine(text: 'Completed', height: 37, top: 857, lineIndex: 7),
          const OcrLine(text: 'To: PUNUGOTI ASHOKACHARI', height: 30, top: 1443, lineIndex: 8),
          const OcrLine(text: 'From: Mr POONDLA MURALI1 (Bank Of Maharashtra)', height: 36, top: 1596, lineIndex: 9),
          const OcrLine(text: 'Google transaction ID', height: 37, top: 1806, lineIndex: 10),
          const OcrLine(text: 'CICAgNiNrfW8OQ', height: 38, top: 1869, lineIndex: 11),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.googlePay);
      expect(result.hasAmount, isFalse);
      expect(result.needsAttention, isTrue);
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.merchant, 'Murali Pundla');
      expect(result.transaction!.transactionUid, '653814828496');
      expect(result.transaction!.amount, 0);
      expect(result.parseNotes, contains('amount not detected'));
    });

    test('PhonePe credit receipt — Ganesh ₹2 footer amount (OCR layout from device)', () {
      final doc = _doc(
        'Transaction Successful\n02:57 pm on 21 Jun 2026\nReceived from\n'
        'Ganesh 10d\n+919360702739\nBanking Name : Rajaganesh G S\n'
        'Transfer Details\nPhonePe Transaction ID T2606211457403635158127\n'
        'Credited to\nXXXXXX4938\n2\nUTR: 424970310656',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '02:57 pm on 21 Jun 2026', height: 28, top: 79, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'Ganesh 10d', height: 30, top: 276, lineIndex: 3),
          const OcrLine(text: '+919360702739', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: 'Banking Name : Rajaganesh G S', height: 32, top: 453, lineIndex: 5),
          const OcrLine(text: 'Transfer Details', height: 38, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2606211457403635158127', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: '2', height: 31, top: 868, lineIndex: 14),
          const OcrLine(text: 'UTR: 424970310656', height: 29, top: 949, lineIndex: 11),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.phonePe);
      expect(result.confidence, greaterThanOrEqualTo(0.85));
      expect(result.parseNotes, contains('phonePe'));
      expect(result.transaction!.amount, 2);
      expect(result.transaction!.merchant, 'Rajaganesh G S');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '424970310656');
      expect(result.transaction!.timestamp.hour, 14);
      expect(result.transaction!.timestamp.minute, 57);
    });

    test('PhonePe strict rules — RECEIVED sample (T4 footer, Murali)', () {
      final doc = _doc(
        'Transaction Successful\n03:47 pm on 21 Jun 2026\nReceived from\n'
        'Murali Thammudu\n+917842403035\nBanking Name : Pundala Murali\n'
        'E Transfer Details\nPhonePe Transaction ID T2606211547474943313794\n'
        'Credited to\nXXXXXX4938\nUTR: 938446634028\nPowered by\nLPID AXIS BANK\nT4',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '03:47 pm on 21 Jun 2026', height: 31, top: 76, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'Murali Thammudu', height: 40, top: 271, lineIndex: 3),
          const OcrLine(text: '+917842403035', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: 'Banking Name : Pundala Murali', height: 31, top: 453, lineIndex: 5),
          const OcrLine(text: 'E Transfer Details', height: 36, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2606211547474943313794', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: 'UTR: 938446634028', height: 29, top: 949, lineIndex: 11),
          const OcrLine(text: 'LPID AXIS BANK', height: 32, top: 1154, lineIndex: 13),
          const OcrLine(text: 'T4', height: 33, top: 866, lineIndex: 14),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.type, TransactionType.credit);
      expect(result.transaction!.amount, 4);
      expect(result.transaction!.merchant, 'Murali Thammudu');
      expect(result.transaction!.transactionUid, '938446634028');
    });

    test('PhonePe strict rules — SPENT sample (R header, 785 footer, RAVISHETTY)', () {
      final doc = _doc(
        'Transaction Successful\nR\n03:13 pm on 26 Jun 2026\nPaid to\n'
        'RAVISHETTY\nXXXXXX6764-2@ibl\nBanking Name : Ravishetty\n'
        'EE Transfer Details\nPhonePe Transaction ID T2606261513078291268465\n'
        'Debited from\nXXXXXX4938\nUTR: 782709036351\nPowered by\nUPI I YES BANK\n785\n785',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: 'R', height: 28, top: 70, lineIndex: 1),
          const OcrLine(text: '03:13 pm on 26 Jun 2026', height: 31, top: 100, lineIndex: 2),
          const OcrLine(text: 'Paid to', height: 31, top: 186, lineIndex: 3),
          const OcrLine(text: 'RAVISHETTY', height: 40, top: 271, lineIndex: 4),
          const OcrLine(text: 'XXXXXX6764-2@ibl', height: 28, top: 334, lineIndex: 5),
          const OcrLine(text: 'Banking Name : Ravishetty', height: 31, top: 453, lineIndex: 6),
          const OcrLine(text: 'EE Transfer Details', height: 36, top: 574, lineIndex: 7),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 8),
          const OcrLine(text: 'T2606261513078291268465', height: 28, top: 718, lineIndex: 9),
          const OcrLine(text: 'Debited from', height: 25, top: 799, lineIndex: 10),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 11),
          const OcrLine(text: 'UTR: 782709036351', height: 29, top: 949, lineIndex: 12),
          const OcrLine(text: '785', height: 33, top: 1100, lineIndex: 15),
          const OcrLine(text: '785', height: 33, top: 1140, lineIndex: 16),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.type, TransactionType.debit);
      expect(result.transaction!.amount, 85);
      expect(result.transaction!.merchant, 'RAVISHETTY');
      expect(result.transaction!.transactionUid, '782709036351');
    });

    test('PhonePe spent — bare 740 without ₹ marker stays ₹740 (GONGURA HOTEL)', () {
      final doc = _doc(
        'Transaction Successful\n08:08 pm on 16 Oct 2026\nPaid to\nGONGURA HOTEL\n'
        'Q871654752@ybl\n740\nPayment Details\nPhonePe Transaction ID\n'
        'T2610162008012224391586\nDebited from\nXXXXXX4938\n740\nUTR: 363851492521',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '08:08 pm on 16 Oct 2026', height: 31, top: 100, lineIndex: 1),
          const OcrLine(text: 'Paid to', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'GONGURA HOTEL', height: 40, top: 271, lineIndex: 3),
          const OcrLine(text: 'Q871654752@ybl', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: '740', height: 40, top: 275, lineIndex: 5),
          const OcrLine(text: 'Payment Details', height: 36, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2610162008012224391586', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Debited from', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: '740', height: 40, top: 870, lineIndex: 11),
          const OcrLine(text: 'UTR: 363851492521', height: 29, top: 949, lineIndex: 12),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 740);
    });

    test('PhonePe credit — 73,000 OCR misread (₹→7) resolves to ₹3,000', () {
      final doc = _doc(
        'Transaction Successful\n12:09 pm on 21 Jun 2026\nReceived from\n'
        'Vishnu Babai\n+919790638199\nBanking Name : Vishnuprasanth U\n'
        'E Transfer Details\nPhonePe Transaction ID T2606211209351737858076\n'
        'Credited to\nXXXXXX4938\nUTR:939040025683\nPowered by\nUPILYES BANK\n'
        '73,000\n73,000',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '12:09 pm on 21 Jun 2026', height: 34, top: 75, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: '73,000', height: 41, top: 273, lineIndex: 14),
          const OcrLine(text: 'Vishnu Babai', height: 32, top: 275, lineIndex: 3),
          const OcrLine(text: '+919790638199', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: 'Banking Name : Vishnuprasanth U', height: 32, top: 453, lineIndex: 5),
          const OcrLine(text: 'E Transfer Details', height: 36, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2606211209351737858076', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: '73,000', height: 43, top: 864, lineIndex: 15),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: 'UTR:939040025683', height: 29, top: 949, lineIndex: 11),
          const OcrLine(text: 'Powered by', height: 33, top: 1103, lineIndex: 12),
          const OcrLine(text: 'UPILYES BANK', height: 29, top: 1154, lineIndex: 13),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.type, TransactionType.credit);
      expect(result.transaction!.amount, 3000);
      expect(result.transaction!.merchant, 'Vishnu Babai');
    });

    test('PhonePe credit — 7,300 payment keeps raw amount (7 is thousands digit)', () {
      final doc = _doc(
        'Transaction Successful\n12:09 pm on 21 Jun 2026\nReceived from\n'
        'Someone\nCredited to\nXXXXXX4938\n7,300\n7,300',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '12:09 pm on 21 Jun 2026', height: 34, top: 75, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'Someone', height: 32, top: 275, lineIndex: 3),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 4),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 5),
          const OcrLine(text: '7,300', height: 43, top: 900, lineIndex: 6),
          const OcrLine(text: '7,300', height: 43, top: 950, lineIndex: 7),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 7300);
    });

    test('PhonePe paid — bare 1,000 in header zone', () {
      final doc = _doc(
        'Transaction Successful\nPaid to\n1,000\nDoddepalli Narayana Mama\n'
        'Debited from\n1,000\nUTR: 123456789012',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: 'Paid to', height: 31, top: 186, lineIndex: 1),
          const OcrLine(text: '1,000', height: 41, top: 272, lineIndex: 2),
          const OcrLine(text: 'Doddepalli Narayana Mama', height: 32, top: 280, lineIndex: 3),
          const OcrLine(text: 'Debited from', height: 25, top: 799, lineIndex: 4),
          const OcrLine(text: '1,000', height: 43, top: 864, lineIndex: 5),
          const OcrLine(text: 'UTR: 123456789012', height: 29, top: 949, lineIndex: 6),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.type, TransactionType.debit);
      expect(result.transaction!.amount, 1000);
      expect(result.transaction!.merchant, 'Doddepalli Narayana Mama');
    });

    test('PhonePe RECEIVED with amount line missing — Murali1 is a name, not ₹1', () {
      final doc = _doc(
        'Transaction Successful\n10:04 pm on 21 Jun 2026\nReceived from\n'
        'Murali Thammudu\n+917842403035\nBanking Name : Mr Poondla Murali1\n'
        'Transfer Details\nPhonePe Transaction ID T2606212204145798854835\n'
        'Credited to\nXXXXXX4938\nUTR: 503437928658',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '10:04 pm on 21 Jun 2026', height: 31, top: 76, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'Murali Thammudu', height: 40, top: 271, lineIndex: 3),
          const OcrLine(text: '+917842403035', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: 'Banking Name : Mr Poondla Murali1', height: 31, top: 453, lineIndex: 5),
          const OcrLine(text: 'Transfer Details', height: 36, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2606212204145798854835', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: 'UTR: 503437928658', height: 29, top: 949, lineIndex: 11),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.type, TransactionType.credit);
      // The banking name really is "Mr Poondla Murali1" (seen on a ₹1,000
      // receipt) — never guess the amount from digits inside a name.
      expect(result.hasAmount, isFalse);
      expect(result.needsAttention, isTrue);
      expect(result.transaction!.merchant, 'Murali Thammudu');
    });

    test('PhonePe credit receipt — Murali T4 OCR misread strips leading letter (device logs)', () {
      final doc = _doc(
        'Transaction Successful\n03:47 pm on 21 Jun 2026\nReceived from\n'
        'Murali Thammudu\n+917842403035\nBanking Name : Pundala Murali\n'
        'Transfer Details\nPhonePe Transaction ID T2606211547474943313794\n'
        'Credited to\nXXXXXX4938\nUTR: 938446634028',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: '03:47 pm on 21 Jun 2026', height: 31, top: 76, lineIndex: 1),
          const OcrLine(text: 'Received from', height: 31, top: 186, lineIndex: 2),
          const OcrLine(text: 'Murali Thammudu', height: 40, top: 271, lineIndex: 3),
          const OcrLine(text: '+917842403035', height: 28, top: 334, lineIndex: 4),
          const OcrLine(text: 'Banking Name : Pundala Murali', height: 31, top: 453, lineIndex: 5),
          const OcrLine(text: 'Transfer Details', height: 36, top: 574, lineIndex: 6),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 662, lineIndex: 7),
          const OcrLine(text: 'T2606211547474943313794', height: 28, top: 718, lineIndex: 8),
          const OcrLine(text: 'Credited to', height: 25, top: 799, lineIndex: 9),
          const OcrLine(text: 'T4', height: 33, top: 866, lineIndex: 14),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 869, lineIndex: 10),
          const OcrLine(text: 'UTR: 938446634028', height: 29, top: 949, lineIndex: 11),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.phonePe);
      expect(result.parseNotes, contains('phonePe'));
      expect(result.transaction!.amount, 4);
      expect(result.transaction!.merchant, 'Murali Thammudu');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '938446634028');
    });

    test('PhonePe credit receipt — Murali Thammudu ₹1 (user sample)', () {
      final doc = _doc(
        'PhonePe\nTransaction Successful\n10:04 pm on 21 Jun 2026\nReceived from\n'
        'Murali Thammudu\n+917842403035\nBanking Name Mr Poondla Murali1\n₹1\n'
        'Transfer Details\nPhonePe Transaction ID T2606212204145798854835\n'
        'Credited to\nXXXXXX4938\n₹1\nUTR 503437928658',
        [
          const OcrLine(text: 'PhonePe', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Transaction Successful', height: 18, top: 15, lineIndex: 1),
          const OcrLine(text: '10:04 pm on 21 Jun 2026', height: 12, top: 40, lineIndex: 2),
          const OcrLine(text: 'Received from', height: 16, top: 65, lineIndex: 3),
          const OcrLine(text: 'Murali Thammudu', height: 20, top: 85, lineIndex: 4),
          const OcrLine(text: '+917842403035', height: 12, top: 110, lineIndex: 5),
          const OcrLine(text: 'Banking Name Mr Poondla Murali1', height: 14, top: 130, lineIndex: 6),
          const OcrLine(text: '₹1', height: 44, top: 155, lineIndex: 7),
          const OcrLine(text: 'Transfer Details', height: 14, top: 210, lineIndex: 8),
          const OcrLine(text: 'PhonePe Transaction ID T2606212204145798854835', height: 12, top: 230, lineIndex: 9),
          const OcrLine(text: 'Credited to', height: 14, top: 260, lineIndex: 10),
          const OcrLine(text: 'XXXXXX4938', height: 12, top: 280, lineIndex: 11),
          const OcrLine(text: 'UTR 503437928658', height: 12, top: 320, lineIndex: 12),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.phonePe);
      expect(result.transaction!.amount, 1);
      expect(result.transaction!.merchant, 'Murali Thammudu');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '503437928658');
    });

    test('Paytm credit receipt — Mr POONDLA MURALI ₹2 (user sample)', () {
      final doc = _doc(
        'paytm\nMoney Received\n₹2\nRupees Two Only\nTesting\n'
        'From: Mr POONDLA MURALI\n7842403035@ptaxis\nTo: Punugoti Ashokachari\n'
        'UPI Ref No 617206003995\n04:03 PM, 21 Jun 2026',
        [
          const OcrLine(text: 'paytm', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Money Received', height: 18, top: 20, lineIndex: 1),
          const OcrLine(text: '₹2', height: 52, top: 45, lineIndex: 2),
          const OcrLine(text: 'Rupees Two Only', height: 12, top: 100, lineIndex: 3),
          const OcrLine(text: 'From: Mr POONDLA MURALI', height: 16, top: 130, lineIndex: 4),
          const OcrLine(text: '7842403035@ptaxis', height: 12, top: 155, lineIndex: 5),
          const OcrLine(text: 'To: Punugoti Ashokachari', height: 14, top: 175, lineIndex: 6),
          const OcrLine(text: 'UPI Ref No 617206003995', height: 12, top: 200, lineIndex: 7),
          const OcrLine(text: '04:03 PM, 21 Jun 2026', height: 12, top: 225, lineIndex: 8),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.paytm);
      expect(result.transaction!.amount, 2);
      expect(result.transaction!.merchant, 'Mr POONDLA MURALI');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '617206003995');
    });

    test('Paytm credit receipt — bare amount 2 without rupee symbol (user OCR)', () {
      final doc = _doc(
        'paytm\nMoney Received\n2\nRupees Two Only\nTesting\n'
        'From: Mr POONDLA MURALI\nUPI ID: 7842403035@ptaxis\nTo: Punugoti Ashokachari\n'
        'UPI Ref No: 617206003995\n04:03 PM, 21 Jun 2026',
        [
          const OcrLine(text: 'paytm', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Money Received', height: 18, top: 20, lineIndex: 1),
          const OcrLine(text: '2', height: 52, top: 45, lineIndex: 2),
          const OcrLine(text: 'Rupees Two Only', height: 12, top: 100, lineIndex: 3),
          const OcrLine(text: 'Testing', height: 12, top: 115, lineIndex: 4),
          const OcrLine(text: 'From: Mr POONDLA MURALI', height: 16, top: 130, lineIndex: 5),
          const OcrLine(text: 'UPI ID: 7842403035@ptaxis', height: 12, top: 155, lineIndex: 6),
          const OcrLine(text: 'To: Punugoti Ashokachari', height: 14, top: 175, lineIndex: 7),
          const OcrLine(text: 'UPI Ref No: 617206003995', height: 12, top: 200, lineIndex: 8),
          const OcrLine(text: '04:03 PM, 21 Jun 2026', height: 12, top: 225, lineIndex: 9),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 2);
      expect(result.transaction!.merchant, 'Mr POONDLA MURALI');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '617206003995');
    });

    test('Paytm debit receipt — Flipkart bare 147, To before amount (user OCR)', () {
      final doc = _doc(
        'paytm\nPaid Successfully\nTo: Flipkart\n147\n'
        'Rupees One Hundred Forty Seven Only\nUPI_PAY\n'
        'UPI ID: flipkart.hypg@yespay\nFrom: Punugoti Ashokachari\n'
        'UPI Ref No: 612206896930\n11:48 PM, 02 May 2026',
        [
          const OcrLine(text: 'paytm', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid Successfully', height: 18, top: 20, lineIndex: 1),
          const OcrLine(text: 'To: Flipkart', height: 16, top: 45, lineIndex: 2),
          const OcrLine(text: '147', height: 52, top: 70, lineIndex: 3),
          const OcrLine(text: 'Rupees One Hundred Forty Seven Only', height: 12, top: 130, lineIndex: 4),
          const OcrLine(text: 'UPI_PAY', height: 12, top: 150, lineIndex: 5),
          const OcrLine(text: 'UPI ID: flipkart.hypg@yespay', height: 12, top: 170, lineIndex: 6),
          const OcrLine(text: 'From: Punugoti Ashokachari', height: 14, top: 190, lineIndex: 7),
          const OcrLine(text: 'UPI Ref No: 612206896930', height: 12, top: 215, lineIndex: 8),
          const OcrLine(text: '11:48 PM, 02 May 2026', height: 12, top: 240, lineIndex: 9),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.transaction!.amount, 147);
      expect(result.transaction!.merchant, 'Flipkart');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.transactionUid, '612206896930');
    });

    test('Google Pay debit receipt — You paid Swiggy ₹250', () {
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

    test('GPay OCR rupee misread z2 and 72', () {
      for (final amountLine in ['z2', 'Z2', '72', '7 2', '?2']) {
        final doc = _doc(
          'Google Pay\nFrom Pundala Murali\n$amountLine\nCompleted\nTo: ASHOK',
          [
            const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
            const OcrLine(text: 'From Pundala Murali', height: 16, top: 20, lineIndex: 1),
            OcrLine(text: amountLine, height: 48, top: 45, lineIndex: 2),
            const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
            const OcrLine(text: 'To: ASHOK', height: 16, top: 130, lineIndex: 4),
          ],
        );
        final result = ReceiptParser.parseDocument(doc);
        expect(result?.transaction?.amount, 2, reason: 'failed for $amountLine');
      }
    });

    test('PhonePe OCR misread RS/F90 split amount — RAVI SHETTY ₹90', () {
      final doc = _doc(
        'Transaction Successful\nRS\n10:13 am on 23 Jun 2026\nPaid to\nRAVI SHETTY\n'
        'paytmqr2810050501011a63Vxnaóf3v@pa\nytm\nE Transfer Details\nMessage\n'
        'Verified Paytm Account\nPhonePe Transaction ID\nT2606231013403465671871\n'
        'Debited from\nXXXXXX4938\nUTR: 395725631358\nPowered by\nUPD AXIS BANK\nF90\nF90',
        [
          const OcrLine(text: 'Transaction Successful', height: 32, top: 30, lineIndex: 0),
          const OcrLine(text: 'RS', height: 29, top: 298, lineIndex: 1),
          const OcrLine(text: '10:13 am on 23 Jun 2026', height: 24, top: 79, lineIndex: 2),
          const OcrLine(text: 'Paid to', height: 30, top: 186, lineIndex: 3),
          const OcrLine(text: 'RAVI SHETTY', height: 40, top: 271, lineIndex: 4),
          const OcrLine(text: 'paytmqr2810050501011a63Vxnaóf3v@pa', height: 38, top: 332, lineIndex: 5),
          const OcrLine(text: 'ytm', height: 34, top: 382, lineIndex: 6),
          const OcrLine(text: 'E Transfer Details', height: 37, top: 505, lineIndex: 7),
          const OcrLine(text: 'Message', height: 31, top: 592, lineIndex: 8),
          const OcrLine(text: 'Verified Paytm Account', height: 36, top: 648, lineIndex: 9),
          const OcrLine(text: 'PhonePe Transaction ID', height: 25, top: 730, lineIndex: 10),
          const OcrLine(text: 'T2606231013403465671871', height: 28, top: 786, lineIndex: 11),
          const OcrLine(text: 'Debited from', height: 25, top: 867, lineIndex: 12),
          const OcrLine(text: 'XXXXXX4938', height: 30, top: 937, lineIndex: 13),
          const OcrLine(text: 'UTR: 395725631358', height: 29, top: 1017, lineIndex: 14),
          const OcrLine(text: 'Powered by', height: 34, top: 1171, lineIndex: 15),
          const OcrLine(text: 'UPD AXIS BANK', height: 31, top: 1221, lineIndex: 16),
          const OcrLine(text: 'F90', height: 33, top: 273, lineIndex: 17),
          const OcrLine(text: 'F90', height: 32, top: 934, lineIndex: 18),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.confidence, greaterThan(0.85));
      expect(result.app, ReceiptAppKind.phonePe);
      expect(result.transaction!.amount, 90);
      expect(result.transaction!.merchant, 'RAVI SHETTY');
      expect(result.transaction!.transactionUid, '395725631358');
    });

    test('PhonePe ignores debited-from duplicate amount', () {
      final doc = _doc(
        'PhonePe\nPaid to\nSHOP\n₹500\nTransfer Details\nDebited from\n₹500\nUTR: 123456789012',
        [
          const OcrLine(text: 'PhonePe', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Paid to', height: 16, top: 20, lineIndex: 1),
          const OcrLine(text: 'SHOP', height: 18, top: 40, lineIndex: 2),
          const OcrLine(text: '₹500', height: 50, top: 65, lineIndex: 3),
          const OcrLine(text: 'Transfer Details', height: 14, top: 120, lineIndex: 4),
          const OcrLine(text: 'Debited from', height: 14, top: 140, lineIndex: 5),
          const OcrLine(text: '₹500', height: 30, top: 160, lineIndex: 6),
          const OcrLine(text: 'UTR: 123456789012', height: 12, top: 200, lineIndex: 7),
        ],
      );
      final result = ReceiptParser.parseDocument(doc);
      expect(result!.transaction!.amount, 500);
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

    test('BHIM debit receipt — Google Play bare 7159.00 is ₹159 (₹ read as 7)', () {
      final doc = _doc(
        'BHIM\nBanking Name\nGoogle Play\nTransaction ID\nPaid to Google\n'
        '7159.00\n120010941796\nDate & Time\n28th Jun 26, 02:12',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Banking Name', height: 12, top: 20, lineIndex: 1),
          const OcrLine(text: 'Google Play', height: 18, top: 40, lineIndex: 2),
          const OcrLine(text: 'Transaction ID', height: 12, top: 70, lineIndex: 3),
          const OcrLine(text: 'Paid to Google', height: 16, top: 90, lineIndex: 4),
          const OcrLine(text: '7159.00', height: 52, top: 115, lineIndex: 5),
          const OcrLine(text: '120010941796', height: 14, top: 170, lineIndex: 6),
          const OcrLine(text: 'Date & Time', height: 12, top: 200, lineIndex: 7),
          const OcrLine(text: '28th Jun 26, 02:12', height: 12, top: 220, lineIndex: 8),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.bhim);
      // ₹7,159 would be displayed with a comma; ungrouped 7159.00 is ₹159.00.
      expect(result.transaction!.amount, 159);
      expect(result.transaction!.merchant, 'Google Play');
      expect(result.transaction!.type, TransactionType.debit);
      expect(result.transaction!.transactionUid, '120010941796');
    });

    test('BHIM credit receipt — NPCI BHIM bare 6.00 (user OCR)', () {
      final doc = _doc(
        'BHIM\nBanking Name\nNPCI BHIM\nTransaction ID\n103081049006 O\n'
        'From UPI ID\nbhimcashback@hdfcbank\nCredited account\n6.00\n'
        'Process details\nReceived\nState Bank of India\nXXXX4938\n'
        'Date & Time\n9th Apr 26, 10:40 am',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Banking Name', height: 12, top: 20, lineIndex: 1),
          const OcrLine(text: 'NPCI BHIM', height: 18, top: 40, lineIndex: 2),
          const OcrLine(text: 'Transaction ID', height: 12, top: 70, lineIndex: 3),
          const OcrLine(text: '103081049006 O', height: 14, top: 90, lineIndex: 4),
          const OcrLine(text: 'From UPI ID', height: 12, top: 115, lineIndex: 5),
          const OcrLine(text: 'bhimcashback@hdfcbank', height: 12, top: 135, lineIndex: 6),
          const OcrLine(text: 'Credited account', height: 16, top: 160, lineIndex: 7),
          const OcrLine(text: '6.00', height: 48, top: 185, lineIndex: 8),
          const OcrLine(text: 'Process details', height: 12, top: 240, lineIndex: 9),
          const OcrLine(text: 'Received', height: 14, top: 260, lineIndex: 10),
          const OcrLine(text: 'State Bank of India', height: 12, top: 285, lineIndex: 11),
          const OcrLine(text: 'XXXX4938', height: 12, top: 305, lineIndex: 12),
          const OcrLine(text: 'Date & Time', height: 12, top: 330, lineIndex: 13),
          const OcrLine(text: '9th Apr 26, 10:40 am', height: 12, top: 350, lineIndex: 14),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.bhim);
      expect(result.transaction!.amount, 6);
      expect(result.transaction!.merchant, 'NPCI BHIM');
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.transactionUid, '103081049006');
    });

    test('BHIM credit receipt — tick/OCR zero noise before 6.00 (user device OCR)', () {
      final doc = _doc(
        'BHIM\nBanking Name\nNPCI BHIM\nCredited account\n0\n6.00\n'
        'Process details\nReceived\nDate & Time\n9th Apr 26, 10:40 am',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Banking Name', height: 12, top: 20, lineIndex: 1),
          const OcrLine(text: 'NPCI BHIM', height: 18, top: 40, lineIndex: 2),
          const OcrLine(text: 'Credited account', height: 16, top: 70, lineIndex: 3),
          const OcrLine(text: '0', height: 20, top: 95, lineIndex: 4),
          const OcrLine(text: '6.00', height: 48, top: 120, lineIndex: 5),
          const OcrLine(text: 'Process details', height: 12, top: 175, lineIndex: 6),
          const OcrLine(text: 'Received', height: 14, top: 195, lineIndex: 7),
          const OcrLine(text: 'Date & Time', height: 12, top: 220, lineIndex: 8),
          const OcrLine(text: '9th Apr 26, 10:40 am', height: 12, top: 240, lineIndex: 9),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result, isNotNull);
      expect(result!.app, ReceiptAppKind.bhim);
      expect(result.transaction!.amount, 6);
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.merchant, 'NPCI BHIM');
      expect(result.transaction!.paymentSource, PaymentSource.bhimUpi);
    });

    test('BHIM credit receipt — From UPL ID typo + full user OCR layout', () {
      final doc = _doc(
        'BHIM\nBanking Name\nNPCI BHIM\nTransaction ID\n103081049006 O\n'
        'From UPL ID\nbhimcashback@hdfcbank\nCredited account\n6.00\nReceived\n'
        'BHARAT INTERFACE FOR MONEY\nPOWERED BY BHIM| UPI',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Banking Name', height: 12, top: 20, lineIndex: 1),
          const OcrLine(text: 'NPCI BHIM', height: 18, top: 40, lineIndex: 2),
          const OcrLine(text: 'Transaction ID', height: 12, top: 70, lineIndex: 3),
          const OcrLine(text: '103081049006 O', height: 14, top: 90, lineIndex: 4),
          const OcrLine(text: 'From UPL ID', height: 12, top: 115, lineIndex: 5),
          const OcrLine(text: 'bhimcashback@hdfcbank', height: 12, top: 135, lineIndex: 6),
          const OcrLine(text: 'Credited account', height: 16, top: 160, lineIndex: 7),
          const OcrLine(text: '6.00', height: 48, top: 185, lineIndex: 8),
          const OcrLine(text: 'Received', height: 14, top: 240, lineIndex: 9),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result!.app, ReceiptAppKind.bhim);
      expect(result.transaction!.type, TransactionType.credit);
      expect(result.transaction!.amount, 6);
      expect(result.transaction!.paymentSource, PaymentSource.bhimUpi);
    });

    test('BHIM debit — ₹ misread as 7 prefix on short amount (72 → 2)', () {
      final doc = _doc(
        'BHIM\nBanking Name\nShop\nPaid to Shop\n72\nTransaction ID\n120010941796',
        [
          const OcrLine(text: 'BHIM', height: 14, top: 0, lineIndex: 0),
          const OcrLine(text: 'Banking Name', height: 12, top: 20, lineIndex: 1),
          const OcrLine(text: 'Shop', height: 16, top: 40, lineIndex: 2),
          const OcrLine(text: 'Paid to Shop', height: 16, top: 65, lineIndex: 3),
          const OcrLine(text: '72', height: 44, top: 90, lineIndex: 4),
          const OcrLine(text: 'Transaction ID', height: 12, top: 140, lineIndex: 5),
          const OcrLine(text: '120010941796', height: 12, top: 160, lineIndex: 6),
        ],
      );

      final result = ReceiptParser.parseDocument(doc);
      expect(result!.transaction!.amount, 2);
      expect(result.transaction!.type, TransactionType.debit);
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

  group('ReceiptTextUtils rupee letter misread', () {
    test('strips leading letter glued to digits', () {
      expect(ReceiptTextUtils.amountFromLine('F90'), 90);
      expect(ReceiptTextUtils.amountFromLine('T4'), 4);
      expect(ReceiptTextUtils.amountFromLine('z250'), 250);
      expect(ReceiptTextUtils.amountFromLine('?206'), 206);
    });

    test('does not treat transaction IDs as amounts', () {
      expect(ReceiptTextUtils.amountFromLine('T2606211547474943313794'), isNull);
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

    test('GPay credit OCR — From header + Sent using + To: detail', () {
      expect(
        ReceiptTypeClassifier.classify(
          'Google Pay\nFrom Pundala Murali\n₹2\nCompleted\n'
          'To: PUNUGOTI ASHOKACHARI\nSent using Paytm UPI',
          lines: [
            const OcrLine(text: 'Google Pay', height: 14, top: 0, lineIndex: 0),
            const OcrLine(text: 'From Pundala Murali', height: 16, top: 20, lineIndex: 1),
            const OcrLine(text: '₹2', height: 48, top: 45, lineIndex: 2),
            const OcrLine(text: 'Completed', height: 14, top: 100, lineIndex: 3),
            const OcrLine(text: 'To: PUNUGOTI ASHOKACHARI', height: 16, top: 130, lineIndex: 4),
            const OcrLine(text: 'Sent using Paytm UPI', height: 12, top: 160, lineIndex: 5),
          ],
        ),
        TransactionType.credit,
      );
    });

    test('PhonePe credit OCR — Received from + Credited to', () {
      expect(
        ReceiptTypeClassifier.classify(
          'Transaction Successful\nReceived from\nMurali Thammudu\n'
          'Transfer Details\nCredited to\nXXXXXX4938\n₹1',
        ),
        TransactionType.credit,
      );
    });

    test('Paytm credit OCR — Money Received + To: recipient detail', () {
      expect(
        ReceiptTypeClassifier.classify(
          'paytm\nMoney Received\n₹2\nFrom: Mr POONDLA MURALI\nTo: Punugoti Ashokachari',
        ),
        TransactionType.credit,
      );
    });

    test('GPay debit OCR — You paid + To: merchant still debit', () {
      expect(
        ReceiptTypeClassifier.classify(
          'Google Pay\nYou paid\n₹15\nCompleted\nTo: Zomato',
        ),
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
