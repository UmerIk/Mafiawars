// Created by Hamza Ali on 2026-11-27.
import 'package:flutter/material.dart';

import '../../theme/app_typography.dart';
import '../app_button.dart';
import 'app_surface.dart';

/// The Figma popup frame keeps content centered with a scrollable safe inset.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.child, this.minHeight = 0});

  static const maxWidth = 400.0;
  static const horizontalInset = 24.0;

  final Widget child;
  final double minHeight;

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    double minHeight = 0,
  }) =>
      showDialog<T>(
        context: context,
        builder: (context) =>
            AppDialog(child: builder(context), minHeight: minHeight),
      );

  static Future<bool?> confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) =>
      show<bool>(
        context,
        builder: (context) => AppSurface(
          radius: 20,
          glass: true,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  style: AppTypography.uiTitle, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(message,
                  style: AppTypography.uiBody, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                  child: AppButton(
                    text: 'Cancel',
                    variant: AppButtonVariant.outlined,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    text: action,
                    variant: AppButtonVariant.danger,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ]),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(horizontalInset),
        child: SizedBox(
          width: maxWidth,
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: child,
            ),
          ),
        ),
      );
}
