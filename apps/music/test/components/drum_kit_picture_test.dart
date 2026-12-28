// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/drum_kit_picture.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

void main() {
  const room = Size(400, 600);

  /// The picture of the kit at [size], standing on the bottom of a fixed room.
  Future<Uint8List> kit(
    WidgetTester tester,
    Size size,
    CymbraMetrics metrics,
  ) async {
    tester.view
      ..physicalSize = room
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: redesignThemeData(Brightness.dark, metrics),
        home: RepaintBoundary(
          key: key,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox.fromSize(
              size: size,
              child: const BigDrumKitPicture(),
            ),
          ),
        ),
      ),
    );
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await box.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  // The tallest drawn picture of each format, then what the home gives it on
  // other screens and with larger texts.
  for (final (metrics, drawn, others) in [
    (
      CymbraMetrics.phone,
      const Size(278, 109),
      const [
        Size(278, 176),
        Size(222.8, 95),
        Size(222.8, 138.7),
        Size(252, 179),
      ],
    ),
    (
      CymbraMetrics.large,
      const Size(368, 170),
      const [Size(304, 141.1), Size(312, 536), Size(224, 298)],
    ),
  ]) {
    for (final size in others) {
      testWidgets('the big kit keeps its shape in $size', (tester) async {
        final fit = size.width / drawn.width;
        final expected = await kit(
          tester,
          Size(size.width, drawn.height * fit),
          metrics,
        );
        final actual = await kit(tester, size, metrics);
        expect(expected.any((byte) => byte != 0), isTrue);
        var different = 0;
        for (var i = 0; i < expected.length; i++) {
          if ((expected[i] - actual[i]).abs() > 8) different++;
        }
        // One or two edges may round differently.
        expect(different, lessThan(10));
      });
    }
  }
}
