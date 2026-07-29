import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/transaction_repository.dart';

class SummaryCards extends StatelessWidget {
  const SummaryCards({
    super.key,
    required this.spent,
    required this.received,
    required this.selectedFilter,
    required this.onFilterChanged,
    this.debitColor = const Color(0xFFFF9800),
    this.creditColor = const Color(0xFF4CAF50),
  });

  final String spent;
  final String received;
  final TransactionTypeFilter selectedFilter;
  final ValueChanged<TransactionTypeFilter> onFilterChanged;
  final Color debitColor;
  final Color creditColor;

  @override
  Widget build(BuildContext context) {
    final s = S.current;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _SummaryBox(
              label: s.spent,
              amount: spent,
              color: debitColor,
              icon: Icons.arrow_upward_rounded,
              selected: selectedFilter == TransactionTypeFilter.debit,
              onTap: () => onFilterChanged(
                selectedFilter == TransactionTypeFilter.debit
                    ? TransactionTypeFilter.all
                    : TransactionTypeFilter.debit,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SummaryBox(
              label: s.received,
              amount: received,
              color: creditColor,
              icon: Icons.arrow_downward_rounded,
              selected: selectedFilter == TransactionTypeFilter.credit,
              onTap: () => onFilterChanged(
                selectedFilter == TransactionTypeFilter.credit
                    ? TransactionTypeFilter.all
                    : TransactionTypeFilter.credit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final amountColor = theme.colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.10) : scaffoldBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.55)
                  : color.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: color, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      amount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: amountColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
