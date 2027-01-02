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
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart' show BeamState, System;
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/widgets/player_page.dart';

import '../support/notation_fakes.dart';

List<(int, bool)> _page(
  int current, {
  int rows = 3,
  int count = 8,
  int origin = 0,
}) => [
  for (final l in pageOf(
    current: current,
    rows: rows,
    count: count,
    origin: origin,
  ))
    (l.system, l.coming),
];

Future<List<int>> _pixels(void Function(Canvas) paint, Size size) async {
  final recorder = PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  return (await image.toByteData())!.buffer.asUint32List();
}

void main() {
  test('a played line gives its place to the one a page further', () {
    expect(_page(0), [(0, false), (1, false), (2, false)]);
    expect(_page(1), [(3, true), (1, false), (2, false)]);
    expect(_page(2), [(3, true), (4, true), (2, false)]);
    // The next page starts with the lines already there.
    expect(_page(3), [(3, false), (4, false), (5, false)]);
    // Nothing comes after the last line: the played ones stay.
    expect(_page(6), [(6, false), (7, false), (5, false)]);
    expect(_page(7), [(6, false), (7, false), (5, false)]);
    expect(_page(1, count: 2), [(0, false), (1, false)]);
  });

  test('a page can start with another line than the first', () {
    expect(_page(2, origin: 2), [(2, false), (3, false), (4, false)]);
    // The lines keep their places while the piece plays.
    expect(_page(3, origin: 2), [(5, true), (3, false), (4, false)]);
    expect(_page(5, origin: 2), [(5, false), (6, false), (7, false)]);
    // A piece of one page shows all its lines, once each.
    expect(_page(2, count: 3, origin: 2), [(2, false), (0, false), (1, false)]);
    expect(_page(0, count: 3, origin: 2), _page(2, count: 3, origin: 2));
  });

  test('the page shows three lines of two staves, and never one alone', () {
    double space(double height, {double scale = 1, bool two = true}) =>
        pageStaffSpace(
          height: height,
          strideInSpaces: two ? 26.5 : 14.5,
          twoStaves: two,
          scale: scale,
        );
    expect(764 ~/ (space(764) * 26.5), 3);
    expect(764 ~/ (space(764, two: false) * 14.5), greaterThanOrEqualTo(3));
    expect(400 ~/ (space(400, scale: 1.2) * 26.5), 2);
    expect(space(764, scale: 1.2), greaterThan(space(764)));
  });

  test('a finger past the edge of a line takes its nearest measure', () {
    const hits = <MeasureHit>[
      (measure: 0, rect: Rect.fromLTRB(100, 50, 200, 100)),
      (measure: 1, rect: Rect.fromLTRB(200, 50, 300, 100)),
      (measure: 2, rect: Rect.fromLTRB(100, 250, 300, 300)),
    ];
    expect(measureNearest(hits, const Offset(900, 120)), 1);
    expect(measureNearest(hits, const Offset(0, 260)), 2);
    expect(measureNearest(const [], Offset.zero), isNull);
    final handles = handlesOf(hits, (start: 1, end: 5));
    expect(handles.start, const Offset(200, 75));
    expect(handles.end, isNull);
  });

  test('the staff colours the note to play in both themes', () async {
    const size = Size(800, 320);
    for (final theme in NotationTheme.values) {
      final palette = NotationPalette.drawn(theme, CymbraTokens.light);
      Future<bool> coloured(void Function(Canvas) paint) async {
        final wanted = palette.playing.toARGB32();
        // toByteData gives ABGR words on a little-endian machine.
        final abgr =
            (wanted & 0xFF00FF00) |
            ((wanted & 0xFF) << 16) |
            ((wanted >> 16) & 0xFF);
        return (await _pixels(paint, size)).contains(abgr);
      }

      StaffPainter staff(Set<int> held) => StaffPainter(
        notes: [
          for (final (i, state) in const [
            BeamState.begin,
            BeamState.continue_,
            BeamState.end,
          ].indexed)
            TimedNote(
              pitch: 72,
              startMs: 1000 + i * 300,
              durationMs: 300,
              noteType: 'eighth',
              beams: [state],
              tuplet: 3,
            ),
        ],
        elapsedMs: 1100,
        activeNotes: held,
        bpm: 100,
        songEndMs: 4000,
        measureStartMs: const [0, 2000],
        palette: palette,
      );
      expect(await coloured((c) => staff({}).paint(c, size)), isTrue);
      expect(await coloured((c) => staff({72}).paint(c, size)), isFalse);
    }
  });

  test('the drawn page paints its lines, handles and band', () async {
    const size = Size(800, 700);
    final palette = NotationPalette.drawn(
      NotationTheme.paper,
      CymbraTokens.dark,
    );
    final document = sampleFourMeasureDocument();
    final systems = [
      for (var i = 0; i < 4; i++)
        System(measures: Uint32List.fromList([i]), staves: 2),
    ];
    PartitionPainter painter({List<PageLine>? page, bool handles = false}) =>
        PartitionPainter(
          document: document,
          systems: systems,
          elapsedMs: 100,
          measureStartMs: const [0, 1000, 2000, 3000],
          songEndMs: 4000,
          palette: palette,
          practiceRange: handles ? (start: 0, end: 1) : null,
          handles: handles,
          hitRects: [],
          page: page,
          nextLabel: 'Next',
        );
    const page = <PageLine>[
      (system: 3, top: 0, height: 340, coming: true),
      (system: 0, top: 340, height: 340, coming: false),
    ];
    final paged = painter(page: page);
    final pixels = await _pixels((c) => paged.paint(c, size), size);
    expect(pixels.toSet().length, greaterThan(5));
    expect([for (final h in paged.hitRects!) h.measure], [3, 0]);

    final whole = painter(handles: true);
    await _pixels((c) => whole.paint(c, size), size);
    expect(whole.hitRects!.first.measure, 0);
    expect(whole.shouldRepaint(paged), isTrue);
    expect(
      painter(page: page).shouldRepaint(painter(page: [...page])),
      isFalse,
    );
  });
}
