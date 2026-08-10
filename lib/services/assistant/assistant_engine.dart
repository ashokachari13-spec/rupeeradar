import 'package:intl/intl.dart';

import '../../models/expense_category.dart';
import '../../models/payment_source.dart';
import '../../models/period_filter.dart';
import '../../models/transaction.dart';
import '../category_threshold_service.dart';
import '../transaction_repository.dart';
import 'assistant_models.dart';
import 'assistant_parser.dart';

/// Executes intents against local transaction data and formats replies.
class AssistantEngine {
  AssistantEngine({
    TransactionRepository? repository,
    CategoryThresholdService? budgets,
    AssistantParser? parser,
  })  : _repo = repository ?? TransactionRepository.instance,
        _budgets = budgets ?? CategoryThresholdService.instance,
        _parser = parser ?? const AssistantParser();

  final TransactionRepository _repo;
  final CategoryThresholdService _budgets;
  final AssistantParser _parser;

  static final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
  static final _day = DateFormat('EEE, d MMM');

  static const suggestedPrompts = <String>[
    'How much did I spend this month?',
    'Show spending by category',
    'Income this month',
    'Compare with last month',
    'Top spending days',
    'Budget status',
  ];

  String welcomeMessage() =>
      "Hi! I'm your RupeeRadar assistant — fully offline.\n\n"
      'Ask me things like:\n'
      '• How much did I spend this week?\n'
      '• Food expenses this month\n'
      '• Spending by category\n'
      '• Compare with last month\n'
      '• Budget status';

  AssistantMessage reply(String userText) {
    final parsed = _parser.parse(userText);
    final text = _answer(parsed);
    return AssistantMessage(
      id: 'a-${DateTime.now().microsecondsSinceEpoch}',
      text: text,
      isUser: false,
      suggestions: _followUps(parsed),
    );
  }

  List<String> _followUps(AssistantParsedQuery q) {
    switch (q.type) {
      case AssistantIntentType.greeting:
      case AssistantIntentType.help:
      case AssistantIntentType.unknown:
        return _starterPrompts();
      case AssistantIntentType.totalSpent:
        return _compactSuggestions([
          'Show spending by category',
          'Top spending days',
          if (q.period != PeriodFilter.week) 'How much did I spend this week?',
          if (q.period != PeriodFilter.month) 'How much did I spend this month?',
          _topCategoryPrompt(q.period),
        ]);
      case AssistantIntentType.totalReceived:
        return _compactSuggestions([
          'How much did I spend ${_periodLabel(q.period)}?',
          'Compare with last month',
          'What are my savings ${_periodLabel(q.period)}?',
          'Show spending by category',
        ]);
      case AssistantIntentType.netSavings:
        return _compactSuggestions([
          'How much did I spend ${_periodLabel(q.period)}?',
          'Income ${_periodLabel(q.period)}',
          'Compare with last month',
          'Top spending days',
        ]);
      case AssistantIntentType.categoryBreakdown:
        return _compactSuggestions([
          ..._topCategorySuggestions(q.period),
          'Top spending days',
          'Budget status',
          'By payment source',
        ]);
      case AssistantIntentType.categorySpend:
        return _compactSuggestions([
          'Budget status',
          'Show spending by category',
          if (q.category != null) 'Largest ${q.category!.label} transaction',
          'Top spending days',
        ]);
      case AssistantIntentType.sourceBreakdown:
        return _compactSuggestions([
          ..._topSourceSuggestions(q.period),
          'Show spending by category',
          'Compare with last month',
          'Top spending days',
        ]);
      case AssistantIntentType.topDays:
        return _compactSuggestions([
          'How much did I spend ${_periodLabel(q.period)}?',
          'Show spending by category',
          'Largest transaction ${_periodLabel(q.period)}',
          'By payment source',
        ]);
      case AssistantIntentType.periodComparison:
        return _compactSuggestions([
          'How much did I spend this month?',
          'How much did I spend this week?',
          'Show spending by category',
          'Budget status',
        ]);
      case AssistantIntentType.transactionCount:
        return _compactSuggestions([
          'Largest transaction ${_periodLabel(q.period)}',
          'How much did I spend ${_periodLabel(q.period)}?',
          'By payment source',
          'Show spending by category',
        ]);
      case AssistantIntentType.largestTransaction:
        return _compactSuggestions([
          'Top spending days',
          'How much did I spend ${_periodLabel(q.period)}?',
          'Show spending by category',
          'By payment source',
        ]);
      case AssistantIntentType.budgetStatus:
        return _compactSuggestions([
          ..._budgetSuggestions(),
          'How much did I spend this month?',
          'Show spending by category',
        ]);
    }
  }

