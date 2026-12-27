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

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/notation/opening_notes.dart';
import 'package:music/painters/opening_notes_painter.dart';

const OpeningNotesColors _colors = (
  staff: Color(0xFF101010),
  barline: Color(0xFF202020),
  ink: Color(0xFF303030),
  stem: Color(0xFF404040),
  rightHand: Color(0xFF0000FF),
  leftHand: Color(0xFFFF0000),
);

OpeningNotesPainter _painter(OpeningNotes opening, {double space = 10}) =>
    OpeningNotesPainter(opening: opening, space: space, colors: _colors);

/// The colours found on the picture of [text].
Future<Set<int>> _coloursOf(WidgetTester tester, OpeningNotes opening) async {
  final colours = <int>{};
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    _painter(opening).paint(Canvas(recorder), const Size(348, 178));
    final image = await recorder.endRecording().toImage(348, 178);
    final data = (await image.toByteData())!;
    for (var i = 0; i < data.lengthInBytes; i += 4) {
      if (data.getUint8(i + 3) == 255) colours.add(data.getUint32(i) >> 8);
    }
    image.dispose();
  });
  return colours;
}

void main() {
  const blue = 0x0000FF;
  const red = 0xFF0000;

  for (final (what, text, right, left) in const [
    (
      'a melody',
      '1 G2 2 3/4 r/4 F5/4 A5/4 | G5/8 C#6/8. C6/16 C4/2',
      true,
      false,
    ),
    (
      'every rest',
      '1 G2 0 4/4 C5/4 r/0 r/1 r/2. r/4 r/8 r/16 r/32 r/64 r/128 | R',
      true,
      false,
    ),
    (
      'long notes and signs',
      '1 C3 -3 4/4 Bb4/0 | Cn4/1 | D##4/2 Ebb4/2',
      true,
      false,
    ),
    (
      'flags and tuplets',
      '1 G2 0 4/4 C4/32 r/8 C5/16 r/8 C6/8 r/8 C5/4~3:2 D5/4~3:2 E5/4~3:2',
      true,
      false,
    ),
    ('a left hand', '1 F4 0 4/4 C3/8 D3/16 E3/16 G3/2', false, true),
    ('drums', '1 P 0 12/8 A5x/4 G5o/8 C5+G5x/4. & F4/4. F4/8 F4/8', true, true),
  ]) {
    testWidgets('draws $what in the colour of its hands', (tester) async {
      final colours = await _coloursOf(tester, OpeningNotes.tryParse(text)!);
      expect(colours.contains(blue), right);
      expect(colours.contains(red), left);
    });
  }

  testWidgets('draws no note on a plain staff', (tester) async {
    for (final drums in [true, false]) {
      final colours = await _coloursOf(
        tester,
        OpeningNotes.plain(drums: drums, timeSignature: '4/4'),
      );
      expect(colours, contains(0x202020), reason: 'the final bar line');
      expect(colours, isNot(contains(blue)));
      expect(colours, isNot(contains(red)));
    }
  });

  test('repaints for another piece, size or theme only', () {
    final opening = OpeningNotes.tryParse('1 G2 0 4/4 C5/4')!;
    final painter = _painter(opening);
    expect(painter.shouldRepaint(_painter(opening)), isFalse);
    expect(painter.shouldRepaint(_painter(opening, space: 5)), isTrue);
    expect(
      painter.shouldRepaint(_painter(OpeningNotes.plain(drums: false))),
      isTrue,
    );
    painter.paint(Canvas(ui.PictureRecorder()), Size.zero);
  });
}
