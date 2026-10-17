import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/ocr_line_extractor.dart';
import 'package:expense_intelligence/services/receipt_amount_resolver.dart';
import 'package:expense_intelligence/services/receipt_app_kind.dart';
import 'package:expense_intelligence/services/receipt_parse_result.dart';
import 'package:expense_intelligence/services/receipt_parser.dart';

/// OCR layouts modelled on the real receipts in test/fixtures/receipts/
/// (git-ignored). Each receipt is exercised with the ways ML Kit has been
/// seen to read the ₹ glyph: recognised, dropped, read as 7, or as a letter.
///
/// Positions are approximate pixel tops/heights from the screenshots.
typedef _L = (String text, double top, double height);

ReceiptParseResult _parse(List<_L> rows) {
  final sorted = [...rows]..sort((a, b) => a.$2.compareTo(b.$2));
  final lines = <OcrLine>[
    for (var i = 0; i < sorted.length; i++)
      OcrLine(text: sorted[i].$1, top: sorted[i].$2, height: sorted[i].$3, lineIndex: i),
  ];
  final doc = OcrDocument(fullText: sorted.map((r) => r.$1).join('\n'), lines: lines);
  final result = ReceiptParser.parseDocument(doc);
  expect(result, isNotNull);
  return result!;
}

// ---------------------------------------------------------------------------
// 1. PhonePe — in-app screen, Paid to GONGURA HOTEL ₹740
// ---------------------------------------------------------------------------
List<_L> _phonePeGongura({String header = '₹740', String footer = '₹740'}) => [
      ('10:23', 50, 30),
      ('8.62', 45, 18),
      ('83', 50, 26),
      ('Transaction Successful', 155, 40),
      ('08:08 pm on 16 Oct 2026', 205, 32),
      ('Paid to', 318, 36),
      ('GONGURA HOTEL', 410, 38),
      (header, 412, 42),
      ('Q871654752@ybl', 470, 36),
      ('Payment Details', 600, 36),
      ('PhonePe Transaction ID', 683, 30),
      ('T2610162008012224391586', 737, 34),
      ('Debited from', 820, 30),
      ('XXXXXX4938', 893, 36),
      (footer, 893, 40),
      ('UTR: 363851492521', 972, 36),
      ('Pay Again', 1235, 30),
      ('View History', 1235, 30),
      ('Split Expense', 1235, 30),
      ('Share Receipt', 1235, 30),
      ('Contact PhonePe Support', 1390, 34),
      ('Powered by', 1530, 30),
      ('AXIS BANK', 1590, 22),
    ];

// ---------------------------------------------------------------------------
// 2. PhonePe — shared receipt card, Received from Murali Thammudu ₹1,000
// ---------------------------------------------------------------------------
List<_L> _phonePeMurali({String? amount = '₹1,000', bool logo = true}) => [
      if (logo) ('R', 45, 60),
      ('Transaction Successful', 30, 40),
      ('06:27 pm on 30 Sept 2026', 75, 32),
      ('Received from', 185, 38),
      ('Murali Thammudu', 280, 40),
      if (amount != null) (amount, 282, 42),
      ('+91 ••••• •3035', 340, 34),
      ('Banking Name : Mr Poondla Murali1', 455, 34),
      ('Transfer Details', 585, 38),
      ('PhonePe Transaction ID', 665, 34),
      ('T2609301827465167561933', 720, 36),
      ('Credited to', 805, 34),
      ('XXXXXX4938', 875, 40),
      if (amount != null) (amount, 877, 40),
      ('UTR: 837919838733', 955, 38),
      ('Powered by', 1110, 32),
      ('UPI YES BANK', 1165, 26),
    ];

// ---------------------------------------------------------------------------
// 3. Paytm — Money Received ₹5,000 from Vadlamani Naga Chari
// ---------------------------------------------------------------------------
List<_L> _paytmReceived({String? amount = '₹5,000'}) => [
      ('paytm', 80, 60),
      ('Money Received', 280, 40),
      if (amount != null) (amount, 370, 70),
      ('Rupees Five Thousand Only', 480, 30),
      ('From: Vadlamani Naga Chari', 725, 38),
      ('UPI ID: ******9449@ptyes', 790, 30),
      ('To: Punugoti Ashokachari', 935, 38),
      ('UPI ID: ashokachari0412@oksbi', 995, 28),
      ('Bank account linked to', 1040, 28),
      ('UPI Ref No: 311651251169', 1135, 32),
      ('04:56 AM, 03 Aug 2026', 1190, 28),
      ('paytm', 1365, 22),
    ];