  List<String> _starterPrompts() {
    final totalTx = _repo.transactionCount(period: PeriodFilter.month);
    if (totalTx == 0) return suggestedPrompts;
    return _compactSuggestions([
      'How much did I spend this month?',
      _topCategoryPrompt(PeriodFilter.month),
      ..._topSourceSuggestions(PeriodFilter.month),
      'Budget status',
      'Compare with last month',
    ]);
  }

  List<String> _compactSuggestions(List<String> values) {
    final out = <String>[];
    for (final value in values) {
      if (value.trim().isEmpty) continue;
      if (out.contains(value)) continue;
      out.add(value);
      if (out.length >= 4) break;
    }
    return out;
  }

  String _topCategoryPrompt(PeriodFilter period) {
    final top = _repo.topSpendingCategory(period: period);
    if (top == null) return 'Show spending by category';
    return 'How much did I spend on ${top.label.toLowerCase()} ${_periodLabel(period)}?';
  }

  List<String> _topCategorySuggestions(PeriodFilter period) {
    final rows = _repo.categoryBreakdown(period: period);
    return rows
        .take(2)
        .map(
          (row) =>
              'How much did I spend on ${row.category.label.toLowerCase()} ${_periodLabel(period)}?',
        )
        .toList();
  }

  List<String> _topSourceSuggestions(PeriodFilter period) {
    final rows = _repo.sourceBreakdown(period: period);
    return rows
        .where((row) => row.debitTotal > 0 || row.creditTotal > 0)
        .take(2)
        .map((row) => 'Show ${row.source.label} usage ${_periodLabel(period)}')
        .toList();
  }

  List<String> _budgetSuggestions() {
    return _budgets.entries
        .take(2)
        .map((e) => 'Budget status for ${e.name}')
        .toList();
  }

  String _answer(AssistantParsedQuery q) {
    switch (q.type) {
      case AssistantIntentType.greeting:
        return "Hey! What would you like to know about your money today?";
      case AssistantIntentType.help:
        return welcomeMessage();
      case AssistantIntentType.totalSpent:
        return _totalSpent(q);
      case AssistantIntentType.totalReceived:
        return _totalReceived(q);
      case AssistantIntentType.netSavings:
        return _netSavings(q);
      case AssistantIntentType.categoryBreakdown:
        return _categoryBreakdown(q);
      case AssistantIntentType.categorySpend:
        return _categorySpend(q);
      case AssistantIntentType.sourceBreakdown:
        return _sourceBreakdown(q);
      case AssistantIntentType.topDays:
        return _topDays(q);
      case AssistantIntentType.periodComparison:
        return _comparison(q);
      case AssistantIntentType.transactionCount:
        return _count(q);
      case AssistantIntentType.largestTransaction:
        return _largest(q);
      case AssistantIntentType.budgetStatus:
        return _budgetsStatus(q);
      case AssistantIntentType.unknown:
        return "I didn't quite catch that.\n\n"
            'Try asking about spending, income, categories, '
            'payment sources, budgets, or a period comparison.\n\n'
            'Example: “How much did I spend on food this month?”';
    }
  }

  String _periodLabel(PeriodFilter p) => switch (p) {
        PeriodFilter.today => 'today',
        PeriodFilter.week => 'this week',
        PeriodFilter.month => 'this month',
        PeriodFilter.quarter => 'this quarter',
        PeriodFilter.sixMonths => 'the last 6 months',
        PeriodFilter.year => 'this year',
      };

  String _fmt(double v) => _money.format(v);

