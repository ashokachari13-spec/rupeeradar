// Runs the real ML Kit OCR → ReceiptParser pipeline on the receipt
// screenshots in test/fixtures/receipts/ (git-ignored personal data).
//
// Needs an Android phone/emulator. Use tool/check_receipts_on_device.sh,
// which pushes the images to the app's external files dir and runs this.
// Prints every OCR line with geometry so parser rules can be tuned against
// what ML Kit really returns, then checks the parsed fields.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/receipt_ocr_service.dart';
import 'package:expense_intelligence/services/receipt_parser.dart';

class _Expected {
  const _Expected(this.amount, this.type, this.merchant, this.uid);
  final double amount;
  final TransactionType type;
  final String merchant;
  final String uid;
}

const _expected = <String, _Expected>{
  'phonepe_debit_gongura_740.png':
      _Expected(740, TransactionType.debit, 'GONGURA HOTEL', '363851492521'),
  'phonepe_credit_murali_1000.png':
      _Expected(1000, TransactionType.credit, 'Murali Thammudu', '837919838733'),
  'paytm_credit_vadlamani_5000.png':
      _Expected(5000, TransactionType.credit, 'Vadlamani Naga Chari', '311651251169'),
  'paytm_debit_shiak_3000.png':
      _Expected(3000, TransactionType.debit, 'Shiak Anees Ul Haq', '212195885424'),
  'gpay_debit_aroha_50000.png':
      _Expected(50000, TransactionType.debit, 'AROHA TECHNOLOGIES', '626706628708'),
  'gpay_credit_ganesh_2000.png':
      _Expected(2000, TransactionType.credit, 'G s GANESH', '130916198738'),
};

const _fixtureDirs = [
  '/sdcard/Android/data/com.example.expense_intelligence/files/receipts',
  '/storage/emulated/0/Android/data/com.example.expense_intelligence/files/receipts',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final dir = _fixtureDirs.map(Directory.new).firstWhere(
        (d) => d.existsSync(),
        orElse: () => Directory(_fixtureDirs.first),
      );

  for (final entry in _expected.entries) {
    testWidgets(entry.key, (tester) async {
      final file = File('${dir.path}/${entry.key}');
      if (!file.existsSync()) {
        markTestSkipped('missing ${file.path} — run tool/check_receipts_on_device.sh');
        return;
      }

      final doc = await ReceiptOcrService.instance.extractDocument(file.path);
      // ignore: avoid_print
      print('==== ${entry.key} ====');
      for (final l in doc.lines) {
        // ignore: avoid_print
        print('  top=${l.top.toStringAsFixed(0).padLeft(5)} '
            'h=${l.height.toStringAsFixed(0).padLeft(3)}  "${l.text}"');
      }

      final result = ReceiptParser.parseDocument(doc);
      final txn = result?.transaction;
      // ignore: avoid_print
      print('  → app=${result?.app.name} type=${txn?.type.name} amount=${txn?.amount} '
          'alts=${result?.amountAlternatives} merchant=${txn?.merchant} '
          'uid=${txn?.transactionUid} at=${txn?.timestamp} '
          'conf=${result?.confidence.toStringAsFixed(2)} notes=${result?.parseNotes}');

      final want = entry.value;
      expect(txn, isNotNull);
      expect(txn!.type, want.type);
      expect(txn.merchant, want.merchant);
      expect(txn.transactionUid, want.uid);
      // The right amount must be either detected or offered as a one-tap choice.
      expect(
        txn.amount == want.amount || result!.amountAlternatives.contains(want.amount),
        isTrue,
        reason: 'amount ${txn.amount} / alternatives ${result!.amountAlternatives}',
      );
      if (txn.amount != want.amount) {
        expect(result.needsAttention, isTrue, reason: 'wrong amount must not look confident');
      }
    });
  }
}
