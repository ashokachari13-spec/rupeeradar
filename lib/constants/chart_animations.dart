import 'package:flutter/animation.dart';

/// Shared one-shot chart motion timing for home and statistics screens.
class ChartAnimations {
  ChartAnimations._();

  /// Fast chart grow animation for bar/pie charts.
  static const duration = Duration(milliseconds: 160);

  /// Slower arrow slide so the motion is visible.
  static const arrowDuration = Duration(milliseconds: 750);

  static const curve = Curves.easeOutCubic;
}
