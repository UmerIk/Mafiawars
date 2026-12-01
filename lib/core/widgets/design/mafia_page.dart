// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import '../../design/app_assets.dart';
import '../../theme/app_colors.dart';
import 'route_visibility.dart';

/// Phone-width content stays readable on tablets; short screens can scroll.
/// Artwork fills the screen and content has a margin below the safe inset.
class MafiaPage extends StatelessWidget {
  const MafiaPage(
      {super.key,
      required this.child,
      this.scrollable = true,
      this.padding = const EdgeInsets.fromLTRB(30, 0, 30, 32),
      this.background = true,
      this.backgroundOverlay,
      this.onVisible});
  static const topMargin = 16.0;

  final Widget child;
  final bool scrollable;
  final EdgeInsets padding;
  final bool background;
  final Widget? backgroundOverlay;
  final ValueChanged<bool>? onVisible;

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      backgroundColor: AppColors.figmaTextFieldBg,
      body: Stack(fit: StackFit.expand, children: [
        if (background)
          Image.asset(AppAssets.background,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              excludeFromSemantics: true),
        if (backgroundOverlay != null) IgnorePointer(child: backgroundOverlay!),
        SafeArea(child: LayoutBuilder(builder: (context, constraints) {
          final scale = (constraints.maxWidth / 440).clamp(.8, 1.15);
          final content = Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 506),
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          padding.left * scale,
                          topMargin + padding.top * scale,
                          padding.right * scale,
                          padding.bottom * scale),
                      child: child)));
          return scrollable
              ? SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: content)
              : content;
        })),
      ]),
    );
    final reveal = onVisible;
    return reveal == null
        ? page
        : RouteVisibility(onVisible: reveal, child: page);
  }
}
