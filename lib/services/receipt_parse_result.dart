import '../models/transaction.dart';
import 'receipt_app_kind.dart';

/// Structured output from [ReceiptParser.parseDocument].
class ReceiptParseResult {
  const ReceiptParseResult({
    this.transaction,
    required this.rawOcrText,
    required this.confidence,
    this.app = ReceiptAppKind.unknown,
    this.parseNotes,
  });

  final Transaction? transaction;
  final String rawOcrText;
  /// 0.0 – 1.0 parse confidence (not OCR engine confidence).
  final double confidence;
  final ReceiptAppKind app;
  final String? parseNotes;

  bool get hasAmount =>
      transaction != null && transaction!.amount > 0;

  bool get needsAttention => confidence < 0.85 || !hasAmount;
}
