import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/period_filter.dart';
import '../services/filter_preferences_service.dart';
import '../services/locale_service.dart';
import '../services/transaction_repository.dart';

/// Scrollable circular period filters — shared by Home, History, and Statistics.
class PeriodFilterChips extends StatefulWidget {
  const PeriodFilterChips({super.key});

  @override
  State<PeriodFilterChips> createState() => _PeriodFilterChipsState();
}

class _PeriodFilterChipsState extends State<PeriodFilterChips> {
  static const _selectedBlue = Color(0xFF1E88E5);
  // ~15% smaller than the previous 76 / 64 / 78 sizes.
  static const _itemExtent = 65.0;
  static const _circleSize = 54.0;
  static const _rowHeight = 66.0;

  final _scrollController = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;
  bool _yearPickerOpen = false;

  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_rebuild);
    FilterPreferencesService.instance.addListener(_onFiltersChanged);
    _scrollController.addListener(_updateScrollArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: false);
      _updateScrollArrows();
      _syncYearPickerVisibility();
    });
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_rebuild);
    FilterPreferencesService.instance.removeListener(_onFiltersChanged);
    _scrollController.removeListener(_updateScrollArrows);
    _scrollController.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onFiltersChanged() {
    _syncYearPickerVisibility();
    if (mounted) setState(() {});
  }

  void _syncYearPickerVisibility() {
    final isYear =
        FilterPreferencesService.instance.periodFilter == PeriodFilter.year;
    if (!isYear && _yearPickerOpen) {
      _yearPickerOpen = false;
    }
  }

  void _updateScrollArrows() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final left = pos.pixels > 4;
    final right = pos.pixels < pos.maxScrollExtent - 4;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final target = (_scrollController.offset + delta)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollToSelected({required bool animate}) {
    if (!_scrollController.hasClients) return;
    final filters = FilterPreferencesService.instance;
    final index = PeriodFilter.values.indexOf(filters.periodFilter);
    if (index < 0) return;
    final target = (index * _itemExtent - 40)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _onSelect(PeriodFilter filter) async {
    final filters = FilterPreferencesService.instance;
    if (filter == PeriodFilter.year) {
      if (filters.periodFilter != PeriodFilter.year) {
        await filters.setYearFilter(DateTime.now().year);
      }
      setState(() => _yearPickerOpen = true);
    } else {
      setState(() => _yearPickerOpen = false);
      await filters.setPeriodFilter(filter);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelected(animate: true);
      _updateScrollArrows();
    });
  }

  Future<void> _onSelectYear(int year) async {
    await FilterPreferencesService.instance.setYearFilter(year);
    if (mounted) setState(() {});
  }

  IconData _iconFor(PeriodFilter filter) => switch (filter) {
        PeriodFilter.today => Icons.wb_sunny_outlined,
        PeriodFilter.week => Icons.calendar_view_week_outlined,
        PeriodFilter.month => Icons.calendar_month_outlined,
        PeriodFilter.quarter => Icons.pie_chart_outline_rounded,
        PeriodFilter.sixMonths => Icons.timelapse_rounded,
        PeriodFilter.year => Icons.calendar_today_outlined,
      };

  String _labelFor(PeriodFilter filter, FilterPreferencesService filters) {
    if (filter == PeriodFilter.year) {
      return filters.periodFilter == PeriodFilter.year
          ? '${filters.selectedYear}'
          : '${DateTime.now().year}';
    }
    return S.current.periodShort(filter);
  }

  @override
  Widget build(BuildContext context) {
    final filters = FilterPreferencesService.instance;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inactiveFg = isDark
        ? Colors.white.withValues(alpha: 0.88)
        : theme.colorScheme.onSurface.withValues(alpha: 0.78);
    final ringColor = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : theme.colorScheme.onSurface.withValues(alpha: 0.18);
    final arrowBorder = isDark
        ? Colors.white.withValues(alpha: 0.28)
        : theme.colorScheme.onSurface.withValues(alpha: 0.22);

    return AnimatedBuilder(
      animation: Listenable.merge([filters, TransactionRepository.instance]),
      builder: (context, _) {
        final showYears =
            _yearPickerOpen && filters.periodFilter == PeriodFilter.year;
        final years = TransactionRepository.instance.distinctTransactionYears();

        return Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _ScrollArrow(
                    icon: Icons.chevron_left_rounded,
                    enabled: _canScrollLeft,
                    borderColor: arrowBorder,
                    foreground: inactiveFg,
                    onTap: () => _scrollBy(-_itemExtent * 2),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: _rowHeight,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (_) {
                          _updateScrollArrows();
                          return false;
                        },
                        child: ListView.builder(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: PeriodFilter.values.length,
                          itemExtent: _itemExtent,
                          itemBuilder: (context, index) {
                            final filter = PeriodFilter.values[index];
                            final selected = filters.periodFilter == filter;

                            return Center(
                              child: _PeriodCircle(
                                size: _circleSize,
                                label: _labelFor(filter, filters),
                                icon: _iconFor(filter),
                                selected: selected,
                                selectedColor: _selectedBlue,
                                inactiveFg: inactiveFg,
                                ringColor: ringColor,
                                onTap: () => _onSelect(filter),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  _ScrollArrow(
                    icon: Icons.chevron_right_rounded,
                    enabled: _canScrollRight,
                    borderColor: arrowBorder,
                    foreground: inactiveFg,
                    onTap: () => _scrollBy(_itemExtent * 2),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: showYears
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                        child: SizedBox(
                          height: 34,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: years.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, index) {
                              final year = years[index];
                              final selected = year == filters.selectedYear;
                              return _YearChip(
                                year: year,
                                selected: selected,
                                selectedColor: _selectedBlue,
                                onTap: () => _onSelectYear(year),
                              );
                            },
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _YearChip extends StatelessWidget {
  const _YearChip({
    required this.year,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  final int year;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.22)
        : theme.colorScheme.onSurface.withValues(alpha: 0.16);

    return Material(
      color: selected
          ? selectedColor
          : (isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: selected ? null : Border.all(color: border),
          ),
          alignment: Alignment.center,
          child: Text(
            '$year',
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? Colors.white
                  : theme.colorScheme.onSurface.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScrollArrow extends StatelessWidget {
  const _ScrollArrow({
    required this.icon,
    required this.enabled,
    required this.borderColor,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final Color borderColor;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: Material(
        color: Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: borderColor, width: 1)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 24,
            height: 24,
            child: Icon(icon, size: 17, color: foreground),
          ),
        ),
      ),
    );
  }
}

class _PeriodCircle extends StatelessWidget {
  const _PeriodCircle({
    required this.size,
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColor,
    required this.inactiveFg,
    required this.ringColor,
    required this.onTap,
  });

  final double size;
  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedColor;
  final Color inactiveFg;
  final Color ringColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : inactiveFg;

    return Material(
      color: selected ? selectedColor : Colors.transparent,
      shape: CircleBorder(
        side: selected
            ? BorderSide.none
            : BorderSide(color: ringColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: fg),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: label.length > 6 ? 7 : 8,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
