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
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/player_data.dart';

import '../support/inner_clef_document.dart';
import '../support/test_fonts.dart';

const double _w = 1000;

typedef _Clef = ({String sign, Rect rect});

/// What is engraved for [document]: its clefs, its left-hand heads with the
/// clef they are placed by, and its bar lines, each from left to right.
({
  List<_Clef> clefs,
  List<Rect> changes,
  List<_Clef> leftHeads,
  List<Rect> bars,
})
_engrave(
  ScoreDocument document, {
  bool oneBarPerSystem = false,
  Hand hand = Hand.both,
  double width = _w,
}) {
  final index = StaffHitIndex();
  final painter = PartitionPainter(
    document: document,
    systems: [
      if (oneBarPerSystem)
        for (var i = 0; i < 2; i++)
          System(measures: Uint32List.fromList([i]), staves: 2)
      else
        System(measures: Uint32List.fromList([0, 1]), staves: 2),
    ],
    selectedHands: hand,
    hitIndex: index,
  );
  painter.paint(
    Canvas(ui.PictureRecorder()),
    Size(width, painter.heightFor(width)),
  );
  final clefs = <_Clef>[], heads = <_Clef>[], bars = <Rect>[];
  final changes = <Rect>[];
  for (final e in index.entries) {
    switch (e.descriptor) {
      case ClefSymbol(:final sign, :final isChange):
        clefs.add((sign: sign, rect: e.region));
        if (isChange) changes.add(e.region);
      case NoteSymbol(:final clefSign, staff: 2):
        heads.add((sign: clefSign, rect: e.region));
      case BarLineSymbol():
        bars.add(e.region);
      default:
    }
  }
  return (clefs: clefs, changes: changes, leftHeads: heads, bars: bars);
}

void main() {
  setUpAll(loadBravura);

  test('notes before a change inside a bar keep the previous clef', () {
    final d = _engrave(innerClefDocument(firstBarClefs: [leftTreble(8)]));
    expect(
      [for (final h in d.leftHeads) h.sign],
      ['F', 'F', 'G', 'G', 'G', 'G', 'G', 'G'],
    );
    // C4 sits twelve positions lower on a treble staff than on a bass staff.
    final spaces =
        d.leftHeads[2].rect.center.dy - d.leftHeads[1].rect.center.dy;
    expect(spaces, greaterThan(0));
    expect(d.leftHeads[0].rect.center.dy, d.leftHeads[1].rect.center.dy);
    expect(d.leftHeads[2].rect.center.dy, d.leftHeads[7].rect.center.dy);

    // Header clefs, then the new one between beats 2 and 3.
    expect([for (final c in d.clefs) c.sign], ['G', 'F', 'G']);
    expect(d.clefs[2].rect.left, greaterThan(d.leftHeads[1].rect.center.dx));
    expect(d.clefs[2].rect.right, lessThan(d.leftHeads[2].rect.center.dx));
    expect(d.clefs[2].rect.top, d.clefs[1].rect.top);
  });

  test('several changes in one bar each apply from their position', () {
    final d = _engrave(
      innerClefDocument(firstBarClefs: [leftTreble(4), leftBass(12)]),
    );
    expect(
      [for (final h in d.leftHeads) h.sign],
      ['F', 'G', 'G', 'F', 'F', 'F', 'F', 'F'],
    );
    expect([for (final c in d.clefs) c.sign], ['G', 'F', 'G', 'F']);
  });

  test('a change after the last note is drawn before the bar line', () {
    final document = innerClefDocument(firstBarClefs: [leftTreble(16)]);
    final d = _engrave(document);
    expect(
      [for (final h in d.leftHeads) h.sign],
      ['F', 'F', 'F', 'F', 'G', 'G', 'G', 'G'],
    );
    expect(d.clefs, hasLength(3));
    expect(d.clefs[2].rect.left, greaterThan(d.leftHeads[3].rect.center.dx));
    expect(d.clefs[2].rect.right, lessThan(d.bars.first.right));

    // At the end of a line it announces the clef of the next header.
    final split = _engrave(document, oneBarPerSystem: true);
    expect([for (final c in split.clefs) c.sign], ['G', 'F', 'G', 'G', 'G']);
  });

  test('a line that opens on the bar shows the clef in force before it', () {
    final d = _engrave(
      innerClefDocument(secondBarClefs: [leftTreble(8)]),
      oneBarPerSystem: true,
    );
    expect([for (final c in d.clefs) c.sign], ['G', 'F', 'G', 'F', 'G']);
  });

  test('the clef clears the accidental of the note it precedes', () {
    double gap(String? accidental) {
      final d = _engrave(
        innerClefDocument(
          firstBarClefs: [leftTreble(8)],
          accidentalOnBeat3: accidental,
        ),
      );
      return d.leftHeads[2].rect.center.dx - d.clefs[2].rect.right;
    }

    expect(gap('sharp'), greaterThan(gap(null)));
  });

  test('a restated clef and a hidden staff draw nothing', () {
    final plain = _engrave(innerClefDocument());
    final restated = _engrave(innerClefDocument(firstBarClefs: [leftBass(8)]));
    expect(restated.clefs, plain.clefs);
    expect(restated.leftHeads, plain.leftHeads);

    final right = _engrave(
      innerClefDocument(firstBarClefs: [leftTreble(8)]),
      hand: Hand.right,
    );
    expect([for (final c in right.clefs) c.sign], ['G']);
  });

  test('a change at the start of a bar stays where it was', () {
    final d = _engrave(innerClefDocument(secondBarClefs: [leftTreble(0)]));
    expect(
      [for (final h in d.leftHeads) h.sign],
      ['F', 'F', 'F', 'F', 'G', 'G', 'G', 'G'],
    );
    expect(d.clefs[2].rect.left, greaterThan(d.bars.first.left));
    expect(d.clefs[2].rect.right, lessThan(d.leftHeads[4].rect.center.dx));
  });

  test('only a clef inside a bar is explained as a clef change', () {
    final d = _engrave(
      innerClefDocument(
        firstBarClefs: [leftTreble(8)],
        secondBarClefs: [leftBass(0)],
      ),
    );
    expect(d.clefs, hasLength(4));
    expect(d.changes, [d.clefs[2].rect]);
  });

  test('on a tight line the clef stays between the two heads', () {
    const space = 12.0;
    const halfHead = 0.59 * space, clefWidth = 1.96 * space;
    // Barely wider than the header and the two bars need.
    final d = _engrave(
      innerClefDocument(
        firstBarClefs: [leftTreble(8), leftBass(16)],
        accidentalOnBeat3: 'sharp',
      ),
      width: 28 * space,
    );
    double at(int i) => d.leftHeads[i].rect.center.dx;
    // The region a clef records starts 2 px left of its glyph.
    final left = d.changes[0].left + 2;
    expect(left, greaterThan(at(1) + halfHead));
    expect(left + clefWidth, lessThan(at(2) - halfHead - 1.5 * space));
    final last = d.changes[1].left + 2;
    expect(last, greaterThan(at(3) + halfHead));
    expect(last + clefWidth, lessThan(d.bars.first.center.dx));
  });
}
