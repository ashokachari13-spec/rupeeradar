import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import 'recurring_detector.dart';
import 'transaction_detector.dart';
import 'transaction_type_classifier.dart';

class TransactionParser {
  static final _amountPattern = RegExp(
    r'(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _altAmountPattern = RegExp(
    r'([\d,]+(?:\.\d{1,2})?)\s*(?:rs\.?|inr|₹)',
    caseSensitive: false,
  );

  static final _rupeeSymbolPattern = RegExp(
    r'₹\s*([\d,]+(?:\.\d{1,2})?)',
  );

  static final _actionAmountPattern = RegExp(
    r'(?:paid|sent|debited|credited|received|transfer(?:red|ring)?|deducted|withdrawn|deposited)\s+(?:by|with|for|an amount of|amount of|amount)?\s*(?:rs\.?|inr|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _amountBeforeVerbPattern = RegExp(
    r'(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d{1,2})?)\s+(?:has been|is|was)\s+(?:debited|credited|paid|sent|transferred|deducted|withdrawn|deposited)',
    caseSensitive: false,
  );

  static final _creditedForPattern = RegExp(
    r'(?:credited|debited)\s+for\s+(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _amountBeforeCurrencyPattern = RegExp(
    r'([\d,]+(?:\.\d{1,2})?)\s*(?:/\-|inr|rs\.?)',
    caseSensitive: false,
  );

  static final _indianDashAmountPattern = RegExp(
    r'(?:₹|rs\.?|inr)?\s*(\d+(?:\.\d{1,2})?)\s*/\-',
    caseSensitive: false,
  );

  static final _smallRupeePattern = RegExp(
    r'₹\s*([\d,]+(?:\.\d{1,2})?)',
  );

  static final _merchantPatterns = [
    RegExp(
      r'(?:paid to|sent to|transferred to)\s+([A-Za-z0-9@.\s&-]+?)(?:\s+on|\s+via|\s+using|\.|$)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:received from|credited from)\s+([A-Za-z0-9@.\s&-]+?)(?:\s+on|\s+via|\.|$)',
      caseSensitive: false,
    ),
    RegExp(r'VPA[:\s]+([A-Za-z0-9@.\-_]+)', caseSensitive: false),
  ];

  static const _spendMerchants = [
    'swiggy', 'zomato', 'blinkit', 'zepto', 'dunzo', 'bigbasket',
    'flipkart', 'amazon', 'myntra', 'ajio', 'meesho', 'nykaa',
    'uber', 'ola', 'rapido', 'makemytrip', 'irctc', 'bookmyshow',
    'dominos', 'netflix', 'spotify',
  ];

  static const _packageSourceMap = {
    'com.google.android.apps.nbu.paisa.user': PaymentSource.googlePay,
    'com.phonepe.app': PaymentSource.phonePe,
    'net.one97.paytm': PaymentSource.paytm,
    'in.org.npci.upiapp': PaymentSource.bhimUpi,
    'in.amazon.mShop.android.shopping': PaymentSource.amazonPay,
    'com.dreamplug.androidapp': PaymentSource.cred,
    'in.swiggy.android': PaymentSource.other,
    'com.application.zomato': PaymentSource.other,
  };

  static const _bankSenderHints = [
    'hdfc', 'sbi', 'icici', 'axis', 'kotak', 'bob', 'pnb', 'yes',
    'idfc', 'indus', 'canara', 'union', 'federal', 'rbl', 'bandhan',
    'paytm', 'phonepe', 'gpay', 'upi', 'vm-', 'jd-', 'ad-', 'vk-',
  ];

  static bool isFinancialText(String text) {
    return TransactionDetector.isTransactionText(text: text);
  }

  /// Public amount extraction used by [TransactionDetector].
  static double? extractAmount(String text) => _extractAmount(text);

  /// Public merchant extraction used by [TransactionDetector].
  static String? extractMerchant(String text) => _extractMerchant(text);

  static Transaction? parse({
    required String text,
    required CaptureChannel captureChannel,
    required DateTime timestamp,
    String? packageName,
    String? sender,
    String? title,
  }) {
    final combined = [title, text].where((s) => s != null && s.isNotEmpty).join(' ');

    final detection = TransactionDetector.detect(
      text: text,
      title: title,
      channel: captureChannel,
      packageName: packageName,
      sender: sender,
    );
    if (!detection.isTransaction) return null;

    final amount = _extractAmount(combined);
    if (amount == null || amount <= 0) return null;

    final merchant = _extractMerchant(combined);
    final type = TransactionTypeClassifier.classify(
      combined,
      packageName: packageName,
      merchant: merchant,
      sender: sender,
    );
    final paymentSource = detectPaymentSource(
      text: combined,
      packageName: packageName,
      sender: sender,
    );

    final category = detectCategory(
      combined,
      merchant: merchant,
      type: type,
    );
    final isAutoDebit = RecurringDetector.isAutoDebitText(combined);

    return Transaction(
      id: Transaction.generateId(),
      amount: amount,
      type: type,
      merchant: merchant,
      rawText: combined.trim(),
      captureChannel: captureChannel,
      paymentSource: paymentSource,
      category: category,
      packageName: packageName,
      sender: sender,
      timestamp: timestamp,
      isAutoDebit: isAutoDebit,
    );
  }

