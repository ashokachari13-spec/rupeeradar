import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_strings_scope.dart';
import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import '../services/locale_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/labeled_picker_row.dart';
import '../widgets/labeled_text_field_row.dart';
import '../widgets/rupeeradar_logo.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _noteController = TextEditingController();

  TransactionType _type = TransactionType.debit;
  PaymentSource _paymentSource = PaymentSource.bhimUpi;
  ExpenseCategory _category = ExpenseCategory.other;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_onLocaleChanged);
    _amountController.dispose();
    _merchantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final s = context.s;
    final picked = await showCompactDatePicker(
      context: context,
      title: s.date,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final s = context.s;
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      _showMessage(s.enterValidAmount);
      return;
    }

    setState(() => _saving = true);
    final added = await TransactionRepository.instance.addManual(
      amount: amount,
      type: _type,
      paymentSource: _paymentSource,
      category: _category,
      timestamp: DateTime(_date.year, _date.month, _date.day, 12),
      merchant: _merchantController.text.trim().isEmpty
          ? null
          : _merchantController.text.trim(),
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (added != null) {
      _amountController.clear();
      _merchantController.clear();
      _noteController.clear();
      _showMessage(s.transactionAdded);
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final dateLabel = DateFormat('dd MMM yyyy', s.lang.locale.toString()).format(_date);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          s.addManualTransaction,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SegmentedButton<TransactionType>(
          segments: [
            ButtonSegment(
              value: TransactionType.debit,
              label: Text(s.spent),
              icon: const Icon(Icons.arrow_upward),
            ),
            ButtonSegment(
              value: TransactionType.credit,
              label: Text(s.received),
              icon: const Icon(Icons.arrow_downward),
            ),
          ],
          selected: {_type},
          onSelectionChanged: (value) => setState(() => _type = value.first),
        ),
        const SizedBox(height: 12),
        LabeledTextFieldRow(
          label: s.amount,
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          prefixText: '₹ ',
          hint: '250',
        ),
        LabeledPickerRow<PaymentSource>(
          label: s.paymentSource,
          value: _paymentSource,
          items: PaymentSource.values,
          itemLabel: (source) => source.label,
          leadingBuilder: (source) =>
              Icon(source.icon, size: 18, color: source.color),
          onChanged: (value) => setState(() => _paymentSource = value),
        ),
        LabeledPickerRow<ExpenseCategory>(
          label: s.category,
          value: _category,
          items: ExpenseCategory.values,
          itemLabel: (cat) => cat.label,
          leadingBuilder: (cat) => Icon(cat.icon, size: 18, color: cat.color),
          onChanged: (value) => setState(() => _category = value),
        ),
        LabeledDateRow(
          label: s.date,
          valueLabel: dateLabel,
          onTap: _pickDate,
        ),
        LabeledTextFieldRow(
          label: s.merchantOptional,
          controller: _merchantController,
          hint: 'Swiggy',
        ),
        LabeledTextFieldRow(
          label: s.noteOptional,
          controller: _noteController,
          hint: 'Lunch order',
        ),
        const SizedBox(height: 24),
        Center(
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: RupeeRadarLogo.brandBlue,
              foregroundColor: Colors.white,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(s.saveTransaction),
          ),
        ),
      ],
    );
  }
}
