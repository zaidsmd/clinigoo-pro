import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';

/// Soft turquoise / coral gradient backdrop with a subtle "C" arc inspired by
/// the Clinigoo logo, applied globally across all screens.
class ClinigooBrandBackground extends StatelessWidget {
  const ClinigooBrandBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFEDF9FC), // Soft aqua-turquoise top-left
                Color(0xFFFFFFFF), // Clean white center
                Color(0xFFFFF5F5), // Soft coral tint bottom-right
              ],
              stops: [0.0, 0.52, 1.0],
            ),
          ),
        ),
        const IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ClinigooArcBackdropPainter(),
            ),
          ),
        ),
        child,
      ],
      ),
    );
  }
}

class _ClinigooArcBackdropPainter extends CustomPainter {
  const _ClinigooArcBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Soft radial turquoise glow (top-right)
    final topRightCenter = Offset(size.width * 0.92, size.height * 0.08);
    final turquoiseGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primary.withValues(alpha: 0.14),
          AppColors.primaryLight.withValues(alpha: 0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(
        Rect.fromCircle(center: topRightCenter, radius: size.width * 0.65),
      );
    canvas.drawCircle(topRightCenter, size.width * 0.65, turquoiseGlow);

    // 2. Soft radial coral glow (bottom-left)
    final bottomLeftCenter = Offset(size.width * 0.08, size.height * 0.92);
    final coralGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.coral.withValues(alpha: 0.11),
          AppColors.coral.withValues(alpha: 0.03),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(
        Rect.fromCircle(center: bottomLeftCenter, radius: size.width * 0.58),
      );
    canvas.drawCircle(bottomLeftCenter, size.width * 0.58, coralGlow);

    // 3. Signature "C" open arc inspired by the Clinigoo logo (top-right)
    final arcRadius = size.width * 0.34;
    final arcRect = Rect.fromCircle(
      center: Offset(size.width * 0.94, size.height * 0.11),
      radius: arcRadius,
    );
    final cArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primary.withValues(alpha: 0.14),
          AppColors.primaryDark.withValues(alpha: 0.06),
        ],
      ).createShader(arcRect);
    canvas.drawArc(arcRect, math.pi * 0.55, math.pi * 1.15, false, cArcPaint);

    // 4. Delicate coral accent arc (bottom-left)
    final lowerArcRect = Rect.fromCircle(
      center: Offset(size.width * 0.04, size.height * 0.88),
      radius: size.width * 0.24,
    );
    final coralArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = AppColors.coral.withValues(alpha: 0.09);
    canvas.drawArc(
      lowerArcRect,
      -math.pi * 0.45,
      math.pi * 0.9,
      false,
      coralArcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
