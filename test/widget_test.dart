import 'package:flutter_test/flutter_test.dart';

import 'package:expense_intelligence/main.dart';
import 'package:expense_intelligence/models/expense_category.dart';
import 'package:expense_intelligence/models/payment_source.dart';
import 'package:expense_intelligence/models/transaction.dart';
import 'package:expense_intelligence/services/deduplication_service.dart';
import 'package:expense_intelligence/services/transaction_parser.dart';

void main() {
  testWidgets('App shows RupeeRadar splash', (WidgetTester tester) async {
    await tester.pumpWidget(const RupeeRadarApp());
    expect(find.text('RupeeRadar'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  test('Swiggy order classified as spent', () {
    final transaction = TransactionParser.parse(
      text: 'Payment of Rs 350 received for your Swiggy order',
      title: 'Order confirmed',
      captureChannel: CaptureChannel.notification,
      timestamp: DateTime.now(),
      packageName: 'in.swiggy.android',
    );

    expect(transaction, isNotNull);
    expect(transaction!.type, TransactionType.debit);
    expect(transaction.category, ExpenseCategory.food);
  });

  test('Salary SMS classified as received', () {
    final transaction = TransactionParser.parse(
      text: 'Rs 50000 credited to your account',
      captureChannel: CaptureChannel.sms,
      timestamp: DateTime.now(),
      sender: 'HDFC-BANK',
    );

    expect(transaction, isNotNull);
    expect(transaction!.type, TransactionType.credit);
  });

  test('Duplicate SMS and notification are detected', () {
    final notification = Transaction(
      id: '1',
      amount: 500,
      type: TransactionType.debit,
      rawText: 'Paid Rs 500 to Merchant via GPay',
      captureChannel: CaptureChannel.notification,
      paymentSource: PaymentSource.googlePay,
      category: ExpenseCategory.other,
      timestamp: DateTime(2026, 6, 19, 10, 0),
    );
    final sms = Transaction(
      id: '2',
      amount: 500,
      type: TransactionType.debit,
      rawText: 'Rs 500 debited from A/c',
      captureChannel: CaptureChannel.sms,
      paymentSource: PaymentSource.bankApp,
      category: ExpenseCategory.other,
      timestamp: DateTime(2026, 6, 19, 10, 3),
    );

    expect(DeduplicationService.isDuplicate(notification, sms), isTrue);
    final preferred = DeduplicationService.pickPreferred(notification, sms);
    expect(preferred.captureChannel, CaptureChannel.notification);
  });
}
