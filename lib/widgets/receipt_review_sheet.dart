import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import '../services/receipt_app_kind.dart';
import '../services/receipt_parse_result.dart';
import '../services/receipt_uid_extractor.dart';
import '../services/transaction_repository.dart';
import 'rupeeradar_logo.dart';

/// Lets the user confirm or fix OCR-parsed receipt fields before saving.
class ReceiptReviewSheet extends StatefulWidget {
  const ReceiptReviewSheet({
    super.key,
    required this.parseResult,
  });

  final ReceiptParseResult parseResult;

  static Future<Transaction?> show(BuildContext context, ReceiptParseResult parseResult) {
    return showModalBottomSheet<Transaction?>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ReceiptReviewSheet(parseResult: parseResult),
      ),
    );
  }

  @override
  State<ReceiptReviewSheet> createState() => _ReceiptReviewSheetState();
}

class _ReceiptReviewSheetState extends State<ReceiptReviewSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _merchantController;
  late TransactionType _type;
  late PaymentSource _paymentSource;
  late ExpenseCategory _category;
  late DateTime _date;
  bool _saving = false;
  String? _errorMessage;

  ReceiptParseResult get _result => widget.parseResult;

  @override
  void initState() {
    super.initState();
    final draft = _result.transaction;
    final amount = draft?.amount ?? 0;
    _amountController = TextEditingController(text: amount > 0 ? _formatAmount(amount) : '');
    _merchantController = TextEditingController(text: draft?.merchant ?? '');
    _type = draft?.type ?? TransactionType.debit;
    _paymentSource = draft?.paymentSource ?? _paymentSourceForApp(_result.app);
    _category = draft?.category ?? ExpenseCategory.other;
    _date = _sanitizeReceiptTimestamp(draft?.timestamp ?? DateTime.now());
  }

  static String _formatAmount(double amount) =>
      amount.truncateToDouble() == amount ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);

  /// Detected amount first, then the other values OCR could not rule out.
  List<double> get _amountChoices {
    final detected = _result.transaction?.amount ?? 0;
    return [
      if (detected > 0) detected,
      ..._result.amountAlternatives.where((a) => a > 0 && a != detected),
    ];
  }

  /// OCR dates can land outside the active period filter; clamp obvious misreads.
  static DateTime _sanitizeReceiptTimestamp(DateTime parsed) {
    final now = DateTime.now();
    if (parsed.isAfter(now.add(const Duration(days: 1)))) return now;
    if (parsed.isBefore(now.subtract(const Duration(days: 730)))) return now;
    return parsed;
  }

  PaymentSource _paymentSourceForApp(ReceiptAppKind app) => switch (app) {
        ReceiptAppKind.paytm => PaymentSource.paytm,
        ReceiptAppKind.phonePe => PaymentSource.phonePe,
        ReceiptAppKind.googlePay => PaymentSource.googlePay,
        ReceiptAppKind.bhim => PaymentSource.bhimUpi,
        ReceiptAppKind.unknown => PaymentSource.other,
      };

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _errorMessage = 'Enter a valid amount');
      return;
    }

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    final draft = _result.transaction;
    final merchant = _merchantController.text.trim();
    final txnAt = _sanitizeReceiptTimestamp(
      DateTime(_date.year, _date.month, _date.day, _date.hour, _date.minute),
    );
    // Keep the category the user chose in the review sheet (e.g. Borrow / Lend).
    // Re-detecting from OCR would overwrite that — UPI receipts rarely contain those words.
    final category = _category;
    final uid = draft?.transactionUid;
    final fingerprint = ReceiptUidExtractor.buildFingerprint(
      amount: amount,
      type: _type.name,
      merchant: merchant.isEmpty ? null : merchant,
      transactionUid: uid,
      transactionAt: txnAt,
    );

    final transaction = (draft ??
            Transaction(
              id: Transaction.generateId(),
              amount: amount,
              type: _type,
              rawText: _result.rawOcrText,
              captureChannel: CaptureChannel.receipt,
              paymentSource: _paymentSource,
              category: category,
              timestamp: txnAt,
            ))
        .copyWith(
          amount: amount,
          type: _type,
          rawText: _result.rawOcrText,
          captureChannel: CaptureChannel.receipt,
          paymentSource: _paymentSource,
          category: category,
          merchant: merchant.isEmpty ? null : merchant,
          timestamp: txnAt,
          capturedAt: DateTime.now(),
          receiptFingerprint: fingerprint,
          transactionUid: uid,
        );

    final addResult = await TransactionRepository.instance.addFromReceipt(transaction);

    if (!mounted) return;
    setState(() => _saving = false);

    if (addResult.isAdded && addResult.transaction != null) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(addResult.transaction);
      }
      return;
    }

    setState(() => _errorMessage = addResult.message);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  String _appLabel(ReceiptAppKind app) => switch (app) {
        ReceiptAppKind.paytm => 'Paytm',
        ReceiptAppKind.phonePe => 'PhonePe',
        ReceiptAppKind.googlePay => 'Google Pay',
        ReceiptAppKind.bhim => 'BHIM',
        ReceiptAppKind.unknown => 'Receipt',
      };

  @override
  Widget build(BuildContext context) {
    final confidencePct = (_result.confidence * 100).round();
    final lowConfidence = _result.needsAttention;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Confirm ${_appLabel(_result.app)} receipt',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  lowConfidence ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                  color: lowConfidence ? Colors.orange : Colors.green,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  lowConfidence
                      ? 'Please verify fields ($confidencePct% match)'
                      : 'Detected from screenshot ($confidencePct% match)',
                  style: TextStyle(
                    color: lowConfidence ? Colors.orange.shade800 : Colors.green.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            if (_result.parseNotes != null) ...[
              const SizedBox(height: 4),
              Text(
                _result.parseNotes!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 16),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.debit,
                  label: Text('Spent'),
                  icon: Icon(Icons.arrow_upward),
                ),
                ButtonSegment(
                  value: TransactionType.credit,
                  label: Text('Received'),
                  icon: Icon(Icons.arrow_downward),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: lowConfidence && !_result.hasAmount,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                border: const OutlineInputBorder(),
                prefixText: '₹ ',
                errorText: lowConfidence && !_result.hasAmount ? 'Amount required' : null,
              ),
            ),
            if (_amountChoices.length > 1) ...[
              const SizedBox(height: 8),
              Text(
                'Which amount is on the receipt?',
                style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: _amountChoices.map((choice) {
                  final label = _formatAmount(choice);
                  return ChoiceChip(
                    label: Text('₹$label'),
                    selected: _amountController.text.replaceAll(',', '').trim() == label,
                    onSelected: (_) => setState(() => _amountController.text = label),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<PaymentSource>(
              initialValue: _paymentSource,
              decoration: const InputDecoration(
                labelText: 'Payment app',
                border: OutlineInputBorder(),
              ),
              items: PaymentSource.values
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          Icon(s.icon, size: 18, color: s.color),
                          const SizedBox(width: 8),
                          Text(s.label),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _paymentSource = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ExpenseCategory>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: ExpenseCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Row(
                        children: [
                          Icon(c.icon, size: 18, color: c.color),
                          const SizedBox(width: 8),
                          Text(c.label),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Date'),
              subtitle: Text(DateFormat('dd MMM yyyy, hh:mm a').format(_date)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _merchantController,
              decoration: const InputDecoration(
                labelText: 'Merchant / Payee',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ExpansionTile(
              title: const Text('OCR text preview'),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _result.rawOcrText.trim().isEmpty
                        ? 'No text detected'
                        : _result.rawOcrText,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: RupeeRadarLogo.brandBlue,
                foregroundColor: Colors.white,
              ),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Save transaction'),
            ),
          ],
        ),
      ),
    );
  }
}
