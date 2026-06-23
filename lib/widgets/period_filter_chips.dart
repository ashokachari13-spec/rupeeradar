import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/locale_service.dart';

class PeriodFilterChips extends StatefulWidget {
  const PeriodFilterChips({super.key});

  @override
  State<PeriodFilterChips> createState() => _PeriodFilterChipsState();
}

class _PeriodFilterChipsState extends State<PeriodFilterChips> {
  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_rebuild);
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;
    final theme = Theme.of(context);
    final s = S.current;

    return AnimatedBuilder(
      animation: filters,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: PeriodFilter.values.map((filter) {
              final isSelected = filters.periodFilter == filter;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Material(
                    color: isSelected
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => filters.setPeriodFilter(filter),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          s.periodShort(filter),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurface.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}
