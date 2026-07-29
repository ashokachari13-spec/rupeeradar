import 'package:flutter/animation.dart';

/// Shared one-shot chart motion timing for home and statistics screens.
class ChartAnimations {
  ChartAnimations._();

  /// Visible grow / draw animation (same feel as Total Spent / Received).
  static const duration = Duration(milliseconds: 1100);

  /// Alias kept for older call sites.
  static const arrowDuration = duration;

  static const curve = Curves.easeOutCubic;
}
