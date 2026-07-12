import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_strings_scope.dart';
import '../models/expense_category.dart';
import '../models/payment_source.dart';
import '../models/transaction.dart';
import '../services/locale_service.dart';
import '../services/transaction_repository.dart';
import '../widgets/labeled_text_field_row.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  static const _accent = Color(0xFF0A66C2);

  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _noteController = TextEditingController();

  TransactionType _type = TransactionType.debit;
  PaymentSource _paymentSource = PaymentSource.bhimUpi;
  ExpenseCategory _category = ExpenseCategory.other;
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    LocaleService.instance.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocaleService.instance.removeListener(_onLocaleChanged);
    _amountController.dispose();
    _merchantController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final s = context.s;
    final picked = await showCompactDatePicker(
      context: context,
      title: s.date,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickPaymentSource() async {
    final s = context.s;
    final picked = await _openSheet<PaymentSource>(
      title: s.paymentSource,
      items: PaymentSource.values,
      selected: _paymentSource,
      itemLabel: (item) => item.label,
      leading: (item) => Icon(item.icon, size: 18, color: item.color),
    );
    if (picked != null) setState(() => _paymentSource = picked);
  }

  Future<void> _pickCategory() async {
    final s = context.s;
    final picked = await _openSheet<ExpenseCategory>(
      title: s.category,
      items: ExpenseCategory.values,
      selected: _category,
      itemLabel: (item) => item.label,
      leading: (item) => Icon(item.icon, size: 18, color: item.color),
    );
    if (picked != null) setState(() => _category = picked);
  }

  Future<T?> _openSheet<T>({
    required String title,
    required List<T> items,
    required T selected,
    required String Function(T) itemLabel,
    Widget Function(T)? leading,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.42,
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  title,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final item = items[index];
                    final isSelected = item == selected;
                    return ListTile(
                      dense: true,
                      selected: isSelected,
                      leading: leading?.call(item),
                      title: Text(
                        itemLabel(item),
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: _accent)
                          : null,
                      onTap: () => Navigator.pop(ctx, item),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    final s = context.s;
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      _showMessage(s.enterValidAmount);
      return;
    }

    setState(() => _saving = true);
    final added = await TransactionRepository.instance.addManual(
      amount: amount,
      type: _type,
      paymentSource: _paymentSource,
      category: _category,
      timestamp: DateTime(_date.year, _date.month, _date.day, 12),
      merchant: _merchantController.text.trim().isEmpty
          ? null
          : _merchantController.text.trim(),
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (added != null) {
      _amountController.clear();
      _merchantController.clear();
      _noteController.clear();
      _showMessage(s.transactionAdded);
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final dateLabel = DateFormat('dd MMM yyyy', s.lang.locale.toString()).format(_date);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF151A22) : theme.colorScheme.surface;
    final dashColor = isDark
        ? Colors.white.withValues(alpha: 0.28)
        : theme.colorScheme.outline.withValues(alpha: 0.45);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          s.addManualTransaction,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _TypePill(
                label: s.spent,
                selected: _type == TransactionType.debit,
                icon: Icons.arrow_upward_rounded,
                accent: _accent,
                onTap: () => setState(() => _type = TransactionType.debit),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TypePill(
                label: s.received,
                selected: _type == TransactionType.credit,
                icon: Icons.arrow_downward_rounded,
                accent: _accent,
                onTap: () => setState(() => _type = TransactionType.credit),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        CustomPaint(
          painter: _DashedRRectPainter(
            color: dashColor,
            radius: 18,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                _AmountRow(
                  label: s.amount,
                  controller: _amountController,
                  accent: _accent,
                ),
                const _FormDivider(),
                _SelectRow(
                  icon: Icons.account_balance_wallet_outlined,
                  label: s.paymentSource,
                  value: _paymentSource.label,
                  accent: _accent,
                  onTap: _pickPaymentSource,
                ),
                const _FormDivider(),
                _SelectRow(
                  icon: Icons.category_outlined,
                  label: s.category,
                  value: _category.label,
                  accent: _accent,
                  onTap: _pickCategory,
                ),
                const _FormDivider(),
                _SelectRow(
                  icon: Icons.calendar_month_outlined,
                  label: s.date,
                  value: dateLabel,
                  accent: _accent,
                  trailingIcon: Icons.event_outlined,
                  onTap: _pickDate,
                ),
                const _FormDivider(),
                _TextRow(
                  icon: Icons.person_outline,
                  label: s.merchantOptional,
                  controller: _merchantController,
                  hint: 'Swiggy',
                  accent: _accent,
                ),
                const _FormDivider(),
                _TextRow(
                  icon: Icons.notes_outlined,
                  label: s.noteOptional,
                  controller: _noteController,
                  hint: 'Lunch order',
                  accent: _accent,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        CustomPaint(
          painter: _WavePainter(
            color: isDark
                ? Colors.white.withValues(alpha: 0.18)
                : theme.colorScheme.outline.withValues(alpha: 0.35),
          ),
          child: const SizedBox(height: 18, width: double.infinity),
        ),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton(
            onPressed: _saving ? null : _save,
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: _accent, width: 1.4),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _accent,
                    ),
                  )
                : Text(
                    s.save,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
          ),
        ),
      ],
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({
    required this.label,
    required this.selected,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = selected
        ? accent.withValues(alpha: 0.10)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35);
    final fg = selected
        ? accent
        : theme.colorScheme.onSurface.withValues(alpha: 0.75);
    final border = selected
        ? accent
        : theme.colorScheme.onSurface.withValues(alpha: 0.18);

    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border, width: selected ? 1.5 : 1)),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? Icons.check_rounded : icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormDivider extends StatelessWidget {
  const _FormDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 56,
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.accent});

  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 18, color: accent),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.controller,
    required this.accent,
  });

  final String label;
  final TextEditingController controller;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          _IconBadge(icon: Icons.currency_rupee, accent: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
          SizedBox(
            width: 110,
            child: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                prefixText: '₹ ',
                hintText: '250',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectRow extends StatelessWidget {
  const _SelectRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.onTap,
    this.trailingIcon = Icons.chevron_right,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final VoidCallback onTap;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            _IconBadge(icon: icon, accent: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(width: 2),
            Icon(
              trailingIcon,
              size: 18,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextRow extends StatelessWidget {
  const _TextRow({
    required this.icon,
    required this.label,
    required this.controller,
    required this.hint,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final TextEditingController controller;
  final String hint;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          _IconBadge(icon: icon, accent: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.6, 0.6, size.width - 1.2, size.height - 1.2),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 5.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final path = Path();
    const amp = 4.0;
    const wave = 18.0;
    path.moveTo(0, size.height * 0.55);
    for (double x = 0; x <= size.width; x += 1) {
      final y = size.height * 0.55 + math.sin((x / wave) * math.pi * 2) * amp;
      path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) => oldDelegate.color != color;
}