// ---------------------------------------------------------------------------
// 4. Paytm — Money Sent Successfully ₹3,000 to Shiak Anees Ul Haq
// ---------------------------------------------------------------------------
List<_L> _paytmSent({String amount = '₹3,000'}) => [
      ('paytm', 80, 60),
      ('Money Sent Successfully', 280, 40),
      (amount, 370, 70),
      ('Rupees Three Thousand Only', 480, 30),
      ('To: Shiak Anees Ul Haq', 725, 38),
      ('SH', 745, 34),
      ('UPI ID: shaikaneesulhaq@okicici', 790, 30),
      ('From: Punugoti Ashokachari', 935, 38),
      ('UPI ID: ******4641@ptyes', 995, 28),
      ('State Bank Of India - 4938', 1040, 28),
      ('UPI Ref No: 212195885424', 1135, 32),
      ('08:16 AM, 02 Aug 2026', 1190, 28),
      ('paytm | Powered by UPI | YES BANK', 1365, 22),
    ];

// ---------------------------------------------------------------------------
// 5. Google Pay — To AROHA TECHNOLOGIES ₹50,000
// ---------------------------------------------------------------------------
List<_L> _gpayAroha({String amount = '₹50,000'}) => [
      ('To 0203', 345, 38),
      (amount, 465, 100),
      ('Pay again', 625, 34),
      ('Completed', 745, 34),
      ('24 Sept 2026, 2:22 pm', 840, 34),
      ('State Bank of India 4938', 990, 36),
      ('UPI transaction ID', 1110, 34),
      ('626706628708', 1163, 32),
      ('To: AROHA TECHNOLOGIES', 1242, 34),
      ('••••0203', 1295, 32),
      ('From: PUNUGOTI ASHOKACHARI (State Bank', 1372, 34),
      ('of India)', 1418, 34),
      ('••••0412@oksbi on Google Pay', 1472, 34),
      ('Google transaction ID', 1550, 34),
      ('CICAgLiGovDDdQ', 1603, 32),
      ('POWERED BY', 1710, 14),
      ('UPI', 1740, 30),
      ('G Pay', 1940, 40),
    ];

// ---------------------------------------------------------------------------
// 6. Google Pay — From G s GANESH ₹2,000
// ---------------------------------------------------------------------------
List<_L> _gpayGanesh({String amount = '₹2,000'}) => [
      ('From G s GANESH', 355, 40),
      ('+91 ••••• •2739', 405, 32),
      (amount, 520, 100),
      ('Completed', 648, 34),
      ('8 Oct 2026, 11:19 am', 745, 34),
      ('State Bank of India 4938', 900, 36),
      ('UPI transaction ID', 1022, 34),
      ('130916198738', 1078, 32),
      ('To: PUNUGOTI ASHOKACHARI', 1157, 34),
      ('••••0412@oksbi on Google Pay', 1212, 34),
      ('From: RAJAGANESH G S (HDFC Bank)', 1292, 34),
      ('••••nggs@okhdfcbank on Google Pay', 1347, 34),
      ('Google transaction ID', 1426, 34),
      ('CICAgPj62Lf7Pw', 1480, 32),
      ('Payments may take up to 3 working days to be', 1605, 30),
      ('reflected in your account', 1641, 30),
      ('POWERED BY', 1700, 14),
    ];

