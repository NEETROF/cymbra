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
import 'package:music/painters/drum_staff.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart' show System;
import 'package:music/state/drum_beams.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/widgets/player_page.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _drums = DrumStaff(
  names: [
    (label: 'Crash', diatonic: 40, foot: false),
    (label: 'Hi-hat', diatonic: 39, foot: false),
    (label: 'Snare', diatonic: 35, foot: false),
    (label: 'Kick', diatonic: 31, foot: true),
  ],
  and: '&',
  beatMs: 600,
);

/// Counts the pixels of [color] drawn by [painter].
Future<int> _countOf(CustomPainter painter, Color color, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint32List();
  image.dispose();
  final wanted = Uint8List.fromList([
    (color.r * 255).round(),
    (color.g * 255).round(),
    (color.b * 255).round(),
    255,
  ]).buffer.asUint32List().single;
  return data.where((p) => p == wanted).length;
}

void main() {
  setUpAll(loadBravura);

  final palette = NotationPalette.drawn(
    NotationTheme.paper,
    CymbraTokens.light,
  );
  final document = withDrumBeams(sampleOpenGrooveDocument());
  final played = notationToTimedNotes(document);

  test('names too close to each other move apart around their middle', () {
    expect(DrumStaff.spread([10, 60], 20), [10, 60]);
    expect(DrumStaff.spread([10, 14, 60], 20), [2, 22, 60]);
    // A crowd that reaches the next name takes it in.
    expect(DrumStaff.spread([10, 14, 24], 20), [-4, 16, 36]);
  });

  test('two measures a line, unless one of them needs the whole line', () {
    System line(List<int> measures) =>
        System(measures: Uint32List.fromList(measures), staves: 1);
    List<List<int>> lines(List<System> systems) => [
      for (final s in pairedSystems(systems)) s.measures.toList(),
    ];
    expect(
      lines([
        line([0, 1, 2]),
        line([3, 4]),
      ]),
      [
        [0, 1],
        [2, 3],
        [4],
      ],
    );
    expect(
      lines([
        line([0]),
        line([1, 2]),
      ]),
      [
        [0],
        [1, 2],
      ],
    );
  });

  for (final (name, size) in [
    ('desktop', const Size(1408, 540)),
    ('phone', const Size(832, 242)),
  ]) {
    test('the staff shows the names and the count on a $name', () async {
      StaffPainter staff(DrumStaff? drums) => StaffPainter(
        notes: played.notes,
        rests: played.rests,
        elapsedMs: 600,
        activeNotes: const {},
        bpm: 100,
        songEndMs: played.songEndMs,
        measureStartMs: played.measureStartMs,
        measureTimes: played.measureTimes,
        lookAheadMs: 3300,
        palette: palette,
        drums: drums,
      );
      // The names of the hands and the current beat add ink of their colour.
      final plain = staff(null), drawn = staff(_drums);
      for (final color in [palette.handRight, palette.accent]) {
        expect(
          await _countOf(drawn, color, size),
          greaterThan(await _countOf(plain, color, size)),
        );
      }
      expect(drawn.shouldRepaint(plain), isTrue);
    });
  }

  test('the page keeps its first line clear of the names', () {
    PartitionPainter page(DrumStaff? drums, List<MeasureHit> hits) =>
        PartitionPainter(
          document: document,
          systems: [
            for (var i = 0; i < 2; i++)
              System(measures: Uint32List.fromList([i]), staves: 1),
          ],
          elapsedMs: 600,
          measureStartMs: played.measureStartMs,
          songEndMs: played.songEndMs,
          palette: palette,
          hitRects: hits,
          drums: drums,
        );
    final named = <MeasureHit>[], bare = <MeasureHit>[];
    const size = Size(1300, 600);
    final canvas = Canvas(ui.PictureRecorder());
    page(_drums, named).paint(canvas, size);
    page(null, bare).paint(canvas, size);
    // What is touched is where it is drawn: only the first line moves.
    expect(named.first.rect.left, greaterThan(bare.first.rect.left + 40));
    expect(named.first.rect.right, bare.first.rect.right);
    expect(named.last.rect.left, bare.last.rect.left);
  });
}
