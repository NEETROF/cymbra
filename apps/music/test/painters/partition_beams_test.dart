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

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/player_data.dart' show Hand;

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _begin = [BeamState.begin];
const _continue = [BeamState.continue_];
const _end = [BeamState.end];

const _e4 = Pitch(step: 'E', octave: 4, alter: 0);
const _c5 = Pitch(step: 'C', octave: 5, alter: 0);
const _a4 = Pitch(step: 'A', octave: 4, alter: 0);
const _a5 = Pitch(step: 'A', octave: 5, alter: 0);
const _a2 = Pitch(step: 'A', octave: 2, alter: 0);

NoteEvent _note(
  int position,
  Pitch pitch,
  List<BeamState> beams, {
  int staff = 1,
  int voice = 1,
  StemDir stem = StemDir.up,
  String type = 'eighth',
  bool isChord = false,
  bool isGrace = false,
  bool triplet = false,
}) => noteEvent(
  staff: staff,
  voice: voice,
  positionDivisions: position,
  pitch: pitch,
  noteType: type,
  durationDivisions: 2,
  stem: stem,
  beams: beams,
  isChord: isChord,
  isGrace: isGrace,
  tuplet: triplet ? const Tuplet(actual: 3, normal: 2) : null,
);

/// The Arabesque bar 26 shape: a left-hand triplet (voice 5) that starts on the
/// lower staff and ends on the upper one.
List<NoteEvent> _crossStaff({
  StemDir endStem = StemDir.down,
  String type = 'eighth',
}) => [
  _note(0, _a2, _begin, staff: 2, voice: 5, triplet: true, type: type),
  _note(2, _a2, _continue, staff: 2, voice: 5, triplet: true, type: type),
  _note(4, _e4, _end, voice: 5, stem: endStem, triplet: true, type: type),
];

/// Keeps the line segments drawn, to check stems and secondary beams.
class _LineCanvas extends Fake implements Canvas {
  final List<(Offset, Offset)> lines = [];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => lines.add((p1, p2));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

StaffHitIndex _paint(
  List<NoteEvent> notes, {
  Hand hand = Hand.both,
  Canvas? canvas,
}) {
  final index = StaffHitIndex();
  PartitionPainter(
    document: ScoreDocument(
      instruments: const [],
      playOrder: const [],
      tempoMap: const [],
      meta: const ScoreMeta(title: 'Beams', composer: 'Tester'),
      staves: 2,
      attributes: const Attributes(
        divisions: 4,
        clefs: [
          Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
          Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: 0),
        ],
        keyFifths: 0,
        time: TimeSignature(beats: 4, beatType: 4),
      ),
      measures: [
        NotationMeasure(
          repeats: noRepeats,
          index: 0,
          clefs: const [],
          keyFifths: 0,
          time: const TimeSignature(beats: 4, beatType: 4),
          minWidth: 200,
          columns: const [],
          directions: const [],
          notes: notes,
        ),
      ],
    ),
    systems: [
      System(measures: Uint32List.fromList([0]), staves: 2),
    ],
    selectedHands: hand,
    hitIndex: index,
  ).paint(canvas ?? Canvas(ui.PictureRecorder()), const Size(800, 420));
  return index;
}

List<Rect> _regions(StaffHitIndex index, SymbolKind kind) => [
  for (final e in index.entries)
    if (e.descriptor.kind == kind) e.region,
];

List<Rect> _beams(List<NoteEvent> notes, {Hand hand = Hand.both}) =>
    _regions(_paint(notes, hand: hand), SymbolKind.beam)
      ..sort((a, b) => a.left.compareTo(b.left));

/// Whether [beam] runs from head [a] to head [b] (stems sit on a head's edge).
void _expectSpan(Rect beam, Rect a, Rect b) {
  expect(beam.left, closeTo(a.center.dx, 10));
  expect(beam.right, closeTo(b.center.dx, 10));
}

/// Heights of the heads, from the top.
List<double> _heads(StaffHitIndex index) =>
    [for (final r in _regions(index, SymbolKind.note)) r.center.dy]..sort();

/// Whether [p] is on the first chord of [index].
bool _onChord(Offset p, StaffHitIndex index) =>
    (p.dx - _regions(index, SymbolKind.note).first.center.dx).abs() < 10;

