import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';

class TransactionDetailSheet extends StatelessWidget {
  const TransactionDetailSheet({super.key, required this.transaction});

  final Transaction transaction;

  static Future<void> show(BuildContext context, Transaction transaction) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, scrollController) => TransactionDetailSheet(
          transaction: transaction,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final dateTime = DateFormat('dd MMM yyyy, hh:mm a');
    final isDebit = transaction.isDebit;
    final color = isDebit ? const Color(0xFFFF9800) : const Color(0xFF4CAF50);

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
                backgroundColor: transaction.paymentSource.color.withValues(alpha: 0.15),
                child: Icon(
                  transaction.paymentSource.icon,
                  color: transaction.paymentSource.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.merchant ??
                          transaction.sender ??
                          transaction.paymentSource.label,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      '${isDebit ? 'Spent' : 'Received'} · ${transaction.category.label}',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              if (transaction.isImportant)
                const Icon(Icons.star, color: Colors.amber, size: 28),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '${isDebit ? '-' : '+'}${currency.format(transaction.amount)}',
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
            value: dateTime.format(transaction.timestamp),
          ),
          if (transaction.capturedAt != null)
            _DetailRow(
              icon: Icons.download_done,
              label: 'Tracked in app',
              value: dateTime.format(transaction.capturedAt!),
            ),
          _DetailRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Payment source',
            value: transaction.paymentSource.label,
          ),
          _DetailRow(
            icon: Icons.category_outlined,
            label: 'Category',
            value: transaction.category.label,
          ),
          _DetailRow(
            icon: Icons.input,
            label: 'Capture channel',
            value: _channelLabel(transaction.captureChannel),
          ),
          if (transaction.transactionUid != null)
            _DetailRow(
              icon: Icons.tag,
              label: 'Reference / UTR',
              value: transaction.transactionUid!,
            ),
          if (transaction.merchant != null)
            _DetailRow(
              icon: Icons.storefront_outlined,
              label: 'Merchant / Payee',
              value: transaction.merchant!,
            ),
          if (transaction.sender != null)
            _DetailRow(
              icon: Icons.sms_outlined,
              label: 'Sender',
              value: transaction.sender!,
            ),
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
              transaction.rawText,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          if (transaction.isRecurring || transaction.isAutoDebit) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if (transaction.isRecurring)
                  Chip(
                    avatar: const Icon(Icons.repeat, size: 16),
                    label: const Text('Recurring'),
                  ),
                if (transaction.isAutoDebit)
                  Chip(
                    avatar: const Icon(Icons.autorenew, size: 16),
                    label: const Text('Auto-debit'),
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
