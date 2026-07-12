import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/transaction_repository.dart';
import '../constants/chart_animations.dart';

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
            child: _SummaryTile(
              label: s.spent,
              amount: spent,
              color: debitColor,
              icon: Icons.arrow_upward,
              animateUp: true,
              selected: selectedFilter == TransactionTypeFilter.debit,
              onTap: () => onFilterChanged(
                selectedFilter == TransactionTypeFilter.debit
                    ? TransactionTypeFilter.all
                    : TransactionTypeFilter.debit,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryTile(
              label: s.received,
              amount: received,
              color: creditColor,
              icon: Icons.arrow_downward,
              animateUp: false,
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

/// Matches Borrow/Lend tile layout; keeps Spent/Received brand colors.
class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    required this.onTap,
    required this.selected,
    required this.animateUp,
  });

  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final bool animateUp;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: 0.16) : color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.25),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _AnimatedArrowIcon(icon: icon, color: color, animateUp: animateUp),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: color,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                amount,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedArrowIcon extends StatefulWidget {
  const _AnimatedArrowIcon({
    required this.icon,
    required this.color,
    required this.animateUp,
  });

  final IconData icon;
  final Color color;
  final bool animateUp;

  @override
  State<_AnimatedArrowIcon> createState() => _AnimatedArrowIconState();
}

class _AnimatedArrowIconState extends State<_AnimatedArrowIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ChartAnimations.arrowDuration,
    );

    final begin = widget.animateUp ? 8.0 : -8.0;
    _offset = Tween<double>(begin: begin, end: 0).animate(
      CurvedAnimation(parent: _controller, curve: ChartAnimations.curve),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(_AnimatedArrowIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateUp != widget.animateUp) {
      final begin = widget.animateUp ? 8.0 : -8.0;
      _offset = Tween<double>(begin: begin, end: 0).animate(
        CurvedAnimation(parent: _controller, curve: ChartAnimations.curve),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _offset,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _offset.value),
          child: child,
        );
      },
      child: Icon(widget.icon, color: widget.color, size: 18),
    );
  }
}