void main() {
  setUpAll(loadBravura);

  test('a group ending on the other staff is one beam between the staves', () {
    final heads = _regions(_paint(_crossStaff()), SymbolKind.note);
    final beam = _beams(_crossStaff()).single;
    _expectSpan(beam, heads.first, heads.last);
    expect(beam.center.dy, greaterThan(heads[2].center.dy));
    expect(beam.center.dy, lessThan(heads[1].center.dy));
  });

  test('its tuplet number is drawn once, by the beam', () {
    final index = _paint(_crossStaff());
    final number = _regions(index, SymbolKind.tuplet).single;
    final beam = _regions(index, SymbolKind.beam).single;
    expect((number.center.dy - beam.center.dy).abs(), lessThan(25));
  });

  test('stems all pointing up put the beam above both staves', () {
    final notes = _crossStaff(endStem: StemDir.up);
    final heads = _regions(_paint(notes), SymbolKind.note);
    expect(_beams(notes).single.center.dy, lessThan(heads[2].center.dy));
  });

  test('stems facing away from each other share one side', () {
    final notes = [
      _note(0, _e4, _begin),
      _note(2, _a2, _end, staff: 2, stem: StemDir.down),
    ];
    final heads = _regions(_paint(notes), SymbolKind.note);
    expect(_beams(notes).single.center.dy, lessThan(heads[0].center.dy));
  });

  for (final stem in StemDir.values) {
    test('the stem of a chord runs past all its heads: ${stem.name}', () {
      final side = stem == StemDir.up ? -1 : 1;
      List<NoteEvent> octave(int at, List<BeamState> beams) => [
        _note(at, _a4, beams, stem: stem, type: '16th'),
        _note(at, _a5, const [], stem: stem, type: '16th', isChord: true),
      ];
      // Beamed, the beam is past the farthest heads.
      final beamed = _paint([...octave(0, _begin), ...octave(2, _end)]);
      final far = _regions(
        beamed,
        SymbolKind.note,
      ).map((r) => r.center.dy * side).reduce(math.max);
      final beam = _regions(beamed, SymbolKind.beam).single;
      expect(beam.center.dy * side, greaterThan(far + 15));
      // Alone, so is the end of its stem, which touches both heads.
      final canvas = _LineCanvas();
      _paint(octave(0, const []), canvas: canvas);
      final ys = [
        for (final (a, b) in canvas.lines)
          if (a.dx == b.dx && _onChord(a, beamed)) ...[a.dy, b.dy],
      ]..sort();
      expect(
        ys.last - ys.first,
        greaterThan((_heads(beamed).last - _heads(beamed).first) + 20),
      );
    });
  }

  test('stems from both staves reach the secondary beam', () {
    final canvas = _LineCanvas();
    final index = _paint(_crossStaff(type: '16th'), canvas: canvas);
    // The press zone covers both beams; the first one is the upper, the lower
    // staff's stems coming up to it.
    final zone = _regions(index, SymbolKind.beam).single;
    final beamYs = {
      for (final (a, b) in canvas.lines)
        if (a.dy == b.dy &&
            zone.contains(a) &&
            (b.dx - a.dx - zone.width).abs() < .01)
          a.dy,
    };
    expect(beamYs, hasLength(2));
    final secondaryY = beamYs.reduce((a, b) => a > b ? a : b);
    final head = _regions(index, SymbolKind.note).last.center;
    final stem = canvas.lines.singleWhere(
      (l) =>
          l.$1.dx == l.$2.dx &&
          (l.$1.dx - head.dx).abs() < 10 &&
          (l.$1.dy - head.dy).abs() < 6,
    );
    expect(stem.$2.dy, closeTo(secondaryY, 0.01));
  });

  test('a secondary beam ending early does not end the group', () {
    final notes = [
      _note(0, _c5, const [BeamState.begin, BeamState.begin], type: '16th'),
      _note(1, _c5, const [BeamState.continue_, BeamState.end], type: '16th'),
      _note(2, _c5, _end),
    ];
    final heads = _regions(_paint(notes), SymbolKind.note);
    _expectSpan(_beams(notes).single, heads.first, heads.last);
  });

  test('two voices on one staff keep their own beam', () {
    final beams = _beams([
      _note(0, _a5, _begin),
      _note(4, _a5, _end),
      _note(0, _e4, _begin, voice: 2, stem: StemDir.down),
      _note(4, _e4, _end, voice: 2, stem: StemDir.down),
    ]);
    expect(beams, hasLength(2));
    expect((beams[0].center.dy - beams[1].center.dy).abs(), greaterThan(50));
  });

  test('staves that reuse a voice number keep their own beam', () {
    final beams = _beams([
      _note(0, _c5, _begin),
      _note(0, _a2, _begin, staff: 2),
      _note(4, _c5, _end),
      _note(4, _a2, _end, staff: 2),
    ]);
    expect(beams, hasLength(2));
    expect((beams[0].center.dy - beams[1].center.dy).abs(), greaterThan(50));
  });

  test('a grace group does not end the beamed group around it', () {
    final notes = [
      _note(0, _c5, _begin),
      _note(4, _a5, _begin, isGrace: true),
      _note(4, _a5, _end, isGrace: true),
      _note(4, _c5, _end),
    ];
    final heads = _regions(_paint(notes), SymbolKind.note);
    _expectSpan(_beams(notes).first, heads.first, heads.last);
  });

  test('a beam repeated on chord members does not split the group', () {
    final beams = _beams([
      _note(0, _c5, _begin),
      _note(0, _a5, _begin, isChord: true),
      _note(4, _c5, _end),
      _note(4, _a5, _end, isChord: true),
    ]);
    expect(beams, hasLength(1));
  });

  group('with one hand hidden', () {
    test('a group stops at its last shown note', () {
      final notes = _crossStaff();
      final index = _paint(notes, hand: Hand.left);
      final heads = _regions(index, SymbolKind.note);
      expect(heads, hasLength(2));
      _expectSpan(_beams(notes, hand: Hand.left).single, heads[0], heads[1]);
      expect(_beams(notes, hand: Hand.right), isEmpty);
    });

    test('groups that lost an end are never joined together', () {
      // Shown on the lower staff: the start of one group, the end of the next.
      final notes = [
        _note(0, _a2, _begin, staff: 2, voice: 5),
        _note(2, _e4, _end, voice: 5, stem: StemDir.down),
        _note(4, _e4, _begin, voice: 5, stem: StemDir.down),
        _note(6, _a2, _end, staff: 2, voice: 5),
      ];
      expect(_beams(notes), hasLength(2));
      expect(_beams(notes, hand: Hand.left), isEmpty);
    });
  });
}
