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
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/label_cache.dart';
import 'package:music/painters/piano_keyboard_painter.dart';
import 'package:music/painters/piano_layout.dart';
import 'package:music/painters/synthesia_painter.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/play_palette.dart';

const _layout = PianoLayout(width: 1440, lowPitch: 36, highPitch: 84);
const _notes = [
  TimedNote(pitch: 60, startMs: 0, durationMs: 400),
  TimedNote(pitch: 73, startMs: 0, durationMs: 400, staff: 2),
  TimedNote(pitch: 64, startMs: 500, durationMs: 900, sustainFromMs: 900),
  TimedNote(pitch: 67, startMs: 1500, durationMs: 400),
];

/// Paints on a real canvas and reads the pixels asked for.
Future<List<Color>> _pixels(
  WidgetTester tester,
  CustomPainter painter,
  List<Offset> points, {
  Size size = const Size(1440, 600),
}) async {
  final key = GlobalKey();
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: CustomPaint(painter: painter, size: size),
    ),
  );
  return (await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = (await image.toByteData())!;
    return [
      for (final p in points)
        () {
          final i = (p.dy.toInt() * image.width + p.dx.toInt()) * 4;
          return Color.fromARGB(
            bytes.getUint8(i + 3),
            bytes.getUint8(i),
            bytes.getUint8(i + 1),
            bytes.getUint8(i + 2),
          );
        }(),
    ];
  }))!;
}

void main() {
  final dark = PlayPalette.fromTokens(CymbraTokens.dark);
  final light = PlayPalette.fromTokens(CymbraTokens.light);

  SynthesiaPainter cascade(
    PlayPalette palette, {
    bool compact = false,
    Set<int> pressed = const {},
  }) => SynthesiaPainter(
    palette: palette,
    layout: _layout,
    notes: _notes,
    elapsedMs: 100,
    activeNotes: pressed,
    compact: compact,
    nameOf: (note) => note.pitch == 73 ? 'Do♯' : 'Do',
  );

  testWidgets('each hand keeps its colour, and the lanes follow the theme', (
    tester,
  ) async {
    final later = Offset(_layout.centerX(67), 300);
    final empty = Offset(_layout.centerX(41), 300);
    for (final palette in [dark, light]) {
      final [note, background] = await _pixels(tester, cascade(palette), [
        later,
        empty,
      ]);
      expect(note, palette.rightHand);
      expect(background, palette.background);
    }
  });

  testWidgets('the note to play is brighter in the dark, outlined in the '
      'light', (tester) async {
    final middle = Offset(_layout.centerX(60) - 10, 570);
    final [bright] = await _pixels(tester, cascade(dark), [middle]);
    expect(bright, isNot(dark.rightHand));
    expect(bright.computeLuminance(), greaterThan(.4));

    final edge = Offset(
      _layout.centerX(60) - _layout.whiteWidth * .47 + 1,
      570,
    );
    final [fill, outline] = await _pixels(tester, cascade(light), [
      middle,
      edge,
    ]);
    expect(fill, light.rightHand);
    expect(outline, light.playingOutline);
  });

  testWidgets('a key held that is not asked is the same pink in both themes, '
      'the key to press beside it keeps the colour of its hand', (
    tester,
  ) async {
    for (final palette in [dark, light]) {
      final [held, asked] = await _pixels(
        tester,
        PianoKeyboardPainter(
          palette: palette,
          layout: _layout,
          activeNotes: const {60},
          requiredNotes: const {62},
          crafted: true,
        ),
        [Offset(_layout.centerX(60), 480), Offset(_layout.centerX(62), 480)],
      );
      expect(held, const Color(0xFFFF5FA2));
      expect(asked, palette.rightHand);
    }
  });

  testWidgets('a note played right turns to the colour of right notes', (
    tester,
  ) async {
    final [fill] = await _pixels(
      tester,
      cascade(dark, compact: true, pressed: {60}),
      [Offset(_layout.centerX(60) - 10, 570)],
    );
    expect(fill, dark.correct);
  });

  testWidgets('the keys the piece does not use are set back', (tester) async {
    final keyboard = PianoKeyboardPainter(
      palette: dark,
      layout: _layout,
      activeNotes: const {},
      crafted: true,
      usedRange: (48, 72),
      noteLabels: const {60: 'Do', 61: 'Do♯'},
      labelFontFamily: 'Ahem',
    );
    const size = Size(1440, 168);
    final [far, near, felt] = await _pixels(tester, keyboard, [
      Offset(_layout.centerX(41), 130),
      Offset(_layout.centerX(65), 130),
      const Offset(700, 3),
    ], size: size);
    expect(far, dark.farKey);
    expect(near, dark.whiteKey);
    expect(felt, dark.felt);
  });

  test('repaints when what it shows changes', () {
    expect(cascade(dark).shouldRepaint(cascade(light)), isTrue);
    expect(cascade(dark, compact: true).shouldRepaint(cascade(dark)), isTrue);
  });

  test('a name is laid out once, with a sharp the text font has', () {
    const style = TextStyle(fontFamily: 'Ahem');
    final first = cachedLabel('Fa♯', style, 12, dark.accent);
    expect(cachedLabel('Fa♯', style, 12, dark.accent), same(first));
    expect(first.text!.toPlainText(), 'Fa#');
    for (var i = 0; i < 1600; i++) {
      cachedLabel('$i', style, 12, dark.accent);
    }
    expect(cachedLabel('Fa♯', style, 12, dark.accent), isNot(same(first)));
  });
}
