// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'app_surface.dart';

class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.child,
    this.fillParent = false,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool fillParent = false,
  }) =>
      showModalBottomSheet<T>(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: fillParent
            ? const BoxConstraints()
            : const BoxConstraints(maxWidth: 440),
        builder: builder,
      );

  final String title;
  final Widget child;
  final bool fillParent;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: LayoutBuilder(builder: (context, bounds) {
          final height = fillParent
              ? bounds.maxHeight
              : MediaQuery.sizeOf(context).height * .85;
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: height,
              maxWidth: fillParent ? bounds.maxWidth : 440,
            ),
            child: SizedBox(
              width: double.infinity,
              height: fillParent ? height : null,
              child: AppSurface(
                glass: true,
                corners: const BorderRadius.vertical(top: Radius.circular(50)),
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 36,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppColors.figmaPink,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (fillParent)
                    Row(children: [
                      Expanded(
                          child: Text(title, style: AppTypography.uiTitle)),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ])
                  else
                    Text(title, style: AppTypography.uiTitle),
                  const SizedBox(height: 24),
                  Flexible(
                      fit: fillParent ? FlexFit.tight : FlexFit.loose,
                      child: child),
                ]),
              ),
            ),
          );
        }),
      );
}
