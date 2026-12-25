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
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart' show BeamState;
import 'package:music/state/player_data.dart';

import '../support/test_fonts.dart';

const _begin = [BeamState.begin];
const _continue = [BeamState.continue_];
const _end = [BeamState.end];

/// Diatonic steps (`octave * 7 + step`).
const _a1 = 1 * 7 + 5;
const _a2 = 2 * 7 + 5;
const _e3 = 3 * 7 + 2;
const _c5 = 5 * 7;

TimedNote _note(
  int startMs,
  int diatonic, {
  int staff = 1,
  int voice = 1,
  List<BeamState> beams = const [],
  String clef = 'G',
  bool? stemUp,
  String? accidental,
  bool isChord = false,
}) => TimedNote(
  pitch: 60,
  startMs: startMs,
  durationMs: 200,
  noteType: 'eighth',
  staff: staff,
  voice: voice,
  beams: beams,
  clefSign: clef,
  clefLine: clef == 'F' ? 4 : 2,
  diatonic: diatonic,
  stemUp: stemUp,
  accidental: accidental,
  isChord: isChord,
);

/// The Arabesque bar 26 shape: a left-hand triplet (voice 5) that starts on the
/// lower staff and ends on the upper one, followed by the lower staff's next
/// beamed group in the bar after.
List<TimedNote> _crossStaff({int endStaff = 1, bool endStemUp = false}) => [
  _note(0, _a1, staff: 2, voice: 5, beams: _begin, clef: 'F', stemUp: true),
  _note(
    200,
    _a2,
    staff: 2,
    voice: 5,
    beams: _continue,
    clef: 'F',
    stemUp: true,
  ),
  _note(
    400,
    _e3,
    staff: endStaff,
    voice: 5,
    beams: _end,
    clef: 'F',
    stemUp: endStemUp,
  ),
  _note(2000, _a2, staff: 2, voice: 5, beams: _begin, clef: 'F'),
  _note(2200, _a2, staff: 2, voice: 5, beams: _end, clef: 'F'),
];

StaffHitIndex _paint(List<TimedNote> notes, {double elapsedMs = 0}) {
  final index = StaffHitIndex();
  StaffPainter(
    notes: notes,
    elapsedMs: elapsedMs,
    activeNotes: const {},
    bpm: 120,
    songEndMs: 4000,
    measureStartMs: const [0, 2000],
    hitIndex: index,
  ).paint(Canvas(ui.PictureRecorder()), const Size(1000, 420));
  return index;
}

List<Rect> _regions(StaffHitIndex index, SymbolKind kind) => [
  for (final e in index.entries)
    if (e.descriptor.kind == kind) e.region,
];

List<Rect> _beams(List<TimedNote> notes) =>
    _regions(_paint(notes), SymbolKind.beam)
      ..sort((a, b) => a.left.compareTo(b.left));

/// Clefs drawn in the scrolling music, leaving out those at the head.
List<Rect> _scrollingClefs(StaffHitIndex index) => [
  for (final r in _regions(index, SymbolKind.clef))
    if (r.left > 10) r,
];

String _headClef(StaffHitIndex index) => index.entries
    .where((e) => e.region.left <= 10)
    .map((e) => e.descriptor)
    .whereType<ClefSymbol>()
    .first
    .sign;

double _noteX(StaffHitIndex index, int i) =>
    _regions(index, SymbolKind.note)[i].center.dx;

