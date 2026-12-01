// Created by Hamza Ali on 2026-11-27.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/core/widgets/design/app_icon.dart';

void main() {
  testWidgets('Every catalog glyph loads and renders a bundled image',
      (tester) async {
    // Decode the catalog directly so a missing or broken asset fails the test.
    await tester.runAsync(() async {
      for (final glyph in AppGlyph.values) {
        final bytes =
            await rootBundle.load('assets/icons/${glyph.assetName}.png');
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0));
        expect(frame.image.height, greaterThan(0));
        frame.image.dispose();
        codec.dispose();
      }
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Wrap(
          children: [
            for (final glyph in AppGlyph.values) AppIcon(glyph),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsNWidgets(AppGlyph.values.length));
    expect(tester.takeException(), isNull);
  });
}
