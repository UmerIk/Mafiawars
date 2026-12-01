// Created by Hamza Ali on 2026-11-27.
import 'package:flutter/material.dart';
// This preview is optional when analyzing with an older Flutter SDK.
// ignore: uri_does_not_exist
import 'package:flutter/widget_previews.dart';

import 'app_icon.dart';

// ignore: undefined_annotation
@Preview(name: 'Figma icon catalog', size: Size(380, 260))
Widget previewAppIcons() => Material(
      color: const Color(0xFF1E1E1E),
      child: Center(
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final glyph in AppGlyph.values)
              Tooltip(
                message: glyph.assetName,
                child: AppIcon(glyph, size: 32, color: Colors.white),
              ),
          ],
        ),
      ),
    );