  static bool isLikelyBankSender(String? sender) {
    if (sender == null || sender.isEmpty) return false;
    final lower = sender.toLowerCase();
    return _bankSenderHints.any(lower.contains);
  }

  static Transaction enrich(Transaction transaction) {
    final preserveReceiptFields = transaction.captureChannel == CaptureChannel.receipt;
    final preserveManual = transaction.isManual;
    final type = preserveManual || preserveReceiptFields
        ? transaction.type
        : TransactionTypeClassifier.classify(
            transaction.rawText,
            packageName: transaction.packageName,
            merchant: transaction.merchant,
            sender: transaction.sender,
          );
    final paymentSource = preserveManual || preserveReceiptFields
        ? transaction.paymentSource
        : detectPaymentSource(
            text: transaction.rawText,
            packageName: transaction.packageName,
            sender: transaction.sender,
            fallback: transaction.paymentSource,
          );

    // Manual + receipt categories are user/parser-chosen — do not overwrite
    // (receipt OCR rarely contains "borrow"/"lend", so re-detect would drop them).
    final category = preserveManual || preserveReceiptFields
        ? transaction.category
        : detectCategory(
            transaction.rawText,
            merchant: transaction.merchant,
            type: type,
          );
    final isAutoDebit = transaction.isAutoDebit ||
        RecurringDetector.isAutoDebitText(transaction.rawText);

    return transaction.copyWith(
      type: type,
      amount: transaction.amount,
      paymentSource: paymentSource,
      category: category,
      isAutoDebit: isAutoDebit,
      captureChannel: preserveReceiptFields ? CaptureChannel.receipt : transaction.captureChannel,
    );
  }

  static PaymentSource detectPaymentSource({
    String? text,
    String? packageName,
    String? sender,
    PaymentSource fallback = PaymentSource.other,
  }) {
    if (packageName != null && _packageSourceMap.containsKey(packageName)) {
      return _packageSourceMap[packageName]!;
    }

    final lower = '${text ?? ''} ${sender ?? ''}'.toLowerCase();

    if (lower.contains('google pay') || lower.contains('gpay') || lower.contains('tez')) {
      return PaymentSource.googlePay;
    }
    if (lower.contains('phonepe') || lower.contains('phone pe')) {
      return PaymentSource.phonePe;
    }
    if (lower.contains('paytm')) return PaymentSource.paytm;
    if (lower.contains('bhim')) return PaymentSource.bhimUpi;
    if (lower.contains('amazon pay') || lower.contains('amazonpay')) {
      return PaymentSource.amazonPay;
    }
    if (lower.contains('cred')) return PaymentSource.cred;
    if (lower.contains('debit card')) return PaymentSource.debitCard;
    if (lower.contains('credit card')) return PaymentSource.creditCard;
    if (lower.contains('net banking') || lower.contains('netbanking')) {
      return PaymentSource.netBanking;
    }
    if (lower.contains('upi') || lower.contains('vpa')) {
      return PaymentSource.bhimUpi;
    }
    if (_isBankSender(sender) || lower.contains('a/c') || lower.contains('account')) {
      return PaymentSource.bankApp;
    }
    if (lower.contains('cash')) return PaymentSource.cash;

    return fallback;
  }

