import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';

/// Vertical timeline list grouped by original transaction date ([Transaction.timestamp]).
class HistoryTimeline extends StatelessWidget {
  const HistoryTimeline({
    super.key,
    required this.transactions,
    required this.onTap,
    this.debitColor = const Color(0xFFFF9800),
    this.creditColor = const Color(0xFF4CAF50),
    this.selectionMode = false,
    this.selectedIds = const {},
    this.onSelected,
    this.onEdit,
    this.onDelete,
    this.onToggleImportant,
    this.lineColor = const Color(0xFF7E57C2),
  });

  final List<Transaction> transactions;
  final Color debitColor;
  final Color creditColor;
  final bool selectionMode;
  final Set<String> selectedIds;
  final void Function(String id, bool selected)? onSelected;
  final ValueChanged<Transaction> onTap;
  final ValueChanged<Transaction>? onEdit;
  final ValueChanged<Transaction>? onDelete;
  final ValueChanged<Transaction>? onToggleImportant;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 24),
      itemCount: transactions.length,
      itemBuilder: (context, index) {
        final tx = transactions[index];
        final prev = index > 0 ? transactions[index - 1] : null;
        final showDate = prev == null || !_sameDay(prev.timestamp, tx.timestamp);
        final isLast = index == transactions.length - 1;
        final selected = selectedIds.contains(tx.id);

        return _TimelineRow(
          transaction: tx,
          showDate: showDate,
          isLast: isLast,
          lineColor: lineColor,
          debitColor: debitColor,
          creditColor: creditColor,
          selectionMode: selectionMode,
          selected: selected,
          onSelected: (value) => onSelected?.call(tx.id, value),
          onTap: () => onTap(tx),
          onEdit: onEdit == null ? null : () => onEdit!(tx),
          onDelete: onDelete == null ? null : () => onDelete!(tx),
          onToggleImportant:
              onToggleImportant == null ? null : () => onToggleImportant!(tx),
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.transaction,
    required this.showDate,
    required this.isLast,
    required this.lineColor,
    required this.debitColor,
    required this.creditColor,
    required this.selectionMode,
    required this.selected,
    required this.onSelected,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleImportant,
  });

  final Transaction transaction;
  final bool showDate;
  final bool isLast;
  final Color lineColor;
  final Color debitColor;
  final Color creditColor;
  final bool selectionMode;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleImportant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    final timeFmt = DateFormat('hh:mm a');
    final isDebit = transaction.isDebit;
    final amountColor = isDebit ? debitColor : creditColor;
    final title = transaction.merchant ??
        transaction.sender ??
        transaction.paymentSource.label;
    final category = transaction.category;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: showDate
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat('dd').format(transaction.timestamp),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              height: 1,
                              color: lineColor.withValues(alpha: 0.9),
                            ),
                          ),
                          Text(
                            DateFormat('MMM').format(transaction.timestamp).toUpperCase(),
                            style: TextStyle(
                              fontSize: 7,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                              color: lineColor.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          SizedBox(
            width: 10,
            child: Column(
              children: [
                Container(
                  width: 1.5,
                  height: 10,
                  color: showDate ? Colors.transparent : lineColor.withValues(alpha: 0.45),
                ),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: lineColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.scaffoldBackgroundColor,
                      width: 1.5,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 1.5,
                    color: isLast ? Colors.transparent : lineColor.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: selected
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.28)
                    : transaction.isImportant
                        ? Colors.amber.withValues(alpha: 0.08)
                        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onTap,
                  onLongPress: selectionMode
                      ? null
                      : (onEdit != null || onDelete != null || onToggleImportant != null)
                          ? () => _showActions(context)
                          : null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selectionMode) ...[
                          Checkbox(
                            value: selected,
                            onChanged: (v) => onSelected(v ?? false),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 2),
                        ],
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: category.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(category.icon, size: 18, color: category.color),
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
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  if (transaction.isImportant)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(Icons.star, size: 14, color: Colors.amber),
                                    ),
                                  if (transaction.hasReminder)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(Icons.alarm, size: 14, color: Color(0xFF00897B)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    timeFmt.format(transaction.timestamp),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  _MiniChip(
                                    label: category.label,
                                    color: category.color,
                                  ),
                                  _MiniChip(
                                    label: _channelLabel(transaction.captureChannel),
                                    color: const Color(0xFF5C6BC0),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${isDebit ? '-' : '+'}${currency.format(transaction.amount)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: amountColor,
                                fontSize: 13.5,
                              ),
                            ),
                            if (!selectionMode &&
                                (onEdit != null || onDelete != null || onToggleImportant != null))
                              PopupMenuButton<String>(
                                icon: Icon(
                                  Icons.more_vert,
                                  size: 18,
                                  color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                                ),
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
                                  if (onEdit != null)
                                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                  if (onToggleImportant != null)
                                    PopupMenuItem(
                                      value: 'important',
                                      child: Text(
                                        transaction.isImportant
                                            ? 'Unmark important'
                                            : 'Mark important',
                                      ),
                                    ),
                                  if (onDelete != null)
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
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _channelLabel(CaptureChannel channel) => switch (channel) {
        CaptureChannel.notification => 'Notification',
        CaptureChannel.sms => 'SMS',
        CaptureChannel.manual => 'Manual',
        CaptureChannel.receipt => 'Receipt',
      };

  void _showActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onEdit != null)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit transaction'),
                onTap: () {
                  Navigator.pop(ctx);
                  onEdit!();
                },
              ),
            if (onToggleImportant != null)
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
                  onToggleImportant!();
                },
              ),
            if (onDelete != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  onDelete!();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
