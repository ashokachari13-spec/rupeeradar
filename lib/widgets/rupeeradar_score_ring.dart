import 'package:flutter/material.dart';

import '../constants/chart_animations.dart';
import '../services/financial_score.dart';

/// Compact animated circular RupeeRadar score ring.
class RupeeRadarScoreRing extends StatefulWidget {
  const RupeeRadarScoreRing({
    super.key,
    required this.score,
    this.size = 74,
    this.strokeWidth = 6,
    this.onTap,
  });

  final int score;
  final double size;
  final double strokeWidth;
  final VoidCallback? onTap;

  @override
  State<RupeeRadarScoreRing> createState() => _RupeeRadarScoreRingState();
}

class _RupeeRadarScoreRingState extends State<RupeeRadarScoreRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: ChartAnimations.duration,
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: ChartAnimations.curve,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant RupeeRadarScoreRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score) {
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
    final theme = Theme.of(context);
    final scoreColor = FinancialScore.scoreColorFor(widget.score);
    final scoreFontSize = widget.size * 0.34;
    final suffixFontSize = widget.size * 0.13;

    Widget ring = AnimatedBuilder(
      animation: _progress,
      builder: (context, _) {
        final t = _progress.value;
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: widget.size,
                height: widget.size,
                child: CircularProgressIndicator(
                  value: (widget.score / 100) * t,
                  strokeWidth: widget.strokeWidth,
                  backgroundColor:
                      theme.colorScheme.onSurface.withValues(alpha: 0.1),
                  color: scoreColor,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${widget.score}',
                    style: TextStyle(
                      fontSize: scoreFontSize,
                      fontWeight: FontWeight.w800,
                      color: scoreColor,
                      height: 1,
                    ),
                  ),
                  Text(
                    '/100',
                    style: TextStyle(
                      fontSize: suffixFontSize,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (widget.onTap == null) return ring;

    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: widget.onTap,
        child: ring,
      ),
    );
  }
}