  static double? _extractAmount(String text) {
    double? best;
    var bestScore = -1;

    for (final pattern in [
      _amountPattern,
      _altAmountPattern,
      _rupeeSymbolPattern,
      _smallRupeePattern,
      _indianDashAmountPattern,
      _amountBeforeVerbPattern,
      _creditedForPattern,
      _actionAmountPattern,
      _amountBeforeCurrencyPattern,
    ]) {
      for (final match in pattern.allMatches(text)) {
        final raw = match.group(1)!.replaceAll(',', '');
        final value = double.tryParse(raw);
        if (value == null || value <= 0) continue;

        var score = 10;
        final start = match.start.clamp(0, text.length);
        final end = match.end.clamp(0, text.length);
        final contextStart = (start - 40).clamp(0, text.length);
        final contextEnd = (end + 40).clamp(0, text.length);
        final contextBefore = text.substring(contextStart, start).toLowerCase();
        final contextAfter = text.substring(end, contextEnd).toLowerCase();
        final context = '$contextBefore $contextAfter';
        if (RegExp(
          r'paid|sent|debited|credited|received|amount|total|₹|rs|recharge|towards|upi|transfer',
        ).hasMatch(contextBefore)) {
          score += 5;
        }
        if (RegExp(r'debited|credited|paid|sent|received|withdrawn|deposited|towards')
            .hasMatch(context)) {
          score += 8;
        }
        final lowerText = text.toLowerCase();
        for (final keyword in ['debited', 'credited', 'paid', 'sent', 'received', 'withdrawn']) {
          final keywordIndex = lowerText.indexOf(keyword);
          if (keywordIndex >= 0 && (start - keywordIndex).abs() <= 35) {
            score += 12;
            break;
          }
        }
        final avlIndex = lowerText.indexOf('avl bal');
        if (avlIndex < 0) {
          final availableIndex = lowerText.indexOf('available bal');
          if (availableIndex >= 0 && start > availableIndex) score -= 30;
        } else if (start > avlIndex) {
          score -= 30;
        }
        if (RegExp(r'avl|available\s+bal|balance\s+is|bal\s+is').hasMatch(contextAfter)) {
          score -= 20;
        }
        if (RegExp(r'avl|available\s+bal|balance\s+is|bal\s+is').hasMatch(contextBefore)) {
          score -= 20;
        }
        if (score > bestScore || (score == bestScore && (best == null || value > best))) {
          bestScore = score;
          best = value;
        }
      }
    }
    return best;
  }

  static bool _isBankSender(String? sender) {
    if (sender == null) return false;
    final lower = sender.toLowerCase();
    return lower.contains('hdfc') ||
        lower.contains('sbi') ||
        lower.contains('icici') ||
        lower.contains('axis') ||
        lower.contains('kotak') ||
        lower.contains('bob') ||
        lower.contains('pnb') ||
        lower.contains('bank');
  }

  static String? _extractMerchant(String text) {
    for (final pattern in _merchantPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final value = match.group(1)?.trim();
        if (value != null && value.length >= 2 && value.length <= 60) {
          return value;
        }
      }
    }

    final lower = text.toLowerCase();
    for (final merchant in _spendMerchants) {
      if (lower.contains(merchant)) {
        return merchant[0].toUpperCase() + merchant.substring(1);
      }
    }
    return null;
  }

  static ExpenseCategory detectCategory(
    String text, {
    String? merchant,
    required TransactionType type,
  }) {
    final lower = '$text ${merchant ?? ''}'.toLowerCase();

    if (type == TransactionType.credit &&
        (lower.contains('salary') || lower.contains('payroll'))) {
      return ExpenseCategory.salary;
    }

    const food = ['swiggy', 'zomato', 'dominos', 'food', 'restaurant', 'cafe', 'pizza'];
    const grocery = ['blinkit', 'zepto', 'bigbasket', 'grofer', 'grocery', 'dmart', 'supermarket'];
    const shopping = ['flipkart', 'amazon', 'myntra', 'ajio', 'meesho', 'nykaa', 'shopping', 'mall'];
    const transport = ['uber', 'ola', 'rapido', 'fuel', 'petrol', 'metro', 'irctc', 'makemytrip'];
    const bills = ['electricity', 'bill', 'recharge', 'jio', 'airtel', 'vi ', 'bsnl', 'broadband', 'gas'];
    const entertainment = ['netflix', 'spotify', 'bookmyshow', 'prime', 'hotstar', 'movie', 'google play'];
    const health = ['pharmacy', 'medplus', 'apollo', 'hospital', 'clinic', 'medicine'];
    const borrow = ['borrow', 'borrowed', 'loan from', 'took loan', 'personal loan received'];
    const lend = ['lend', 'lent', 'loan to', 'gave loan', 'i lent'];
    const transfer = ['transfer', 'sent to', 'received from', 'vpa'];

    if (food.any(lower.contains)) return ExpenseCategory.food;
    if (grocery.any(lower.contains)) return ExpenseCategory.grocery;
    if (shopping.any(lower.contains)) return ExpenseCategory.shopping;
    if (transport.any(lower.contains)) return ExpenseCategory.transport;
    if (bills.any(lower.contains)) return ExpenseCategory.bills;
    if (entertainment.any(lower.contains)) return ExpenseCategory.entertainment;
    if (health.any(lower.contains)) return ExpenseCategory.health;
    if (borrow.any(lower.contains)) return ExpenseCategory.borrow;
    if (lend.any(lower.contains)) return ExpenseCategory.lend;
    if (transfer.any(lower.contains)) return ExpenseCategory.transfer;

    return ExpenseCategory.other;
  }
}
