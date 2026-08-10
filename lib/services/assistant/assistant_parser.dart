import '../../models/expense_category.dart';
import '../../models/payment_source.dart';
import '../../models/period_filter.dart';
import 'assistant_models.dart';

/// Offline rule-based NLP: maps free text → structured intents.
class AssistantParser {
  const AssistantParser();

  AssistantParsedQuery parse(String input) {
    final raw = input.trim();
    final q = _normalize(raw);
    if (q.isEmpty) {
      return AssistantParsedQuery(type: AssistantIntentType.unknown, raw: raw);
    }

    if (_isGreeting(q)) {
      return AssistantParsedQuery(type: AssistantIntentType.greeting, raw: raw);
    }
    if (_isHelp(q)) {
      return AssistantParsedQuery(type: AssistantIntentType.help, raw: raw);
    }

    final period = _detectPeriod(q);
    final category = _detectCategory(q);
    final source = _detectSource(q);

    if (_matches(q, const [
      'compare',
      'comparison',
      'vs last',
      'versus',
      'week over week',
      'month over month',
      'how am i doing',
      'better or worse',
      'previous period',
      'last week',
      'last month',
    ]) &&
        (_matches(q, const ['spend', 'spent', 'expense', 'compared', 'compare', 'vs']))) {
      // "last week/month" alone for comparison when compare words present
      return AssistantParsedQuery(
        type: AssistantIntentType.periodComparison,
        period: period,
        raw: raw,
      );
    }

    if (_matches(q, const [
          'compare',
          'comparison',
          'vs previous',
          'versus previous',
          'week over week',
          'month over month',
          'change in spend',
          'spending change',
        ]) ||
        (q.contains('compared') && q.contains('last'))) {
      return AssistantParsedQuery(
        type: AssistantIntentType.periodComparison,
        period: period,
        raw: raw,
      );
    }

    if (_matches(q, const [
      'budget',
      'threshold',
      'how much left',
      'remaining budget',
      'over budget',
      'budget status',
      'category budget',
    ])) {
      return AssistantParsedQuery(
        type: AssistantIntentType.budgetStatus,
        period: period,
        category: category,
        raw: raw,
      );
    }

    if (_matches(q, const [
      'top day',
      'highest day',
      'biggest day',
      'most spent day',
      'spending days',
      'top spend days',
      'which day',
    ])) {
      return AssistantParsedQuery(
        type: AssistantIntentType.topDays,
        period: period,
        raw: raw,
      );
    }

    if (_matches(q, const [
          'largest',
          'biggest transaction',
          'highest transaction',
          'max transaction',
          'most expensive',
          'largest transaction',
        ]) ||
        (q.contains('biggest') && q.contains('transaction'))) {
      return AssistantParsedQuery(
        type: AssistantIntentType.largestTransaction,
        period: period,
        category: category,
        source: source,
        raw: raw,
      );
    }

    if (_matches(q, const [
      'how many transaction',
      'number of transaction',
      'transaction count',
      'count of transaction',
      'how many payments',
    ])) {
      return AssistantParsedQuery(
        type: AssistantIntentType.transactionCount,
        period: period,
        category: category,
        source: source,
        raw: raw,
      );
    }

    if (source != null &&
        _matches(q, const [
          'source',
          'payment',
          'usage',
          'used',
          'upi',
          'card',
          'cash',
          'gpay',
          'phonepe',
          'paytm',
          'through',
          'via',
          'using',
        ])) {
      // specific source spend asked
      if (_isIncomeQuestion(q)) {
        return AssistantParsedQuery(
          type: AssistantIntentType.totalReceived,
          period: period,
          source: source,
          raw: raw,
        );
      }
      return AssistantParsedQuery(
        type: AssistantIntentType.totalSpent,
        period: period,
        source: source,
        raw: raw,
      );
    }

    if (_matches(q, const [
          'by source',
          'payment source',
          'which source',
          'upi breakdown',
          'sources',
        ]) ||
        (q.contains('source') &&
            _matches(q, const ['break', 'split', 'each', 'all']))) {
      return AssistantParsedQuery(
        type: AssistantIntentType.sourceBreakdown,
        period: period,
        raw: raw,
      );
    }

    if (category != null &&
        _matches(q, const [
          'spend',
          'spent',
          'expense',
          'cost',
          'on food',
          'on shopping',
          'how much',
        ])) {
      return AssistantParsedQuery(
        type: AssistantIntentType.categorySpend,
        period: period,
        category: category,
        raw: raw,
      );
    }

    if (_matches(q, const [
          'by category',
          'category breakdown',
          'categories',
          'where did i spend',
          'where have i spent',
          'spending breakdown',
          'expense breakdown',
        ]) ||
        (q.contains('category') &&
            _matches(q, const ['break', 'split', 'each', 'all']))) {
      return AssistantParsedQuery(
        type: AssistantIntentType.categoryBreakdown,
        period: period,
        raw: raw,
      );
    }

    if (_isSavingsQuestion(q)) {
      return AssistantParsedQuery(
        type: AssistantIntentType.netSavings,
        period: period,
        raw: raw,
      );
    }

    if (_isIncomeQuestion(q)) {
      return AssistantParsedQuery(
        type: AssistantIntentType.totalReceived,
        period: period,
        category: category,
        source: source,
        raw: raw,
      );
    }

    if (_isSpendQuestion(q)) {
      if (category != null) {
        return AssistantParsedQuery(
          type: AssistantIntentType.categorySpend,
          period: period,
          category: category,
          raw: raw,
        );
      }
      return AssistantParsedQuery(
        type: AssistantIntentType.totalSpent,
        period: period,
        source: source,
        raw: raw,
      );
    }

    // Fallback: category name alone → spend on that category
    if (category != null) {
      return AssistantParsedQuery(
        type: AssistantIntentType.categorySpend,
        period: period,
        category: category,
        raw: raw,
      );
    }

    return AssistantParsedQuery(
      type: AssistantIntentType.unknown,
      period: period,
      raw: raw,
    );
  }