  String _totalSpent(AssistantParsedQuery q) {
    if (q.source != null) {
      final list = _repo.filtered(
        period: q.period,
        typeFilter: TransactionTypeFilter.debit,
        sourceFilter: q.source,
      );
      final total = list.fold(0.0, (s, t) => s + t.amount);
      return 'Via ${q.source!.label} ${_periodLabel(q.period)}, '
          'you spent ${_fmt(total)} '
          'across ${list.length} transaction${list.length == 1 ? '' : 's'}.';
    }
    final total = _repo.totalDebit(period: q.period);
    final count = _repo
        .filtered(period: q.period, typeFilter: TransactionTypeFilter.debit)
        .length;
    if (count == 0) {
      return 'No spending recorded for ${_periodLabel(q.period)} yet.';
    }
    return 'You spent ${_fmt(total)} ${_periodLabel(q.period)} '
        '($count transaction${count == 1 ? '' : 's'}).';
  }

  String _totalReceived(AssistantParsedQuery q) {
    if (q.source != null) {
      final list = _repo.filtered(
        period: q.period,
        typeFilter: TransactionTypeFilter.credit,
        sourceFilter: q.source,
      );
      final total = list.fold(0.0, (s, t) => s + t.amount);
      return 'Via ${q.source!.label} ${_periodLabel(q.period)}, '
          'you received ${_fmt(total)}.';
    }
    final total = _repo.totalCredit(period: q.period);
    final count = _repo
        .filtered(period: q.period, typeFilter: TransactionTypeFilter.credit)
        .length;
    if (count == 0) {
      return 'No income recorded for ${_periodLabel(q.period)} yet.';
    }
    return 'You received ${_fmt(total)} ${_periodLabel(q.period)} '
        '($count credit${count == 1 ? '' : 's'}).';
  }

  String _netSavings(AssistantParsedQuery q) {
    final income = _repo.totalCredit(period: q.period);
    final spent = _repo.totalDebit(period: q.period);
    final net = income - spent;
    if (income == 0 && spent == 0) {
      return 'No transactions for ${_periodLabel(q.period)} yet.';
    }
    if (net >= 0) {
      return 'For ${_periodLabel(q.period)}:\n'
          '• Income: ${_fmt(income)}\n'
          '• Spent: ${_fmt(spent)}\n'
          '• Saved: ${_fmt(net)}';
    }
    return 'For ${_periodLabel(q.period)}:\n'
        '• Income: ${_fmt(income)}\n'
        '• Spent: ${_fmt(spent)}\n'
        '• Shortfall: ${_fmt(-net)}';
  }

  String _categoryBreakdown(AssistantParsedQuery q) {
    final rows = _repo.categoryBreakdown(period: q.period);
    if (rows.isEmpty) {
      return 'No category spending for ${_periodLabel(q.period)}.';
    }
    final total = rows.fold(0.0, (s, r) => s + r.debitTotal);
    final buf = StringBuffer('Spending by category ${_periodLabel(q.period)}:\n');
    for (final row in rows.take(8)) {
      final pct = total > 0 ? ((row.debitTotal / total) * 100).round() : 0;
      buf.writeln('• ${row.category.label}: ${_fmt(row.debitTotal)} ($pct%)');
    }
    if (rows.length > 8) {
      buf.writeln('…and ${rows.length - 8} more');
    }
    buf.write('\nTotal: ${_fmt(total)}');
    return buf.toString();
  }

  String _categorySpend(AssistantParsedQuery q) {
    final cat = q.category ?? ExpenseCategory.other;
    final total = _repo.totalDebit(period: q.period, category: cat);
    final count = _repo
        .filtered(
          period: q.period,
          typeFilter: TransactionTypeFilter.debit,
          categoryFilter: cat,
        )
        .length;
    if (count == 0) {
      return 'No ${cat.label} spending for ${_periodLabel(q.period)}.';
    }
    return 'You spent ${_fmt(total)} on ${cat.label} '
        '${_periodLabel(q.period)} ($count transaction${count == 1 ? '' : 's'}).';
  }

  String _sourceBreakdown(AssistantParsedQuery q) {
    final rows = _repo.sourceBreakdown(period: q.period);
    if (rows.isEmpty) {
      return 'No payment-source data for ${_periodLabel(q.period)}.';
    }
    final buf = StringBuffer('By payment source ${_periodLabel(q.period)}:\n');
    for (final row in rows.take(8)) {
      buf.writeln(
        '• ${row.source.label}: spent ${_fmt(row.debitTotal)}, '
        'received ${_fmt(row.creditTotal)}',
      );
    }
    return buf.toString().trimRight();
  }

