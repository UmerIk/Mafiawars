// Created by Hamza Ali on 2026-11-27.
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// The catalog points to shapes extracted from the Mafia Wars Figma design.
enum AppGlyph {
  back('arrow-left-fill'),
  search('search-2-sharp'),
  chat('bot-message-fill'),
  globe('globe'),
  ghost('ghost-fill'),
  microphone('mic-fill'),
  microphoneOff('mic-off-fill'),
  speaker('volume-fill'),
  speakerOff('volume-off-fill'),
  user('user-fill'),
  visibilityOff('eye-off-fill'),
  visibility('eye-fill'),
  addUser('user-plus-fill'),
  logout('log-out-fill'),
  refresh('refresh-cw-sparkles-fill'),
  invite('mail-plus-fill'),
  confirm('circle-check-fill'),
  next('circle-arrow-right-fill'),
  remove('circle-minus-sharp'),
  star('circle-star-sharp-fill'),
  send('send-horizontal-sharp-fill'),
  lock('lock-fill'),
  users('users-fill'),
  google('google', preserveColor: true),
  apple('apple', preserveColor: true),
  compose('message-pen-fill'),
  edit('pen-fill'),
  copy('copy'),
  agent('hat-glasses-fill'),
  settings('settings-fill');

  const AppGlyph(this.assetName, {this.preserveColor = false});

  final String assetName;
  final bool preserveColor;

  String get assetPath => 'assets/icons/$assetName.png';
}

/// Paints a Figma glyph with the surrounding control's size and color.
class AppIcon extends StatelessWidget {
  const AppIcon(this.glyph, {super.key, this.size, this.color});

  final AppGlyph? glyph;
  final double? size;
  final Color? color;

  /// Tints even brand artwork and custom children in disabled controls.
  static Widget inButton(Widget child, {required bool enabled}) => enabled
      ? child
      : ColorFiltered(
          colorFilter: const ColorFilter.mode(
            AppColors.figmaDisabledFg,
            BlendMode.srcIn,
          ),
          child: child,
        );

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final extent = size ?? theme.size ?? 24;
    final icon = glyph;
    if (icon == null) return SizedBox.square(dimension: extent);

    final path = icon.assetPath;
    final tint = color ?? theme.color ?? Colors.white;

    // Icons decorate the labels on their parent controls.
    return Image.asset(
      path,
      width: extent,
      height: extent,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      matchTextDirection: icon == AppGlyph.back,
      color: icon.preserveColor ? null : tint,
      colorBlendMode: BlendMode.srcIn,
      errorBuilder: (context, error, stackTrace) {
        developer.log(
          'Could not load Figma icon $path',
          name: 'AppIcon',
          error: error,
          stackTrace: stackTrace,
        );
        return SizedBox.square(dimension: extent);
      },
    );
  }
}
