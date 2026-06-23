import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

enum PaymentSource {
  googlePay,
  phonePe,
  paytm,
  amazonPay,
  cred,
  bhimUpi,
  debitCard,
  creditCard,
  netBanking,
  bankApp,
  cash,
  other,
}

extension PaymentSourceX on PaymentSource {
  String get label => S.current.paymentSourceLabel(this);

  IconData get icon => switch (this) {
        PaymentSource.googlePay => Icons.account_balance_wallet_outlined,
        PaymentSource.phonePe => Icons.phone_android_outlined,
        PaymentSource.paytm => Icons.storefront_outlined,
        PaymentSource.amazonPay => Icons.shopping_bag_outlined,
        PaymentSource.cred => Icons.credit_score_outlined,
        PaymentSource.bhimUpi => Icons.qr_code_2_outlined,
        PaymentSource.debitCard => Icons.credit_card_outlined,
        PaymentSource.creditCard => Icons.payment_outlined,
        PaymentSource.netBanking => Icons.account_balance_outlined,
        PaymentSource.bankApp => Icons.account_balance_outlined,
        PaymentSource.cash => Icons.payments_outlined,
        PaymentSource.other => Icons.more_horiz,
      };

  Color get color => switch (this) {
        PaymentSource.googlePay => const Color(0xFF4285F4),
        PaymentSource.phonePe => const Color(0xFF5F259F),
        PaymentSource.paytm => const Color(0xFF00BAF2),
        PaymentSource.amazonPay => const Color(0xFFFF9900),
        PaymentSource.cred => const Color(0xFF1B1B1B),
        PaymentSource.bhimUpi => const Color(0xFF097969),
        PaymentSource.debitCard => const Color(0xFF0066FF),
        PaymentSource.creditCard => const Color(0xFF6A1B9A),
        PaymentSource.netBanking => const Color(0xFF2E7D32),
        PaymentSource.bankApp => const Color(0xFF455A64),
        PaymentSource.cash => const Color(0xFF795548),
        PaymentSource.other => const Color(0xFF757575),
      };

  static List<PaymentSource> get selectableOptions => PaymentSource.values;
}

class SourceTotals {
  const SourceTotals({
    required this.source,
    this.debitTotal = 0,
    this.creditTotal = 0,
    this.count = 0,
  });

  final PaymentSource source;
  final double debitTotal;
  final double creditTotal;
  final int count;

  double get net => creditTotal - debitTotal;
}
