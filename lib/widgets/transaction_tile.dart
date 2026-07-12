import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.debitColor = const Color(0xFFFF9800),
    this.creditColor = const Color(0xFF4CAF50),
    this.selectionMode = false,
    this.selected = false,
    this.onSelected,
    this.onEdit,
    this.onDelete,
    this.onToggleImportant,
    this.onTap,
  });

  final Transaction transaction;
  final Color debitColor;
  final Color creditColor;
  final bool selectionMode;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleImportant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final dateFormat = DateFormat('dd MMM, hh:mm a');
    final isDebit = transaction.isDebit;
    final color = isDebit ? debitColor : creditColor;
    final captured = transaction.capturedAt;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: transaction.isImportant
          ? Colors.amber.withValues(alpha: 0.08)
          : selectionMode && selected
              ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.25)
              : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: selectionMode ? null : () => _showActions(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectionMode) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Checkbox(
                    value: selected,
                    onChanged: (value) => onSelected?.call(value ?? false),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              CircleAvatar(
                radius: 20,
                backgroundColor: transaction.paymentSource.color.withValues(alpha: 0.15),
                child: Icon(
                  transaction.paymentSource.icon,
                  color: transaction.paymentSource.color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            transaction.merchant ??
                                transaction.sender ??
                                transaction.paymentSource.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (transaction.isImportant)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(Icons.star, size: 16, color: Colors.amber),
                          ),
                        if (transaction.hasReminder)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(Icons.alarm, size: 16, color: Color(0xFF00897B)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      transaction.rawText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _TypeChip(isDebit: isDebit, color: color),
                        _CategoryChip(category: transaction.category),
                        _ChannelChip(channel: transaction.captureChannel),
                        Text(
                          'Txn: ${dateFormat.format(transaction.timestamp)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        if (captured != null &&
                            captured.difference(transaction.timestamp).inMinutes.abs() > 1)
                          Text(
                            'Tracked: ${dateFormat.format(captured)}',
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isDebit ? '-' : '+'}${currencyFormat.format(transaction.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: color,
                      fontSize: 14,
                    ),
                  ),
                  if (!selectionMode)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, size: 20),
                      padding: EdgeInsets.zero,
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            onEdit?.call();
                          case 'important':
                            onToggleImportant?.call();
                          case 'delete':
                            onDelete?.call();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(
                          value: 'important',
                          child: Text(
                            transaction.isImportant ? 'Unmark important' : 'Mark important',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit transaction'),
              onTap: () {
                Navigator.pop(ctx);
                onEdit?.call();
              },
            ),
            ListTile(
              leading: Icon(
                transaction.isImportant ? Icons.star : Icons.star_outline,
                color: Colors.amber,
              ),
              title: Text(
                transaction.isImportant ? 'Remove important mark' : 'Mark as important',
              ),
              onTap: () {
                Navigator.pop(ctx);
                onToggleImportant?.call();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                onDelete?.call();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.isDebit, required this.color});

  final bool isDebit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        isDebit ? 'Spent' : 'Received',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});

  final ExpenseCategory category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        category.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: category.color,
        ),
      ),
    );
  }
}

class _ChannelChip extends StatelessWidget {
  const _ChannelChip({required this.channel});

  final CaptureChannel channel;

  @override
  Widget build(BuildContext context) {
    final label = switch (channel) {
      CaptureChannel.notification => 'Notification',
      CaptureChannel.sms => 'SMS',
      CaptureChannel.manual => 'Manual',
      CaptureChannel.receipt => 'Receipt',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Colors.blue.shade700,
        ),
      ),
    );
  }
}
