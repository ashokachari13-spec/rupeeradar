import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/payment_source.dart';

class SourceBreakdownList extends StatelessWidget {
  const SourceBreakdownList({
    super.key,
    required this.sources,
    this.debitColor = const Color(0xFFFF9800),
    this.creditColor = const Color(0xFF4CAF50),
  });

  final List<SourceTotals> sources;
  final Color debitColor;
  final Color creditColor;

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: Text('No transactions by source yet')),
        ),
      );
    }

    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Column(
      children: sources.take(8).map((item) {
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: item.source.color.withValues(alpha: 0.15),
                  child: Icon(item.source.icon, color: item.source.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.source.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${item.count} transaction${item.count == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '-${currency.format(item.debitTotal)}',
                      style: TextStyle(color: debitColor, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '+${currency.format(item.creditTotal)}',
                      style: TextStyle(color: creditColor, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
