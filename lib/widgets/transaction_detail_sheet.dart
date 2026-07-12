import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import '../services/reminder_notification_service.dart';
import '../services/transaction_repository.dart';

class TransactionDetailSheet extends StatefulWidget {
  const TransactionDetailSheet({super.key, required this.transaction});

  final Transaction transaction;

  static Future<void> show(BuildContext context, Transaction transaction) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        builder: (context, scrollController) => TransactionDetailSheet(
          transaction: transaction,
        ),
      ),
    );
  }

  @override
  State<TransactionDetailSheet> createState() => _TransactionDetailSheetState();
}

class _TransactionDetailSheetState extends State<TransactionDetailSheet> {
  late Transaction _txn;

  @override
  void initState() {
    super.initState();
    _txn = widget.transaction;
    TransactionRepository.instance.addListener(_syncFromRepo);
  }

  @override
  void dispose() {
    TransactionRepository.instance.removeListener(_syncFromRepo);
    super.dispose();
  }

  void _syncFromRepo() {
    final matches = TransactionRepository.instance.transactions
        .where((t) => t.id == _txn.id)
        .toList();
    if (matches.isNotEmpty && mounted) setState(() => _txn = matches.first);
  }

  Future<void> _setReminder() async {
    final now = DateTime.now();
    final initial = _txn.reminderAt != null && _txn.reminderAt!.isAfter(now)
        ? _txn.reminderAt!
        : now.add(const Duration(days: 1));

    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
      helpText: 'Reminder date',
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Reminder time',
    );
    if (time == null || !mounted) return;

    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!when.isAfter(DateTime.now())) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pick a future date and time')),
        );
      }
      return;
    }

    final updated = _txn.copyWith(reminderAt: when);
    await TransactionRepository.instance.updateTransaction(updated);
    try {
      await ReminderNotificationService.instance.scheduleForTransaction(updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reminder saved, but notifications need Alarms & reminders permission. Enable it in system settings.',
          ),
        ),
      );
      setState(() => _txn = updated);
      return;
    }
    if (!mounted) return;
    setState(() => _txn = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Reminder set for ${DateFormat('dd MMM yyyy, hh:mm a').format(when)}',
        ),
      ),
    );
  }

  Future<void> _clearReminder() async {
    final updated = _txn.copyWith(clearReminder: true);
    await TransactionRepository.instance.updateTransaction(updated);
    await ReminderNotificationService.instance.cancelForTransaction(updated.id);
    if (!mounted) return;
    setState(() => _txn = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reminder cleared')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final dateTime = DateFormat('dd MMM yyyy, hh:mm a');
    final isDebit = _txn.isDebit;
    final color = isDebit ? const Color(0xFFFF9800) : const Color(0xFF4CAF50);
    final showReminderActions = _txn.category.isBorrowOrLend || _txn.hasReminder;

    return Material(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: _txn.paymentSource.color.withValues(alpha: 0.15),
                child: Icon(
                  _txn.paymentSource.icon,
                  color: _txn.paymentSource.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _txn.merchant ??
                          _txn.sender ??
                          _txn.paymentSource.label,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      '${isDebit ? 'Spent' : 'Received'} · ${_txn.category.label}',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              if (_txn.isImportant)
                const Icon(Icons.star, color: Colors.amber, size: 28),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '${isDebit ? '-' : '+'}${currency.format(_txn.amount)}',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 20),
          _DetailRow(
            icon: Icons.event,
            label: 'Transaction time',
            value: dateTime.format(_txn.timestamp),
          ),
          if (_txn.capturedAt != null)
            _DetailRow(
              icon: Icons.download_done,
              label: 'Tracked in app',
              value: dateTime.format(_txn.capturedAt!),
            ),
          _DetailRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Payment source',
            value: _txn.paymentSource.label,
          ),
          _DetailRow(
            icon: Icons.category_outlined,
            label: 'Category',
            value: _txn.category.label,
          ),
          _DetailRow(
            icon: Icons.input,
            label: 'Capture channel',
            value: _channelLabel(_txn.captureChannel),
          ),
          if (_txn.transactionUid != null)
            _DetailRow(
              icon: Icons.tag,
              label: 'Reference / UTR',
              value: _txn.transactionUid!,
            ),
          if (_txn.merchant != null)
            _DetailRow(
              icon: Icons.storefront_outlined,
              label: 'Merchant / Payee',
              value: _txn.merchant!,
            ),
          if (_txn.sender != null)
            _DetailRow(
              icon: Icons.sms_outlined,
              label: 'Sender',
              value: _txn.sender!,
            ),
          if (_txn.reminderAt != null)
            _DetailRow(
              icon: Icons.alarm,
              label: 'Reminder',
              value: dateTime.format(_txn.reminderAt!),
            ),
          if (showReminderActions) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _setReminder,
              icon: const Icon(Icons.alarm_add),
              label: Text(_txn.hasReminder ? 'Change reminder' : 'Set reminder'),
            ),
            if (_txn.hasReminder) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _clearReminder,
                icon: const Icon(Icons.alarm_off),
                label: const Text('Clear reminder'),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Text(
            'Raw text',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _txn.rawText,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          if (_txn.isRecurring || _txn.isAutoDebit) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (_txn.isRecurring)
                  const Chip(
                    avatar: Icon(Icons.repeat, size: 16),
                    label: Text('Recurring'),
                  ),
                if (_txn.isAutoDebit)
                  const Chip(
                    avatar: Icon(Icons.autorenew, size: 16),
                    label: Text('Auto-debit'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _channelLabel(CaptureChannel channel) => switch (channel) {
        CaptureChannel.notification => 'Notification',
        CaptureChannel.sms => 'SMS',
        CaptureChannel.manual => 'Manual entry',
        CaptureChannel.receipt => 'Shared receipt',
      };
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