void main() {
  group('PhonePe — GONGURA HOTEL ₹740 (debit, in-app screen)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.phonePe);
      expect(r.transaction!.type, TransactionType.debit);
      expect(r.transaction!.merchant, 'GONGURA HOTEL');
      expect(r.transaction!.transactionUid, '363851492521');
      expect(r.transaction!.paymentSource, PaymentSource.phonePe);
      expect(r.transaction!.timestamp, DateTime(2026, 10, 16, 20, 8));
    }

    test('₹ recognised → ₹740, no review needed', () {
      final r = _parse(_phonePeGongura());
      expectCommonFields(r);
      expect(r.transaction!.amount, 740);
      expect(r.amountAlternatives, isEmpty);
      expect(r.needsAttention, isFalse);
    });

    test('₹ dropped ("740") → ₹740 by default, ₹40 offered for confirmation', () {
      final r = _parse(_phonePeGongura(header: '740', footer: '740'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 740);
      expect(r.amountAlternatives, [40]);
      expect(r.needsAttention, isTrue);
    });

    test('₹ read as 7 ("7740") → ₹740 (₹7,740 would carry a comma)', () {
      final r = _parse(_phonePeGongura(header: '7740', footer: '7740'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 740);
      expect(r.amountAlternatives, isEmpty);
    });

    test('one clean ₹740 settles an ambiguous bare 740', () {
      final r = _parse(_phonePeGongura(header: '740', footer: '₹740'));
      expect(r.transaction!.amount, 740);
      expect(r.amountAlternatives, isEmpty);
    });

    test('status-bar numbers (10:23, 83) are never the amount', () {
      final r = _parse(_phonePeGongura(header: 'Q', footer: 'Q'));
      expect(r.hasAmount, isFalse);
      expect(r.needsAttention, isTrue);
    });
  });

  group('PhonePe — Murali Thammudu ₹1,000 (credit, receipt card)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.phonePe);
      expect(r.transaction!.type, TransactionType.credit);
      expect(r.transaction!.merchant, 'Murali Thammudu');
      expect(r.transaction!.transactionUid, '837919838733');
      expect(r.transaction!.timestamp, DateTime(2026, 9, 30, 18, 27));
    }

    test('₹ recognised → ₹1,000', () {
      final r = _parse(_phonePeMurali());
      expectCommonFields(r);
      expect(r.transaction!.amount, 1000);
      expect(r.needsAttention, isFalse);
    });

    test('₹ dropped ("1,000") → ₹1,000 unambiguous', () {
      final r = _parse(_phonePeMurali(amount: '1,000', logo: false));
      expectCommonFields(r);
      expect(r.transaction!.amount, 1000);
      expect(r.amountAlternatives, isEmpty);
    });

    test('₹ read as 7 ("71,000") → ₹1,000 with ₹71,000 offered', () {
      final r = _parse(_phonePeMurali(amount: '71,000'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 1000);
      expect(r.amountAlternatives, [71000]);
      expect(r.needsAttention, isTrue);
    });

    test('amount missing → asks the user, never ₹1 from "Murali1"', () {
      final r = _parse(_phonePeMurali(amount: null));
      expectCommonFields(r);
      expect(r.hasAmount, isFalse);
      expect(r.needsAttention, isTrue);
    });
  });

  group('Paytm — Money Received ₹5,000 (credit)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.paytm);
      expect(r.transaction!.type, TransactionType.credit);
      expect(r.transaction!.merchant, 'Vadlamani Naga Chari');
      expect(r.transaction!.transactionUid, '311651251169');
      expect(r.transaction!.paymentSource, PaymentSource.paytm);
      expect(r.transaction!.timestamp, DateTime(2026, 8, 3, 4, 56));
    }

    test('₹ recognised → ₹5,000 confirmed by words', () {
      final r = _parse(_paytmReceived());
      expectCommonFields(r);
      expect(r.transaction!.amount, 5000);
      expect(r.needsAttention, isFalse);
    });

    test('₹ read as 7 ("75,000") → words settle ₹5,000', () {
      final r = _parse(_paytmReceived(amount: '75,000'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 5000);
      expect(r.amountAlternatives, isEmpty);
    });

    test('verified badge read as "@" next to amount', () {
      final r = _parse(_paytmReceived(amount: '₹5,000 @'));
      expect(r.transaction!.amount, 5000);
    });

    test('amount line lost entirely → words still give ₹5,000', () {
      final r = _parse(_paytmReceived(amount: null));
      expectCommonFields(r);
      expect(r.transaction!.amount, 5000);
    });
  });

  group('Paytm — Money Sent Successfully ₹3,000 (debit)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.paytm);
      expect(r.transaction!.type, TransactionType.debit);
      // Payee — not "Punugoti Ashokachari" (the payer, i.e. the user).
      expect(r.transaction!.merchant, 'Shiak Anees Ul Haq');
      expect(r.transaction!.transactionUid, '212195885424');
      expect(r.transaction!.timestamp, DateTime(2026, 8, 2, 8, 16));
    }

    test('₹ recognised → ₹3,000', () {
      final r = _parse(_paytmSent());
      expectCommonFields(r);
      expect(r.transaction!.amount, 3000);
      expect(r.needsAttention, isFalse);
    });

    test('₹ read as 7 ("73,000") → words settle ₹3,000', () {
      final r = _parse(_paytmSent(amount: '73,000'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 3000);
    });
  });

  group('Google Pay — To AROHA TECHNOLOGIES ₹50,000 (debit)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.googlePay);
      expect(r.transaction!.type, TransactionType.debit);
      expect(r.transaction!.merchant, 'AROHA TECHNOLOGIES');
      expect(r.transaction!.transactionUid, '626706628708');
      expect(r.transaction!.paymentSource, PaymentSource.googlePay);
      expect(r.transaction!.timestamp, DateTime(2026, 9, 24, 14, 22));
    }

    for (final reading in ['₹50,000', '50,000', '750,000', 'z50,000', '?50,000']) {
      test('OCR "$reading" → ₹50,000', () {
        final r = _parse(_gpayAroha(amount: reading));
        expectCommonFields(r);
        expect(r.transaction!.amount, 50000);
        expect(r.amountAlternatives, isEmpty);
      });
    }
  });

  group('Google Pay — From G s GANESH ₹2,000 (credit)', () {
    void expectCommonFields(ReceiptParseResult r) {
      expect(r.app, ReceiptAppKind.googlePay);
      expect(r.transaction!.type, TransactionType.credit);
      expect(r.transaction!.merchant, 'G s GANESH');
      expect(r.transaction!.transactionUid, '130916198738');
      expect(r.transaction!.timestamp, DateTime(2026, 10, 8, 11, 19));
    }

    test('₹ recognised → ₹2,000', () {
      final r = _parse(_gpayGanesh());
      expectCommonFields(r);
      expect(r.transaction!.amount, 2000);
      expect(r.needsAttention, isFalse);
    });

    test('₹ dropped ("2,000") → ₹2,000', () {
      final r = _parse(_gpayGanesh(amount: '2,000'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 2000);
      expect(r.amountAlternatives, isEmpty);
    });

    test('₹ read as 7 ("72,000") → ₹2,000 with ₹72,000 offered', () {
      final r = _parse(_gpayGanesh(amount: '72,000'));
      expectCommonFields(r);
      expect(r.transaction!.amount, 2000);
      expect(r.amountAlternatives, [72000]);
      expect(r.needsAttention, isTrue);
    });
  });

  group('ReceiptAmountResolver', () {
    test('Indian display grouping', () {
      for (final ok in ['5', '740', '1,000', '50,000', '1,00,000', '12,34,567', '159.00']) {
        expect(ReceiptAmountResolver.isDisplayGrouped(ok), isTrue, reason: ok);
      }
      for (final bad in ['7740', '750,000', '0,000', '040', '1000', '100,000']) {
        expect(ReceiptAmountResolver.isDisplayGrouped(bad), isFalse, reason: bad);
      }
    });

    test('amount in words', () {
      expect(ReceiptAmountResolver.amountInWords('Rupees Five Thousand Only'), 5000);
      expect(ReceiptAmountResolver.amountInWords('Rupees Two Only'), 2);
      expect(ReceiptAmountResolver.amountInWords('Rupees One Hundred Six Only'), 106);
      expect(
        ReceiptAmountResolver.amountInWords('Rupees One Lakh Twenty Five Thousand Only'),
        125000,
      );
      expect(
        ReceiptAmountResolver.amountInWords('Rupees Ten and Fifty Paise Only'),
        10.5,
      );
      expect(
        ReceiptAmountResolver.amountInWords('Rupees Seven Hundred Forty Only'),
        740,
      );
      // Garbled OCR must not produce a number.
      expect(ReceiptAmountResolver.amountInWords('Rupees Fvie Thousand Only'), isNull);
      expect(ReceiptAmountResolver.amountInWords('no amount here'), isNull);
    });

    test('words disagreeing with digits is flagged', () {
      final r = ReceiptAmountResolver.resolve(
        [const OcrLine(text: '₹4,000', height: 70, top: 0, lineIndex: 0)],
        wordsAmount: 5000,
      );
      expect(r.amount, 5000);
      expect(r.alternatives, [4000]);
    });
  });
}
