import 'package:flutter/material.dart';

class RupeeRadarLogo extends StatelessWidget {
  const RupeeRadarLogo({
    super.key,
    this.size = 72,
    this.showLabel = false,
    this.light = true,
    this.compact = false,
  });

  final double size;
  final bool showLabel;
  final bool light;
  /// Tighter squircle clip for app bar — matches launcher icon frame.
  final bool compact;

  /// LinkedIn brand blue (app icon / in-app header & accents).
  static const brandBlue = Color(0xFF0A66C2);
  /// Deep navy from the RupeeRadar launcher artwork.
  static const brandNavy = Color(0xFF050A14);
  static const accentOrange = Color(0xFFFF9800);
  static const logoAsset = 'assets/images/rupeeradar_logo.png';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _LogoImage(size: size, compact: compact),
        if (showLabel) ...[
          SizedBox(height: size * 0.22),
          Text(
            'RupeeRadar',
            style: TextStyle(
              color: light ? Colors.white : brandBlue,
              fontSize: size * 0.3,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ],
    );
  }
}

class _LogoImage extends StatelessWidget {
  const _LogoImage({required this.size, required this.compact});

  final double size;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.22);
    final image = Image.asset(
      RupeeRadarLogo.logoAsset,
      width: size,
      height: size,
      fit: compact ? BoxFit.cover : BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: RupeeRadarLogo.brandNavy,
            borderRadius: radius,
            border: Border.all(color: RupeeRadarLogo.brandBlue, width: size * 0.04),
          ),
          alignment: Alignment.center,
          child: Text(
            '₹',
            style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.38,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      },
    );

    if (!compact) return image;

    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: RupeeRadarLogo.brandNavy,
        child: image,
      ),
    );
  }
}
