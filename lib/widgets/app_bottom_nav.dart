import 'package:flutter/material.dart';

class AppBottomNavItem {
  const AppBottomNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Color color;
}

/// Dark floating pill footer matching the RupeeRadar nav mock.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final List<AppBottomNavItem> items;
  final ValueChanged<int> onDestinationSelected;

  static const _barColor = Color(0xFF1A1D24);
  static const _inactiveDot = Color(0xFF6B7280);
  static const _waveColor = Color(0xFF3A3F4A);

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 10 + bottomInset * 0.35),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _barColor,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: SizedBox(
          height: 74,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _NavWavePainter(
                    itemCount: items.length,
                    selectedIndex: selectedIndex,
                    color: _waveColor,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavTab(
                        item: items[i],
                        selected: i == selectedIndex,
                        onTap: () => onDestinationSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final AppBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = item.color;
    final iconColor = selected ? color : AppBottomNav._inactiveDot;
    final dotColor = selected ? color : AppBottomNav._inactiveDot;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 22,
              color: iconColor,
            ),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 7 : 5,
              height: selected ? 7 : 5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.55),
                          blurRadius: 6,
                        ),
                      ]
                    : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.72),
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavWavePainter extends CustomPainter {
  _NavWavePainter({
    required this.itemCount,
    required this.selectedIndex,
    required this.color,
  });

  final int itemCount;
  final int selectedIndex;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (itemCount <= 0) return;

    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final midY = size.height * 0.42;
    final slot = size.width / itemCount;

    path.moveTo(slot * 0.5, midY);
    for (var i = 1; i < itemCount; i++) {
      final x0 = slot * (i - 0.5);
      final x1 = slot * (i + 0.5);
      final dip = (i - 1 == selectedIndex || i == selectedIndex) ? 5.0 : 3.0;
      path.cubicTo(
        x0 + slot * 0.28,
        midY + dip,
        x1 - slot * 0.28,
        midY + dip,
        x1,
        midY,
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _NavWavePainter oldDelegate) =>
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.itemCount != itemCount ||
      oldDelegate.color != color;
}
