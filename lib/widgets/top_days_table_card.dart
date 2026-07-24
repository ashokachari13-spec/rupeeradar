import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Side-by-side top spending / receiving days with a Top-N filter.
class TopDaysDualCard extends StatelessWidget {
  const TopDaysDualCard({
    super.key,
    required this.spendRows,
    required this.incomeRows,
    required this.limit,
    required this.onLimitChanged,
    this.spendAccent = const Color(0xFFFFA21A),
    this.incomeAccent = const Color(0xFF5EB761),
    this.limitOptions = const [3, 5, 10],
  });

  final List<({DateTime day, double amount})> spendRows;
  final List<({DateTime day, double amount})> incomeRows;
  final int limit;
  final ValueChanged<int> onLimitChanged;
  final Color spendAccent;
  final Color incomeAccent;
  final List<int> limitOptions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final divider = theme.colorScheme.onSurface.withValues(alpha: 0.1);
    final spend = spendRows.take(limit).toList();
    final income = incomeRows.take(limit).toList();

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Top Days',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'Show',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: divider),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: limitOptions.contains(limit) ? limit : limitOptions.first,
                      isDense: true,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      items: [
                        for (final n in limitOptions)
                          DropdownMenuItem(
                            value: n,
                            child: Text('Top $n'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) onLimitChanged(v);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: divider),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TopDaysColumn(
                    title: 'Spending',
                    accent: spendAccent,
                    rows: spend,
                    divider: divider,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: divider,
                ),
                Expanded(
                  child: _TopDaysColumn(
                    title: 'Receiving',
                    accent: incomeAccent,
                    rows: income,
                    divider: divider,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopDaysColumn extends StatelessWidget {
  const _TopDaysColumn({
    required this.title,
    required this.accent,
    required this.rows,
    required this.divider,
  });

  final String title;
  final Color accent;
  final List<({DateTime day, double amount})> rows;
  final Color divider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final dateFmt = DateFormat('d MMM');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                child: Text(
                  '#',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Day',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Text(
                'Amt',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: divider),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'No data',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          )
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: divider),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      dateFmt.format(rows[i].day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    currency.format(rows[i].amount),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}
