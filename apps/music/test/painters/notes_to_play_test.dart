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
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

/// Top and bottom of each run of rows where [painter] uses [color], read on its
/// pixels.
Future<List<(int, int)>> _inColor(CustomPainter painter, Color color) async {
  const width = 800;
  const height = 420;
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), const Size(800, 420));
  final image = await recorder.endRecording().toImage(width, height);
  final bytes = (await image.toByteData())!;
  final wanted = color.toARGB32();
  bool near(int offset, int shift) =>
      (bytes.getUint8(offset) - ((wanted >> shift) & 0xFF)).abs() < 24;
  final runs = <(int, int)>[];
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
    if (runs.isNotEmpty && y - runs.last.$2 <= 3) {
      runs.last = (runs.last.$1, y);
    } else {
      runs.add((y, y));
    }
  }
  return runs;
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
            noteEvent(
              pitch: pitch,
              isChord: i > 0,
              staff: 2,
              voice: 5,
              durationDivisions: 16,
            ),
          noteEvent(pitch: p('A', 5), positionDivisions: 4),
        ],
      ),
    ],
  );
}

void main() {
  setUpAll(loadBravura);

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
    test('$name: the notes to play now have their colour until held', () async {
      Future<int> tall([Set<int> held = const {}, double ms = 100]) async => [
        for (final (top, bottom) in await _inColor(
          view(ms, held),
          palette.playing,
        ))
          bottom - top + 1,
      ].fold<int>(0, (a, b) => a + b);

      // Both hands, and nothing round their heads.
      final both = await tall();
      expect(both, greaterThan(0));
      expect(await _inColor(view(100, const {}), palette.accent), isEmpty);
      // Each hand is less than the two together, and a held note leaves.
      final right = await tall({60, 62});
      final left = await tall({72, 76, 79});
      expect(right, inExclusiveRange(0, both));
      expect(left, inExclusiveRange(0, both));
      expect(await tall({60, 62, 76}), lessThan(right));
      expect(await tall({60, 62, 72, 76, 79}), 0);
    });

    test('$name: a long note keeps it when another one comes', () async {
      final later = playback.notes.last.startMs + 50.0;
      Future<bool> coloured(Set<int> held) async =>
          (await _inColor(view(later, held), palette.playing)).isNotEmpty;
      // The bass lasts four beats, the A comes meanwhile.
      expect(await coloured({81}), isTrue);
      expect(await coloured({81, 60, 62}), isFalse);
    });
  }
}
