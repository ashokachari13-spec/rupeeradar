class FaqItem {
  const FaqItem({required this.question, required this.answer});

  final String question;
  final String answer;
}

/// FAQ content shown under Profile → Know Me Better.
class FaqContent {
  FaqContent._();

  static const items = <FaqItem>[
    FaqItem(
      question: 'What is RupeeRadar?',
      answer:
          'RupeeRadar is your personal expense intelligence app. It captures payment '
          'notifications and receipts, organizes spending by category and source, and '
          'helps you track cash flow, budgets, borrow & lend, and trends — privately on your device.',
    ),
    FaqItem(
      question: 'Is my financial data secure?',
      answer:
          'Yes. Your transactions, profile, and budgets are stored locally on your phone. '
          'We do not upload your ledger to our servers. Optional Google Drive backup is '
          'written only to your own Drive account when you choose Backup.',
    ),
    FaqItem(
      question: 'Does RupeeRadar read all my notifications?',
      answer:
          'Only if you grant Notification Access. The listener filters for financial '
          'payment alerts from apps like PhonePe, GPay, Paytm, and banks. Non-payment '
          'notifications are ignored. You can revoke access anytime in system settings.',
    ),
    FaqItem(
      question: 'What does App Lock protect?',
      answer:
          'App Lock (PIN and optional fingerprint) locks the RupeeRadar app when you leave '
          'or reopen it, so others cannot browse your expenses. Your PIN stays on-device '
          'and is never included in Drive backups.',
    ),
    FaqItem(
      question: 'How do Borrow & Lend reminders work?',
      answer:
          'When you add a Borrow or Lend entry, RupeeRadar schedules a local reminder so '
          'you follow up on money owed or lent. Reminders use Android local notifications '
          'and can be changed or cleared from the transaction details.',
    ),
    FaqItem(
      question: 'What is Cash Flow and RupeeRadar Score?',
      answer:
          'Cash Flow Overview shows income, spent, saved, and savings rate for the selected '
          'period. RupeeRadar Score is a simple gamified health check based on savings rate, '
          'bill budgets, and shopping pressure — guidance, not a credit score.',
    ),
    FaqItem(
      question: 'How do period filters work (6 Months, Year)?',
      answer:
          'Filters apply across Home, History, and Statistics. “6 Months” is a rolling '
          'window from today. Year shows a specific calendar year you pick from the inline '
          'year list under the filters.',
    ),
    FaqItem(
      question: 'What are category budget thresholds?',
      answer:
          'You can set spending budgets per category. Statistics shows progress rings and '
          'alerts when utilization is high (around 80%+). Over-budget categories highlight '
          'so you can course-correct early.',
    ),
    FaqItem(
      question: 'How does Google Drive backup work?',
      answer:
          'Backup saves transactions, profile (name, email, birthday), budgets, and '
          'preferences as a JSON file in your Drive. Restore replaces local data with that '
          'file. After reinstall, Backup can also re-detect your profile from an existing file.',
    ),
    FaqItem(
      question: 'Can I get weekly or monthly spending reports?',
      answer:
          'Yes. In Profile → Notifications you can enable Weekly, Monthly, or Quarterly '
          'reports and choose In-app or Email delivery. Reports are scheduled as local '
          'notifications with a spent/received summary.',
    ),
    FaqItem(
      question: 'Why do I need Usage Access / Payment App Reminder?',
      answer:
          'Optional Usage Access lets RupeeRadar notice when you stay inside a payment app '
          'and nudge you so important payments are not forgotten. It does not read your '
          'bank passwords or UPI PIN.',
    ),
    FaqItem(
      question: 'Does receipt scan send images to the cloud?',
      answer:
          'Receipt text recognition runs on-device with ML Kit. Images are used locally to '
          'extract amount and merchant; they are not uploaded to RupeeRadar servers.',
    ),
    FaqItem(
      question: 'Who can I contact for help?',
      answer:
          'Use Help Center in Profile (under Security) or send feedback from the Feedback '
          'Portal. Support email: rupeeradaar2026@gmail.com',
    ),
  ];
}
