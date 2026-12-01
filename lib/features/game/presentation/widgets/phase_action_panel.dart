// Created by Hamza Ali on 2026-11-25.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/widgets/design/design_components.dart';

/// Night prompts hug their contents. Day voting retains a scrollable target list.
class PhaseActionPanel extends StatelessWidget {
  const PhaseActionPanel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.seconds,
    required this.child,
    this.footer,
    this.fitContent = false,
    this.sunrise = false,
  });

  final String title, subtitle;
  final Color color;
  final int seconds;
  final bool fitContent, sunrise;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final nightAction = fitContent && !sunrise;
        final gap = sunrise
            ? 34.0
            : fitContent
                ? 20.0
                : 38.0;
        final contents = Padding(
          padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: sunrise
                  ? 36
                  : fitContent
                      ? 40
                      : 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title,
                  style: AppTypography.uiTitle, textAlign: TextAlign.center),
              Text(subtitle,
                  style: AppTypography.uiBody.copyWith(fontSize: 14),
                  textAlign: TextAlign.center),
              SizedBox(height: gap),
              child,
              SizedBox(height: gap),
              Text(
                  seconds > 0 || sunrise
                      ? '${seconds}s'
                      : 'Awaiting next phase…',
                  textAlign: TextAlign.center,
                  style: AppTypography.uiTitle.copyWith(
                      fontSize: sunrise || seconds > 0 ? 42 : 18,
                      color: color)),
              if (footer != null)
                Padding(
                    padding: EdgeInsets.only(top: nightAction ? 20 : 24),
                    child: footer),
            ],
          ),
        );
        Widget surface(Widget body) => AppSurface(
              radius: 20,
              gradient: AppGradients.phasePanel,
              borderGradient: LinearGradient(colors: [color, color]),
              child: body,
            );

        // Keep the frame as wide as other popups, even when content scales.
        final dialogWidth =
            (MediaQuery.sizeOf(context).width - 2 * AppDialog.horizontalInset)
                .clamp(0.0, AppDialog.maxWidth)
                .toDouble();
        final width = math.min(bounds.maxWidth, dialogWidth);
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            child: surface(fitContent
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: width,
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: sunrise ? 460 : 573),
                        child: contents,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: bounds.maxHeight),
                      child: contents,
                    ),
                  )),
          ),
        );
      });
}
