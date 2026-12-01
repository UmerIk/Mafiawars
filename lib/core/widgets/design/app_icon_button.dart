// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import 'app_icon.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_gradients.dart';
import 'app_surface.dart';

class AppIconButton extends StatelessWidget {
  const AppIconButton(
      {super.key,
      this.icon,
      required this.label,
      required this.onPressed,
      this.size = 60,
      this.child})
      : assert(icon != null || child != null);
  final AppGlyph? icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final Widget? child;

  /// Mirrors AppBar's route-aware back affordance using the Figma glyph.
  static Widget? routeBack(BuildContext context) {
    if (ModalRoute.of(context)?.impliesAppBarDismissal != true) return null;
    return IconButton(
      icon: const AppIcon(AppGlyph.back),
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  @override
  Widget build(BuildContext context) => Tooltip(
      message: label,
      child: Semantics(
          button: true,
          label: label,
          enabled: onPressed != null,
          child: SizedBox(
              width: size,
              height: size,
              child: AppSurface(
                  radius: 15,
                  gradient: AppGradients.profile,
                  onTap: onPressed,
                  child: Center(
                      child: AppIcon.inButton(
                    child ??
                        AppIcon(icon,
                            size: size * .45, color: AppColors.figmaWhite),
                    enabled: onPressed != null,
                  ))))));
}
