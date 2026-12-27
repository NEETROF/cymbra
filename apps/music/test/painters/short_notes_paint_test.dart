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
import 'package:music/painters/beam_groups.dart';
import 'package:music/painters/excerpt_painter.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/smufl.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/fast_notes_document.dart';
import '../support/test_fonts.dart';

const _size = Size(1500, 420);

/// Keeps the horizontal bars drawn, whichever way a view draws them.
class _BarCanvas extends Fake implements Canvas {
  final List<Rect> bars = [];

  @override
  void drawLine(Offset a, Offset b, Paint paint) {
    if (a.dy == b.dy) {
      bars.add(
        Rect.fromLTRB(
          a.dx,
          a.dy - paint.strokeWidth / 2,
          b.dx,
          a.dy + paint.strokeWidth / 2,
        ),
      );
    }
  }

  @override
  void drawRect(Rect rect, Paint paint) => bars.add(rect);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final _document = fastNotesDocument();
final _playback = notationToTimedNotes(_document);

StaffPainter _staff({StaffHitIndex? hits}) => StaffPainter(
  notes: _playback.notes,
  tieContinuations: _playback.tieContinuations,
  elapsedMs: 0,
  activeNotes: const {},
  bpm: 60,
  songEndMs: 8000,
  measureStartMs: const [0, 4000],
  lookAheadMs: 8400,
  timeOriginFraction: .06,
  showPlayhead: false,
  palette: NotationPalette.paper,
  hitIndex: hits,
);

PartitionPainter _page({StaffHitIndex? hits}) => PartitionPainter(
  document: _document,
  systems: [
    System(measures: Uint32List.fromList([0, 1]), staves: 2),
  ],
  palette: NotationPalette.paper,
  hitIndex: hits,
);

ExcerptPainter _excerpt() => ExcerptPainter(
  score: ReplayScore(
    notes: _playback.notes,
    bpm: 60,
    songEndMs: 8000,
    keyFifths: 0,
    beats: 4,
    beatType: 4,
    measureStartMs: const [0, 4000],
  ),
  slots: const [0, 1],
  tokens: CymbraTokens.light,
);

void main() {
  setUpAll(loadBravura);

  final views = <String, CustomPainter Function()>{
    'staff': _staff,
    'page': _page,
    'excerpt': _excerpt,
  };

  for (final MapEntry(key: name, value: build) in views.entries) {
    testWidgets('$name: short notes', tags: 'golden', (tester) async {
      tester.view
        ..physicalSize = _size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ColoredBox(
          color: const Color(0xFFFBF7EE),
          child: CustomPaint(size: _size, painter: build()),
        ),
      );
      await expectLater(
        find.byType(ColoredBox),
        matchesGoldenFile('goldens/short_notes_$name.png'),
      );
    });

    test('$name: every beam of a run, and the stub of a dotted rhythm', () {
      final canvas = _BarCanvas();
      build().paint(canvas, _size);
      // Bars as thick as a beam, grouped by what they span.
      final beams = canvas.bars
          .where((b) => b.height > 2 && b.width > 1 && b.width < 1200)
          .toList();
      int sameSpan(Rect beam) => beams
          .where(
            (b) =>
                (b.left - beam.left).abs() < .5 &&
                (b.right - beam.right).abs() < .5,
          )
          .length;
      final run = beams.reduce((a, b) => a.width > b.width ? a : b);
      expect(sameSpan(run), 3, reason: 'thirty-seconds');
      expect(beams.map(sameSpan), contains(4), reason: 'sixty-fourths');

      // Each dotted eighth and its sixteenth: a full beam and a stub under it.
      final pairs = beams.where((b) => sameSpan(b) == 1 && b.width > 30);
      var stubs = 0;
      for (final pair in pairs) {
        stubs += beams
            .where(
              (b) =>
                  b != pair &&
                  b.width < pair.width / 2 &&
                  b.left >= pair.left - 1 &&
                  b.right <= pair.right + 1 &&
                  ((b.left - pair.left).abs() < 1.5) !=
                      ((b.right - pair.right).abs() < 1.5),
            )
            .length;
      }
      expect(stubs, greaterThanOrEqualTo(2));
    });
  }

  test('a press on the inner beam is a press on the beam', () {
    for (final hits in [StaffHitIndex(), StaffHitIndex()].indexed) {
      final (i, index) = hits;
      (i == 0 ? _staff(hits: index) : _page(hits: index)).paint(
        Canvas(ui.PictureRecorder()),
        _size,
      );
      final heights = [
        for (final e in index.entries)
          if (e.descriptor.kind == SymbolKind.beam) e.region.height,
      ];
      final widest = heights.reduce((a, b) => a > b ? a : b);
      final thinnest = heights.reduce((a, b) => a < b ? a : b);
      // From two beams to four.
      expect(widest - thinnest, greaterThan(Smufl.beamThickness * 2));
      expect(
        widest / thinnest,
        closeTo((1.2 + beamDepth(4)) / (1.2 + beamDepth(2)), .05),
      );
    }
  });
}
