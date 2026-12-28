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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/awaited_outline.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart' show TimedNote;
import 'package:music/theme/cymbra_tokens.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _sp = 10.0;

StruckHead _head(
  double x,
  double y, {
  bool altered = false,
  bool held = false,
}) => (centre: Offset(x, y), altered: altered, held: held);

/// Top and bottom of each outline [painter] draws, read on its pixels.
Future<List<(int, int)>> _outlines(CustomPainter painter, Color accent) async {
  const width = 800;
  const height = 420;
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(800, 420));
  final image = await recorder.endRecording().toImage(width, height);
  final bytes = (await image.toByteData())!;
  final wanted = accent.toARGB32();
  bool near(int offset, int shift) =>
      (bytes.getUint8(offset) - ((wanted >> shift) & 0xFF)).abs() < 24;
  final outlines = <(int, int)>[];
  for (var y = 0; y < height; y++) {
    var found = false;
    for (var x = 0; x < width && !found; x++) {
      final o = (y * width + x) * 4;
      found =
          bytes.getUint8(o + 3) > 230 &&
          near(o, 16) &&
          near(o + 1, 8) &&
          near(o + 2, 0);
    }
    if (!found) continue;
    if (outlines.isNotEmpty && y - outlines.last.$2 <= 3) {
      outlines.last = (outlines.last.$1, y);
    } else {
      outlines.add((y, y));
    }
  }
  return outlines;
}

