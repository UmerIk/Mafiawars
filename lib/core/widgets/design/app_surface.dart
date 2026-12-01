// Created by Hamza Ali on 2026-11-25.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_effects.dart';

/// Translucent panel with an independent gradient stroke (no opaque border fill).
class AppSurface extends StatelessWidget {
  const AppSurface(
      {super.key,
      required this.child,
      this.radius = 15,
      this.corners,
      this.glass = false,
      this.padding = EdgeInsets.zero,
      this.gradient = AppGradients.burgundy,
      this.borderGradient = AppGradients.neon,
      this.shadows = AppEffects.button,
      this.onTap,
      this.borderWidth = 1});
  final Widget child;
  final double radius;
  final BorderRadius? corners;
  final bool glass;
  final EdgeInsetsGeometry padding;
  final Gradient gradient;
  final Gradient borderGradient;
  final List<BoxShadow> shadows;
  final VoidCallback? onTap;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final outerRadius = corners ?? BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: outerRadius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: outerRadius, boxShadow: shadows),
      child: CustomPaint(
        foregroundPainter:
            _GradientStroke(borderGradient, outerRadius, borderWidth),
        child: ClipRRect(
          borderRadius: outerRadius,
          // Figma uses a 10-radius glass effect over a half-opacity burgundy fill.
          child: glass
              ? BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: surface)
              : surface,
        ),
      ),
    );
  }
}

class _GradientStroke extends CustomPainter {
  const _GradientStroke(this.gradient, this.radius, this.width);
  final Gradient gradient;
  final BorderRadius radius;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    if (width <= 0) return;
    final rect = (Offset.zero & size).deflate(width / 2);
    canvas.drawRRect(
        radius.toRRect(rect),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..shader = gradient.createShader(Offset.zero & size));
  }

  @override
  bool shouldRepaint(_GradientStroke old) =>
      old.gradient != gradient || old.radius != radius || old.width != width;
}
