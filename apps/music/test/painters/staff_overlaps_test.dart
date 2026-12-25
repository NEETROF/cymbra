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
import 'package:music/painters/partition_spacing.dart';
import 'package:music/painters/smufl.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/state/player_data.dart';

import '../support/test_fonts.dart';

/// Diatonic steps (`octave * 7 + step`).
const _c1 = 7;
const _c5 = 5 * 7;
const _a6 = 6 * 7 + 5;

/// A phone held sideways.
const _phone = Size(696, 239);

TimedNote _note(
  int startMs,
  int diatonic, {
  int staff = 1,
  int voice = 1,
  int durationMs = 500,
  bool? stemUp,
  String? accidental,
}) => TimedNote(
  pitch: 60,
  startMs: startMs,
  durationMs: durationMs,
  noteType: 'quarter',
  staff: staff,
  voice: voice,
  clefSign: staff == 2 ? 'F' : 'G',
  clefLine: staff == 2 ? 4 : 2,
  diatonic: diatonic,
  stemUp: stemUp,
  accidental: accidental,
);

TimedRest _rest(int startMs, {int voice = 1, int staff = 1}) => TimedRest(
  startMs: startMs,
  durationMs: 500,
  staff: staff,
  voice: voice,
  noteType: 'quarter',
  quarters: 1,
  dots: 0,
);

StaffHitIndex _paint(
  List<TimedNote> notes, {
  List<TimedRest> rests = const [],
  List<MeasureDecor> decors = const [],
  double elapsedMs = 0,
  Size size = const Size(1000, 420),
}) {
  final index = StaffHitIndex();
  StaffPainter(
    notes: notes,
    rests: rests,
    elapsedMs: elapsedMs,
    activeNotes: const {},
    bpm: 120,
    songEndMs: 8000,
    measureStartMs: const [0, 2000, 4000, 6000],
    measureDecors: decors,
    hitIndex: index,
  ).paint(Canvas(ui.PictureRecorder()), size);
  return index;
}

List<Rect> _regions(StaffHitIndex index, SymbolKind kind) => [
  for (final e in index.entries)
    if (e.descriptor.kind == kind) e.region,
];

double _gap(Size size) =>
    StaffPainter.staffLineGap(height: size.height, twoStaff: false);

/// Ink of the quarter rest drawn at [region].
Rect _restInk(Rect region, double gap) {
  final e = restExtent(Smufl.restQuarter);
  return Rect.fromLTRB(
    region.center.dx - e.halfWidth * gap,
    region.center.dy - e.top * gap,
    region.center.dx + e.halfWidth * gap,
    region.center.dy + e.bottom * gap,
  );
}

void main() {
  setUpAll(loadBravura);

  group('rests', () {
    test('a rest keeps clear of the note another voice plays', () {
      final index = _paint(
        [
          _note(0, _c5 - 1, voice: 2, stemUp: false),
          _note(500, _c5 + 2, stemUp: true),
        ],
        rests: [_rest(0)],
      );
      final gap = _gap(const Size(1000, 420));
      final head = _regions(index, SymbolKind.note).first;
      final ink = _restInk(_regions(index, SymbolKind.rest).single, gap);
      // The upper voice rests above the lower one.
      expect(ink.bottom, lessThan(head.center.dy - gap / 2));
    });

    test('a rest alone on its staff stays in the middle', () {
      final notes = [_note(500, _c5)];
      final alone = _paint(notes, rests: [_rest(0)]);
      final beside = _paint(
        [...notes, _note(1000, _c5, voice: 2)],
        rests: [_rest(0)],
      );
      expect(
        _regions(alone, SymbolKind.rest).single.center.dy,
        _regions(beside, SymbolKind.rest).single.center.dy,
      );
    });

    test('voices resting together share one sign', () {
      final index = _paint(
        [_note(500, _c5)],
        rests: [_rest(0), _rest(0, voice: 2)],
      );
      expect(_regions(index, SymbolKind.rest), hasLength(1));
    });

    test('a rest does not move while the staff scrolls', () {
      double y(double elapsedMs) => _regions(
        _paint(
          [_note(1000, _c5 - 1, voice: 2, stemUp: false)],
          rests: [_rest(1000)],
          elapsedMs: elapsedMs,
        ),
        SymbolKind.rest,
      ).single.center.dy;
      expect(y(0), y(950));
    });

    test('with no free place, a rest hides as little as it can', () {
      final offset = clearRestOffset(
        glyph: const Rect.fromLTWH(0, -1, 1, 2),
        side: RestSide.above,
        occupied: const [
          Rect.fromLTRB(0, -20, 1, -4.5),
          Rect.fromLTRB(0, -2.5, 1, 20),
        ],
        staffSpace: 1,
      );
      expect(offset, inInclusiveRange(-4, -3));
    });
  });

  group('repeats', () {
    List<Rect> bars(StaffHitIndex index, {required bool forward}) => [
      for (final e in index.entries)
        if (e.descriptor case RepeatBarlineSymbol(
          forward: final f,
        ) when f == forward)
          e.region,
    ];

    test('a repeat that has scrolled past does not stay at the head', () {
      const decors = [
        MeasureDecor.none,
        MeasureDecor(repeatForward: true),
        MeasureDecor.none,
        MeasureDecor.none,
      ];
      final notes = [_note(0, _c5), _note(2000, _c5), _note(6000, _c5)];
      expect(bars(_paint(notes, decors: decors), forward: true), hasLength(1));
      expect(
        bars(_paint(notes, decors: decors, elapsedMs: 5500), forward: true),
        isEmpty,
      );
    });

    test('a repeat ending where the next one starts is one bar', () {
      final index = _paint(
        [_note(0, _c5), _note(2000, _c5, accidental: 'sharp')],
        decors: const [
          MeasureDecor(repeatBackward: true),
          MeasureDecor(repeatForward: true),
          MeasureDecor.none,
          MeasureDecor.none,
        ],
      );
      final end = bars(index, forward: false).single;
      final start = bars(index, forward: true).single;
      expect(end.center.dx, closeTo(start.center.dx, 0.01));
      // The dots leave room for the accidental of the downbeat.
      final accidental = _regions(index, SymbolKind.accidental).single;
      final gap = _gap(const Size(1000, 420));
      expect(start.center.dx + 1.17 * gap, lessThan(accidental.left + gap / 2));
    });

    test('the ending bracket is above the notes it covers', () {
      double top(int diatonic) => _regions(
        _paint(
          [_note(2000, diatonic, stemUp: true)],
          decors: const [
            MeasureDecor.none,
            MeasureDecor(voltaLabel: '1.'),
            MeasureDecor.none,
            MeasureDecor.none,
          ],
        ),
        SymbolKind.volta,
      ).single.top;
      expect(top(_c5 + 5), lessThan(top(_c5) - 1));
    });
  });

  test('notes far above and below the staves stay in view on a phone', () {
    final index = _paint([
      _note(0, _a6),
      _note(0, _c1, staff: 2, voice: 5),
      _note(1000, _c5),
    ], size: _phone);
    for (final head in _regions(index, SymbolKind.note)) {
      expect(head.center.dy, greaterThan(4));
      expect(head.center.dy, lessThan(_phone.height - 4));
    }
  });
}