/// One bar: the right hand strikes C5, E5 and G5, the left one C4 and D4.
ScoreDocument _document() {
  const time = TimeSignature(beats: 4, beatType: 4);
  Pitch p(String step, int octave) =>
      Pitch(step: step, octave: octave, alter: 0);
  return ScoreDocument(
    tempoMap: const [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Chords', composer: 'Tester'),
    staves: 2,
    attributes: const Attributes(
      divisions: 4,
      clefs: [
        Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
        Clef(staff: 2, sign: ClefSign.g, line: 2, positionDivisions: 0),
      ],
      keyFifths: 0,
      time: time,
    ),
    measures: [
      NotationMeasure(
        repeats: noRepeats,
        index: 0,
        clefs: const [],
        keyFifths: 0,
        time: time,
        minWidth: 200,
        columns: const [],
        directions: const [],
        notes: [
          for (final (i, pitch) in [p('C', 5), p('E', 5), p('G', 5)].indexed)
            noteEvent(pitch: pitch, isChord: i > 0),
          for (final (i, pitch) in [p('C', 4), p('D', 4)].indexed)
            noteEvent(pitch: pitch, isChord: i > 0, staff: 2, voice: 5),
          noteEvent(pitch: p('A', 5), positionDivisions: 4),
        ],
      ),
    ],
  );
}

void main() {
  setUpAll(loadBravura);

  group('outline of a hand', () {
    test('one note', () {
      final o = awaitedOutline([_head(50, 80)], _sp)!;
      expect(o.outerRect, const Rect.fromLTRB(34, 65.5, 66, 94.5));
      expect(o.tlRadiusX, 14.5);
    });

    test('a chord has a single one, from its highest to its lowest head', () {
      final o = awaitedOutline([
        _head(50, 80),
        _head(50, 60),
        _head(50, 70),
      ], _sp)!;
      expect(o.outerRect, const Rect.fromLTRB(34, 45.5, 66, 94.5));
    });

    test('heads on both sides of the stem keep the same room', () {
      final o = awaitedOutline([_head(50, 80), _head(62, 75)], _sp)!;
      expect(o.left, 34);
      expect(o.right, 78);
    });

    test('it passes between the heads and their accidentals', () {
      // The accidental ends 1.09 space left of the middle of the head.
      final alone = awaitedOutline([_head(50, 80, altered: true)], _sp)!;
      expect(alone.left, closeTo(50 - 10.85, 1e-9));
      expect(alone.right, 66);
      expect(alone.tlRadiusX, lessThanOrEqualTo(alone.width / 2));
      // Whichever head of the chord has it, held or not.
      final chord = awaitedOutline([
        _head(50, 80),
        _head(50, 70, altered: true, held: true),
        _head(50, 60),
      ], _sp)!;
      expect(chord.left, closeTo(50 - 10.85, 1e-9));
    });

    test('it tightens round what is left, then goes away', () {
      final top = awaitedOutline([
        _head(50, 80, held: true),
        _head(50, 70),
        _head(50, 60),
      ], _sp)!;
      expect((top.top, top.bottom), (45.5, 84.5));
      // Still one outline when the held note is between the others.
      final around = awaitedOutline([
        _head(50, 80),
        _head(50, 70, held: true),
        _head(50, 60),
      ], _sp)!;
      expect((around.top, around.bottom), (45.5, 94.5));
      expect(awaitedOutline([_head(50, 80, held: true)], _sp), isNull);
      expect(awaitedOutline(const [], _sp), isNull);
    });

    test('its line follows the staff down to one pixel', () {
      expect(awaitedStroke(16), 3);
      expect(awaitedStroke(4), 1);
    });
  });

  final palette = NotationPalette.drawn(
    NotationTheme.paper,
    CymbraTokens.light,
  );
  final playback = notationToTimedNotes(_document());
  final views = <String, CustomPainter Function(double, Set<int>)>{
    'staff': (ms, held) => StaffPainter(
      notes: playback.notes,
      elapsedMs: ms,
      activeNotes: held,
      bpm: playback.bpm,
      songEndMs: playback.songEndMs,
      measureStartMs: playback.measureStartMs,
      palette: palette,
    ),
    'page': (ms, held) => PartitionPainter(
      document: _document(),
      systems: [
        System(measures: Uint32List.fromList([0]), staves: 2),
      ],
      elapsedMs: ms,
      measureStartMs: playback.measureStartMs,
      songEndMs: playback.songEndMs,
      activeNotes: held,
      palette: palette,
    ),
  };
  for (final MapEntry(key: name, value: view) in views.entries) {
    test('$name: one outline for each hand', () async {
      Future<List<(int, int)>> outlines([Set<int> held = const {}]) =>
          _outlines(view(100, held), palette.accent);
      int tall((int, int) o) => o.$2 - o.$1;

      final both = await outlines();
      expect(both, hasLength(2));
      final [right, left] = both;
      // Two spaces from C5 to G5, half a space from C4 to D4.
      final space = (tall(right) - tall(left)) / 1.5;
      expect(tall(left), closeTo(3.4 * space, 3));

      // C5 held: the outline ends one space higher, at E5.
      final tightened = await outlines({72});
      expect(tightened.first.$1, closeTo(right.$1, 1));
      expect(tightened.first.$2, closeTo(right.$2 - space, 2));
      // E5 held, between the two others.
      expect(await outlines({76}), both);
      // The left hand holds its notes, then both do.
      expect(await outlines({60, 62}), [right]);
      expect(await outlines({60, 62, 72, 76, 79}), isEmpty);
    });
  }

  test('the outline of the farthest notes stays on the sheet', () async {
    TimedNote note(int pitch, int diatonic, int staff) => TimedNote(
      pitch: pitch,
      diatonic: diatonic,
      staff: staff,
      startMs: 0,
      durationMs: 1000,
      noteType: 'quarter',
    );
    final painter = StaffPainter(
      // C7 and C2, both written in treble.
      notes: [note(96, 49, 1), note(36, 14, 2)],
      elapsedMs: 100,
      activeNotes: const {},
      bpm: 60,
      songEndMs: 4000,
      measureStartMs: const [0],
      palette: palette,
    );
    final [high, low] = await _outlines(painter, palette.accent);
    expect(high.$1, greaterThan(0));
    expect(low.$2, lessThan(419));
    expect(high.$2 - high.$1, closeTo(low.$2 - low.$1, 2));
  });
}
