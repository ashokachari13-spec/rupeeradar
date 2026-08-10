import '../../models/expense_category.dart';
import '../../models/payment_source.dart';
import '../../models/period_filter.dart';

/// Structured intent extracted from a natural-language question.
enum AssistantIntentType {
  greeting,
  help,
  totalSpent,
  totalReceived,
  netSavings,
  categoryBreakdown,
  categorySpend,
  sourceBreakdown,
  topDays,
  periodComparison,
  transactionCount,
  largestTransaction,
  budgetStatus,
  unknown,
}

class AssistantParsedQuery {
  const AssistantParsedQuery({
    required this.type,
    this.period = PeriodFilter.month,
    this.category,
    this.source,
    this.raw = '',
  });

  final AssistantIntentType type;
  final PeriodFilter period;
  final ExpenseCategory? category;
  final PaymentSource? source;
  final String raw;
}

class AssistantMessage {
  AssistantMessage({
    required this.id,
    required this.text,
    required this.isUser,
    DateTime? timestamp,
    this.suggestions = const [],
    this.isStreaming = false,
    this.showCursor = false,
  }) : timestamp = timestamp ?? DateTime.now();

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String> suggestions;
  final bool isStreaming;
  final bool showCursor;

  AssistantMessage copyWith({
    String? text,
    List<String>? suggestions,
    bool? isStreaming,
    bool? showCursor,
  }) {
    return AssistantMessage(
      id: id,
      text: text ?? this.text,
      isUser: isUser,
      timestamp: timestamp,
      suggestions: suggestions ?? this.suggestions,
      isStreaming: isStreaming ?? this.isStreaming,
      showCursor: showCursor ?? this.showCursor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'isUser': isUser,
        'timestamp': timestamp.toIso8601String(),
        'suggestions': suggestions,
      };

  factory AssistantMessage.fromJson(Map<String, dynamic> json) {
    return AssistantMessage(
      id: json['id'] as String,
      text: json['text'] as String? ?? '',
      isUser: json['isUser'] as bool? ?? false,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      suggestions: (json['suggestions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}
