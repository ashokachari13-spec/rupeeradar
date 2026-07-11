import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/locale_service.dart';
import 'year_filter_sheet.dart';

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
    final currentYear = DateTime.now().year;

    return AnimatedBuilder(
      animation: filters,
      builder: (context, _) {
        final yearChipLabel = filters.periodFilter == PeriodFilter.year
            ? '${filters.selectedYear}'
            : '$currentYear';

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              for (final filter in PeriodFilter.values)
                if (filter != PeriodFilter.year)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _PeriodChip(
                        label: s.periodShort(filter),
                        isSelected: filters.periodFilter == filter,
                        theme: theme,
                        onTap: () => filters.setPeriodFilter(filter),
                      ),
                    ),
                  ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _PeriodChip(
                    label: yearChipLabel,
                    isSelected: filters.periodFilter == PeriodFilter.year,
                    theme: theme,
                    onTap: () => YearFilterSheet.show(context),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    required this.label,
    required this.isSelected,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            label,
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
    );
  }
}