  String _normalize(String input) {
    var s = input.toLowerCase().trim();
    s = s.replaceAll(RegExp(r'[^\w\s₹.]'), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ');
    // common typos / synonyms
    s = s
        .replaceAll('rupees', 'rupee')
        .replaceAll('expences', 'expenses')
        .replaceAll('expence', 'expense')
        .replaceAll('recieved', 'received')
        .replaceAll('g pay', 'gpay')
        .replaceAll('google pay', 'gpay')
        .replaceAll('phone pe', 'phonepe')
        .replaceAll('this mnth', 'this month')
        .replaceAll('thismonth', 'this month');
    return s;
  }

  bool _matches(String q, List<String> phrases) {
    for (final p in phrases) {
      if (q.contains(p)) return true;
    }
    return false;
  }

  bool _isGreeting(String q) {
    const greetings = [
      'hi',
      'hello',
      'hey',
      'hola',
      'namaste',
      'good morning',
      'good evening',
      'good afternoon',
      'yo ',
      'yo',
    ];
    if (greetings.contains(q)) return true;
    return _matches(q, const ['hi there', 'hello there', 'hey there']);
  }

  bool _isHelp(String q) => _matches(q, const [
        'help',
        'what can you do',
        'what do you do',
        'how do you work',
        'commands',
        'examples',
        'assist me',
      ]);

  bool _isSpendQuestion(String q) => _matches(q, const [
        'spent',
        'spend',
        'spending',
        'expense',
        'expenses',
        'debit',
        'paid',
        'payment',
        'how much did i',
        'total out',
        'money out',
        'outflow',
      ]);

  bool _isIncomeQuestion(String q) => _matches(q, const [
        'received',
        'receive',
        'income',
        'credit',
        'salary',
        'earned',
        'earning',
        'money in',
        'inflow',
        'how much got',
      ]);

  bool _isSavingsQuestion(String q) => _matches(q, const [
        'saved',
        'saving',
        'savings',
        'net',
        'balance',
        'left over',
        'leftover',
        'surplus',
        'deficit',
      ]);

  PeriodFilter _detectPeriod(String q) {
    if (_matches(q, const [
      'today',
      'todays',
      'this day',
    ])) {
      return PeriodFilter.today;
    }
    if (_matches(q, const [
      'this week',
      'current week',
      'weekly',
    ])) {
      return PeriodFilter.week;
    }
    if (_matches(q, const [
      'this quarter',
      'quarter',
      '3 months',
      'three months',
    ])) {
      return PeriodFilter.quarter;
    }
    if (_matches(q, const [
      '6 months',
      'six months',
      'half year',
      'last 6',
    ])) {
      return PeriodFilter.sixMonths;
    }
    if (_matches(q, const [
      'this year',
      'yearly',
      'annual',
      'ytd',
    ])) {
      return PeriodFilter.year;
    }
    // default month (also "this month", "monthly")
    return PeriodFilter.month;
  }

  ExpenseCategory? _detectCategory(String q) {
    const map = <ExpenseCategory, List<String>>{
      ExpenseCategory.food: ['food', 'restaurant', 'dining', 'eat', 'meal', 'swiggy', 'zomato'],
      ExpenseCategory.shopping: ['shopping', 'amazon', 'flipkart', 'clothes', 'apparel'],
      ExpenseCategory.grocery: ['grocery', 'groceries', 'kirana', 'supermarket', 'vegetables'],
      ExpenseCategory.transport: [
        'transport',
        'travel',
        'uber',
        'ola',
        'petrol',
        'fuel',
        'cab',
        'auto',
        'metro',
      ],
      ExpenseCategory.bills: ['bills', 'bill', 'electricity', 'rent', 'utility', 'recharge'],
      ExpenseCategory.entertainment: [
        'entertainment',
        'movie',
        'movies',
        'netflix',
        'spotify',
        'fun',
      ],
      ExpenseCategory.health: ['health', 'medical', 'doctor', 'medicine', 'hospital', 'pharmacy'],
      ExpenseCategory.transfer: ['transfer', 'upi transfer', 'sent to'],
      ExpenseCategory.salary: ['salary'],
      ExpenseCategory.borrow: ['borrow', 'borrowed'],
      ExpenseCategory.lend: ['lend', 'lent', 'loan given'],
    };

    for (final entry in map.entries) {
      for (final alias in entry.value) {
        if (q.contains(alias)) return entry.key;
      }
    }
    return null;
  }

  PaymentSource? _detectSource(String q) {
    const map = <PaymentSource, List<String>>{
      PaymentSource.googlePay: ['gpay', 'googlepay', 'google pay'],
      PaymentSource.phonePe: ['phonepe', 'phone pe'],
      PaymentSource.paytm: ['paytm'],
      PaymentSource.amazonPay: ['amazon pay', 'amazonpay'],
      PaymentSource.cred: ['cred'],
      PaymentSource.bhimUpi: ['bhim', 'bhim upi'],
      PaymentSource.debitCard: ['debit card', 'debitcard'],
      PaymentSource.creditCard: ['credit card', 'creditcard'],
      PaymentSource.netBanking: ['net banking', 'netbanking'],
      PaymentSource.bankApp: ['bank app', 'bankapp'],
      PaymentSource.cash: ['cash'],
    };

    for (final entry in map.entries) {
      for (final alias in entry.value) {
        if (q.contains(alias)) return entry.key;
      }
    }
    return null;
  }
}