void main() {
  setUpAll(loadBravura);

  group('beams', () {
    test('a group ending on the other staff is one beam, closed there', () {
      final notes = _crossStaff();
      final index = _paint(notes);
      final beams = _beams(notes);
      expect(beams, hasLength(2));
      expect(beams.first.left, closeTo(_noteX(index, 0), 0.01));
      expect(beams.first.right, closeTo(_noteX(index, 2), 0.01));
    });

    test('facing stems meet at a beam between the staves', () {
      final heads = _regions(_paint(_crossStaff()), SymbolKind.note);
      final beam = _beams(_crossStaff()).first;
      expect(beam.center.dy, greaterThan(heads[2].center.dy)); // E3, above
      expect(beam.center.dy, lessThan(heads[1].center.dy)); // A2, below
    });

    test('stems all pointing up put the beam above both staves', () {
      final notes = _crossStaff(endStemUp: true);
      final heads = _regions(_paint(notes), SymbolKind.note);
      expect(_beams(notes).first.center.dy, lessThan(heads[2].center.dy));
    });

    test('a beam crossing the view stays when its notes are outside it', () {
      final notes = [
        _note(2000, _c5, beams: _begin),
        _note(42000, _c5, beams: _end),
      ];
      final beams = _regions(_paint(notes, elapsedMs: 22000), SymbolKind.beam);
      expect(beams, hasLength(1));
      expect(beams.single.left, lessThan(0));
      expect(beams.single.right, greaterThan(1000));
      // Wholly past one edge, there is nothing to draw.
      for (final past in [-30000.0, 75000.0]) {
        final index = _paint(notes, elapsedMs: past);
        expect(_regions(index, SymbolKind.beam), isEmpty);
      }
    });

    test('two voices beamed at once on one staff keep their own beam', () {
      final beams = _beams([
        _note(0, _c5 + 4, beams: _begin, stemUp: true),
        _note(100, _c5 - 5, voice: 2, beams: _begin, stemUp: false),
        _note(200, _c5 + 4, beams: _end, stemUp: true),
        _note(300, _c5 - 5, voice: 2, beams: _end, stemUp: false),
      ]);
      expect(beams, hasLength(2));
      expect(beams[0].width, closeTo(beams[1].width, 0.01));
      expect(beams[0].center.dy, lessThan(beams[1].center.dy));
    });

    test('staves that reuse a voice number keep their own beam', () {
      final beams = _beams([
        _note(0, _c5, beams: _begin),
        _note(0, _a2, staff: 2, beams: _begin, clef: 'F'),
        _note(200, _c5, beams: _end),
        _note(200, _a2, staff: 2, beams: _end, clef: 'F'),
      ]);
      expect(beams, hasLength(2));
      expect((beams[0].center.dy - beams[1].center.dy).abs(), greaterThan(50));
    });

    test('a group whose end is on the hidden hand does not stretch', () {
      final leftHand = _crossStaff().where((n) => n.staff == 2).toList();
      final index = _paint(leftHand);
      final beams = _beams(leftHand);
      expect(beams, hasLength(2));
      expect(beams.first.right, closeTo(_noteX(index, 1), 0.01));
      // Even when the next bar has no beam start to close it.
      expect(
        _beams([
          _note(0, _c5, beams: _continue),
          _note(2200, _c5, beams: _end),
        ]),
        isEmpty,
      );
    });

    test('a secondary beam ending early does not end the group', () {
      final notes = [
        _note(0, _c5, beams: const [BeamState.begin, BeamState.begin]),
        _note(200, _c5, beams: const [BeamState.continue_, BeamState.end]),
        _note(400, _c5, beams: _end),
      ];
      final beam = _beams(notes).single;
      expect(beam.right, closeTo(_noteX(_paint(notes), 2), 0.01));
    });

    test('a beam repeated on chord members does not split the group', () {
      final beams = _beams([
        _note(0, _c5, beams: _begin),
        _note(0, _c5 + 2, beams: _begin, isChord: true),
        _note(200, _c5, beams: _end),
        _note(200, _c5 + 2, beams: _end, isChord: true),
      ]);
      expect(beams, hasLength(1));
    });
  });

  group('clef changes', () {
    List<TimedNote> change({String? accidental}) => [
      _note(0, _c5),
      _note(1000, _c5),
      _note(2000, _e3, clef: 'F', accidental: accidental),
      _note(2400, _e3, clef: 'F'),
    ];

    test('a clef is drawn between the last old note and the first new one', () {
      final index = _paint(change());
      final clefs = _scrollingClefs(index);
      expect(clefs, hasLength(1));
      expect(clefs.single.left, greaterThan(_noteX(index, 1)));
      // Before the bar line, itself before the note.
      final bar = _regions(index, SymbolKind.barLine).first.center.dx;
      expect(clefs.single.right, lessThan(bar));
      expect(bar, lessThan(_noteX(index, 2)));
    });

    test('pressing the small clef finds a clef change, the head does not', () {
      final index = _paint(change());
      expect(
        index.hitTest(_scrollingClefs(index).single.center),
        const SymbolDescriptor.clef(sign: 'F', isChange: true),
      );
      final heads = index.entries
          .where((e) => e.region.left <= 10)
          .map((e) => e.descriptor)
          .whereType<ClefSymbol>();
      expect(heads.any((c) => c.isChange), isFalse);
    });

    test('the head keeps the clef in force until the playhead gets there', () {
      expect(_headClef(_paint(change(), elapsedMs: 1900)), 'G');
      expect(_headClef(_paint(change(), elapsedMs: 2000)), 'F');
    });

    test('the clef leaves room for an accidental', () {
      final index = _paint(change(accidental: 'sharp'));
      final sharp = _regions(index, SymbolKind.accidental).single;
      expect(_scrollingClefs(index).single.right, lessThan(sharp.left));
    });

    test('a change inside a bar sits right before its note', () {
      final index = _paint([_note(0, _c5), _note(1000, _e3, clef: 'F')]);
      final clef = _scrollingClefs(index).single;
      expect(clef.right, lessThan(_noteX(index, 1)));
      expect(_noteX(index, 1) - clef.right, lessThan(15));
    });

    test('the clef shrinks between close notes', () {
      final wide = _scrollingClefs(_paint(change())).single;
      final tight = _scrollingClefs(
        _paint([_note(1900, _c5), _note(2000, _e3, clef: 'F')]),
      ).single;
      expect(tight.width, lessThan(wide.width));
    });

    test('each staff shows its own changes, and none without a change', () {
      final index = _paint([
        _note(0, _c5),
        _note(0, _a2, staff: 2, clef: 'F'),
        _note(1000, _c5),
        _note(1000, _c5, staff: 2),
      ]);
      final heads = _regions(index, SymbolKind.clef);
      final clef = _scrollingClefs(index).single;
      expect(clef.center.dy, greaterThan(heads.first.bottom));
      expect(
        _scrollingClefs(_paint([_note(0, _c5), _note(500, _c5)])),
        isEmpty,
      );
    });
  });
}