  String _topDays(AssistantParsedQuery q) {
    final days = _repo.topDaysByAmount(
      typeFilter: TransactionTypeFilter.debit,
      period: q.period,
      limit: 5,
    );
    if (days.isEmpty) {
      return 'No spending days for ${_periodLabel(q.period)}.';
    }
    final buf = StringBuffer('Top spending days ${_periodLabel(q.period)}:\n');
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      buf.writeln('${i + 1}. ${_day.format(d.day)} — ${_fmt(d.amount)}');
    }
    return buf.toString().trimRight();
  }

  String _comparison(AssistantParsedQuery q) {
    final period = q.period == PeriodFilter.today ? PeriodFilter.week : q.period;
    final c = _repo.comparisonForPeriod(period);
    if (!c.hasPreviousData && c.currentSpent == 0) {
      return 'Not enough data to compare for ${_periodLabel(period)}.';
    }
    final spentDelta = c.spentChangePercent;
    final recvDelta = c.receivedChangePercent;
    final spentWord = spentDelta >= 0 ? 'up' : 'down';
    final recvWord = recvDelta >= 0 ? 'up' : 'down';
    return 'Comparison (${_periodLabel(period)} vs previous):\n'
        '• Spent now: ${_fmt(c.currentSpent)} '
        '($spentWord ${spentDelta.abs().toStringAsFixed(0)}%)\n'
        '• Previous spent: ${_fmt(c.previousSpent)}\n'
        '• Received now: ${_fmt(c.currentReceived)} '
        '($recvWord ${recvDelta.abs().toStringAsFixed(0)}%)\n'
        '• Previous received: ${_fmt(c.previousReceived)}';
  }

  String _count(AssistantParsedQuery q) {
    final list = _repo.filtered(
      period: q.period,
      categoryFilter: q.category,
      sourceFilter: q.source,
    );
    final debits =
        list.where((t) => t.isDebit).length;
    final credits = list.where((t) => t.isCredit).length;
    return 'For ${_periodLabel(q.period)}: '
        '${list.length} transaction${list.length == 1 ? '' : 's'} '
        '($debits spent, $credits received).';
  }

  String _largest(AssistantParsedQuery q) {
    final list = _repo.filtered(
      period: q.period,
      typeFilter: TransactionTypeFilter.debit,
      categoryFilter: q.category,
      sourceFilter: q.source,
    );
    if (list.isEmpty) {
      return 'No debit transactions for ${_periodLabel(q.period)}.';
    }
    Transaction biggest = list.first;
    for (final t in list) {
      if (t.amount > biggest.amount) biggest = t;
    }
    final merchant = (biggest.merchant ?? '').trim();
    final who = merchant.isEmpty ? biggest.category.label : merchant;
    return 'Largest spend ${_periodLabel(q.period)}:\n'
        '• ${_fmt(biggest.amount)} at $who\n'
        '• ${_day.format(biggest.timestamp)} · ${biggest.paymentSource.label}';
  }

  String _budgetsStatus(AssistantParsedQuery q) {
    final entries = _budgets.entries;
    if (entries.isEmpty) {
      return 'No category budgets set yet. Add some under Statistics → Edit.';
    }
    final buf = StringBuffer('Budget status (monthly):\n');
    var shown = 0;
    for (final e in entries) {
      if (q.category != null && e.linkedCategory != q.category) continue;
      final spent = _budgets.spentFor(e);
      final pct = e.budget > 0 ? ((spent / e.budget) * 100).round() : 0;
      final flag = pct >= 100
          ? 'over'
          : pct >= 80
              ? 'near limit'
              : 'ok';
      buf.writeln(
        '• ${e.name}: ${_fmt(spent)} / ${_fmt(e.budget)} ($pct%) — $flag',
      );
      shown++;
      if (shown >= 10) break;
    }
    if (shown == 0) {
      return 'No matching budget for that category.';
    }
    return buf.toString().trimRight();
  }
}
