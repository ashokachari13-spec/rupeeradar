import 'expense_category.dart';
import 'payment_source.dart';

enum TransactionType { debit, credit }

enum CaptureChannel { notification, sms, manual, receipt }

class Transaction {
  Transaction({
    required this.id,
    required this.amount,
    required this.type,
    this.merchant,
    required this.rawText,
    required this.captureChannel,
    required this.paymentSource,
    required this.category,
    this.packageName,
    this.sender,
    required this.timestamp,
    this.capturedAt,
    this.transactionUid,
    this.receiptFingerprint,
    this.isManual = false,
    this.isAutoDebit = false,
    this.isRecurring = false,
    this.isImportant = false,
    this.reminderAt,
  });

  final String id;
  final double amount;
  final TransactionType type;
  final String? merchant;
  final String rawText;
  final CaptureChannel captureChannel;
  final PaymentSource paymentSource;
  final ExpenseCategory category;
  final String? packageName;
  final String? sender;
  final DateTime timestamp;
  final DateTime? capturedAt;
  final String? transactionUid;
  final String? receiptFingerprint;
  final bool isManual;
  final bool isAutoDebit;
  final bool isRecurring;
  final bool isImportant;
  /// Optional reminder for borrow/lend (and any txn).
  final DateTime? reminderAt;

  bool get isDebit => type == TransactionType.debit;
  bool get isCredit => type == TransactionType.credit;
  bool get hasReminder => reminderAt != null;

  Transaction copyWith({
    String? id,
    double? amount,
    TransactionType? type,
    String? merchant,
    String? rawText,
    CaptureChannel? captureChannel,
    PaymentSource? paymentSource,
    ExpenseCategory? category,
    String? packageName,
    String? sender,
    DateTime? timestamp,
    DateTime? capturedAt,
    String? transactionUid,
    String? receiptFingerprint,
    bool? isManual,
    bool? isAutoDebit,
    bool? isRecurring,
    bool? isImportant,
    DateTime? reminderAt,
    bool clearReminder = false,
  }) {
    return Transaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      merchant: merchant ?? this.merchant,
      rawText: rawText ?? this.rawText,
      captureChannel: captureChannel ?? this.captureChannel,
      paymentSource: paymentSource ?? this.paymentSource,
      category: category ?? this.category,
      packageName: packageName ?? this.packageName,
      sender: sender ?? this.sender,
      timestamp: timestamp ?? this.timestamp,
      capturedAt: capturedAt ?? this.capturedAt,
      transactionUid: transactionUid ?? this.transactionUid,
      receiptFingerprint: receiptFingerprint ?? this.receiptFingerprint,
      isManual: isManual ?? this.isManual,
      isAutoDebit: isAutoDebit ?? this.isAutoDebit,
      isRecurring: isRecurring ?? this.isRecurring,
      isImportant: isImportant ?? this.isImportant,
      reminderAt: clearReminder ? null : (reminderAt ?? this.reminderAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'type': type.name,
        'merchant': merchant,
        'rawText': rawText,
        'captureChannel': captureChannel.name,
        'paymentSource': paymentSource.name,
        'category': category.name,
        'packageName': packageName,
        'sender': sender,
        'timestamp': timestamp.toIso8601String(),
        'capturedAt': capturedAt?.toIso8601String(),
        'transactionUid': transactionUid,
        'receiptFingerprint': receiptFingerprint,
        'isManual': isManual,
        'isAutoDebit': isAutoDebit,
        'isRecurring': isRecurring,
        'isImportant': isImportant,
        'reminderAt': reminderAt?.toIso8601String(),
      };

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final captureChannel = json.containsKey('captureChannel')
        ? CaptureChannel.values.byName(json['captureChannel'] as String)
        : CaptureChannel.values.byName(json['source'] as String);

    ExpenseCategory category;
    try {
      category = json.containsKey('category')
          ? ExpenseCategory.values.byName(json['category'] as String)
          : ExpenseCategory.other;
    } catch (_) {
      category = ExpenseCategory.other;
    }

    return Transaction(
      id: json['id'] as String,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      type: TransactionType.values.byName(json['type'] as String),
      merchant: json['merchant'] as String?,
      rawText: json['rawText'] as String,
      captureChannel: captureChannel,
      paymentSource: json.containsKey('paymentSource')
          ? PaymentSource.values.byName(json['paymentSource'] as String)
          : PaymentSource.other,
      category: category,
      packageName: json['packageName'] as String?,
      sender: json['sender'] as String?,
      timestamp: DateTime.parse(json['timestamp'] as String),
      capturedAt: json['capturedAt'] != null
          ? DateTime.parse(json['capturedAt'] as String)
          : null,
      transactionUid: json['transactionUid'] as String?,
      receiptFingerprint: json['receiptFingerprint'] as String?,
      isManual: json['isManual'] as bool? ?? false,
      isAutoDebit: json['isAutoDebit'] as bool? ?? false,
      isRecurring: json['isRecurring'] as bool? ?? false,
      isImportant: json['isImportant'] as bool? ?? false,
      reminderAt: json['reminderAt'] != null
          ? DateTime.tryParse(json['reminderAt'] as String)
          : null,
    );
  }

  static String generateId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${DateTime.now().hashCode}';
}
