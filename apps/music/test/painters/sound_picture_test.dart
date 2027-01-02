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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/kit_stage_painter.dart';
import 'package:music/painters/sound_picture_painter.dart';
import 'package:music/state/piano_catalog.dart';

void main() {
  test('a model is known by its key, within its own instrument', () {
    for (final model in SoundModel.values) {
      final found = SoundModel.fromKey(model.key, model.family);
      // The server never names the picture of a sound the player added.
      expect(found, model.isAdded ? isNull : model);
    }
    expect(SoundModel.fromKey('jazz', SoundFamily.keyboard), isNull);
    expect(SoundModel.fromKey('theremin', SoundFamily.keyboard), isNull);
    expect(SoundModel.fromKey(null, SoundFamily.percussion), isNull);
  });

  test('each point of the keyboard is the key one sees there', () {
    const row = KeyRow(width: 700, top: 20, height: 100, octaves: 1);
    expect(row.semitoneAt(const Offset(10, 100)), 0);
    expect(row.semitoneAt(const Offset(100, 30)), 1);
    expect(row.semitoneAt(const Offset(100 + 5, 110)), 2);
    // No sharp between E and F.
    expect(row.semitoneAt(const Offset(295, 30)), 4);
    expect(row.semitoneAt(const Offset(305, 30)), 5);
    expect(row.semitoneAt(const Offset(690, 100)), 11);
    expect(row.semitoneAt(const Offset(10, 5)), isNull);
    expect(row.semitoneAt(const Offset(-1, 50)), isNull);
  });

  test(
    'each piece of the kit is found under the finger, the snare in front',
    () {
      const layout = KitStageLayout(size: Size(790, 216), scale: .92, hit: 10);
      for (final piece in StagePiece.values) {
        final area = layout.touchOf(piece);
        expect(area.shortestSide, greaterThanOrEqualTo(44), reason: piece.name);
        expect(layout.pieceAt(area.center), piece, reason: piece.name);
      }
      expect(layout.pieceAt(const Offset(395, 2)), isNull);
    },
  );

  testWidgets('every picture paints, wide and tall', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            for (final model in SoundModel.values)
              for (final size in const [Size(200, 90), Size(90, 200)])
                CustomPaint(size: size, painter: soundPicturePainter(model)),
            CustomPaint(
              size: const Size(400, 200),
              painter: KitStagePainter(
                layout: const KitStageLayout(
                  size: Size(400, 200),
                  scale: .5,
                  hit: 0,
                ),
                names: {for (final p in StagePiece.values) p: p.name},
                nameStyle: const TextStyle(fontSize: 12),
                sounding: StagePiece.values.toSet(),
              ),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test('the hint above a keyboard to touch stays readable', () {
    const hint = KitStagePainter.hintColor;
    for (final model in SoundModel.values) {
      final behind = KeyboardRecipe.of(model).playedBody;
      final contrast =
          (hint.computeLuminance() + .05) / (behind.computeLuminance() + .05);
      expect(contrast, greaterThanOrEqualTo(4.5), reason: model.name);
      expect(
        behind,
        isNot(KeyboardRecipe.of(model).naturals),
        reason: model.name,
      );
    }
  });

  testWidgets('every keyboard paints to be touched', (tester) async {
    await tester.pumpWidget(
      Column(
        children: [
          for (final model in SoundModel.values)
            if (model.family == SoundFamily.keyboard)
              CustomPaint(
                size: const Size(300, 30),
                painter: KeyboardPicturePainter(
                  KeyboardRecipe.of(model),
                  playable: true,
                ),
              ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test('a picture is painted again only when it changes', () {
    KeyboardPicturePainter keys(Set<int> pressed) => KeyboardPicturePainter(
      KeyboardRecipe.of(SoundModel.upright),
      pressed: pressed,
    );
    expect(keys({1}).shouldRepaint(keys({1})), isFalse);
    expect(keys({1}).shouldRepaint(keys({2})), isTrue);
    expect(
      const SoundKitPainter(
        SoundModel.jazzKit,
      ).shouldRepaint(const SoundKitPainter(SoundModel.rockKit)),
      isTrue,
    );
  });
}
