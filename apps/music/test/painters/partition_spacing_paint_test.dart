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
import 'package:music/state/tempo_timeline.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _c5 = Pitch(step: 'C', octave: 5, alter: 0);
const _e4 = Pitch(step: 'E', octave: 4, alter: 0);
const _b3 = Pitch(step: 'B', octave: 3, alter: 0);
const _a3 = Pitch(step: 'A', octave: 3, alter: 0);

NoteEvent _note(
  int position,
  Pitch pitch, {
  int staff = 1,
  int voice = 1,
  int duration = 4,
  String type = 'quarter',
  StemDir stem = StemDir.up,
  List<BeamState> beams = const [],
  String? accidental,
  bool isGrace = false,
}) => noteEvent(
  staff: staff,
  voice: voice,
  positionDivisions: position,
  durationDivisions: duration,
  pitch: pitch,
  noteType: type,
  stem: stem,
  beams: beams,
  accidental: accidental,
  isGrace: isGrace,
);

NoteEvent _rest(
  int position, {
  int voice = 1,
  int duration = 4,
  String type = 'quarter',
}) => noteEvent(
  voice: voice,
  positionDivisions: position,
  durationDivisions: duration,
  isRest: true,
  noteType: type,
);

NotationMeasure _bar(
  int index,
  List<NoteEvent> notes, {
  List<OnsetColumn> columns = const [],
}) => NotationMeasure(
  repeats: noRepeats,
  index: index,
  clefs: const [],
  keyFifths: 0,
  time: const TimeSignature(beats: 4, beatType: 4),
  minWidth: 200,
  columns: columns,
  directions: const [],
  notes: notes,
);

class _LineCanvas extends Fake implements Canvas {
  final List<(Offset, Offset)> lines = [];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => lines.add((p1, p2));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

StaffHitIndex _paint(
  List<NotationMeasure> bars, {
  List<MeasureHit>? hits,
  Canvas? canvas,
  double elapsedMs = 0,
  List<int> starts = const [],
  TempoTimeline tempo = TempoTimeline.none,
}) {
  final index = StaffHitIndex();
  PartitionPainter(
    document: ScoreDocument(
      tempoMap: const [],
      instruments: const [],
      playOrder: const [],
      meta: const ScoreMeta(title: 'Spacing', composer: 'Tester'),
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
      measures: bars,
    ),
    systems: [
      System(
        measures: Uint32List.fromList([for (final b in bars) b.index]),
        staves: 2,
      ),
    ],
    hitIndex: index,
    hitRects: hits,
    elapsedMs: elapsedMs,
    measureStartMs: starts,
    tempo: tempo,
    songEndMs: 1600,
  ).paint(canvas ?? Canvas(ui.PictureRecorder()), const Size(800, 420));
  return index;
}

List<Rect> _regions(StaffHitIndex index, SymbolKind kind) => [
  for (final e in index.entries)
    if (e.descriptor.kind == kind) e.region,
];

List<Rect> _rests(List<NoteEvent> notes) =>
    _regions(_paint([_bar(0, notes)]), SymbolKind.rest);

void main() {
  setUpAll(loadBravura);

  group('rests', () {
    // The middle position, read from a staff with a single voice.
    late double middle;
    setUp(() => middle = _rests([_rest(0)]).single.center.dy);

    test('move away from the voice that sounds meanwhile', () {
      final below = _rests([
        _note(0, _c5, duration: 8, type: 'half'),
        _rest(0, voice: 2),
        _note(4, _e4, voice: 2, stem: StemDir.down),
      ]).single;
      expect(below.center.dy, greaterThan(middle));

      final above = _rests([
        _rest(0),
        _note(4, _c5),
        _note(0, _e4, voice: 2, duration: 8, type: 'half', stem: StemDir.down),
      ]).single;
      expect(above.center.dy, lessThan(middle));
    });

    test('go by voice order when the voice has no note', () {
      final [first, second] = _rests([
        _rest(0, duration: 16, type: 'whole'),
        _rest(0, voice: 2, duration: 4),
      ]);
      expect(first.center.dy, lessThan(middle));
      expect(second.center.dy, greaterThan(middle));
    });

    test('shared by every voice are drawn once, in the middle', () {
      final rests = _rests([
        _note(0, _c5),
        _rest(4),
        _note(0, _e4, voice: 2, stem: StemDir.down),
        _rest(4, voice: 2),
      ]);
      expect(rests.single.center.dy, middle);
    });

    test('stay in the middle while the other voice is not there', () {
      final rests = _rests([
        _rest(8),
        _note(0, _e4, voice: 2, stem: StemDir.down),
      ]);
      expect(rests.single.center.dy, middle);
    });

    test('a whole rest that leaves the staff gets a line', () {
      final canvas = _LineCanvas();
      const g5 = Pitch(step: 'G', octave: 5, alter: 0);
      final index = _paint([
        _bar(0, [
          // Shorter than the bar: it stays at its beat, over the chord.
          _rest(0, duration: 12, type: 'whole'),
          _note(0, g5, voice: 2, duration: 16, type: 'whole'),
          _note(0, _e4, voice: 3, duration: 16, type: 'whole'),
          _note(0, _c5, voice: 4, duration: 16, type: 'whole'),
        ]),
      ], canvas: canvas);
      final rest = _regions(index, SymbolKind.rest).single;
      expect(rest.center.dy, lessThan(middle - 24));
      expect(
        canvas.lines.where(
          (l) =>
              l.$1.dy == l.$2.dy &&
              (l.$1.dy - rest.center.dy - 6).abs() < 0.01 &&
              (l.$2.dx - l.$1.dx) < 30,
        ),
        hasLength(1),
      );
    });
  });

  group('columns', () {
    const tight = [
      OnsetColumn(positionDivisions: 0, minX: 1),
      OnsetColumn(positionDivisions: 1, minX: 6),
      OnsetColumn(positionDivisions: 8, minX: 8),
      OnsetColumn(positionDivisions: 16, minX: 9),
    ];
    final notes = [
      _note(0, _c5, duration: 1),
      _note(1, _c5, duration: 7, accidental: 'sharp'),
      _note(1, _a3, staff: 2, duration: 7),
      _note(8, _c5, duration: 8),
    ];

    test('keep the minimum gap, on both staves', () {
      final heads = _regions(
        _paint([_bar(0, notes, columns: tight)]),
        SymbolKind.note,
      );
      expect(
        heads[1].center.dx - heads[0].center.dx,
        greaterThanOrEqualTo(59.9),
      );
      expect(heads[2].center.dx, heads[1].center.dx);
    });

    test('carry the playhead onto the note it points at', () {
      final canvas = _LineCanvas();
      final index = _paint(
        [_bar(0, notes, columns: tight)],
        canvas: canvas,
        elapsedMs: 100,
        starts: const [0],
      );
      final head = _regions(index, SymbolKind.note)[1].center.dx;
      expect(canvas.lines.last.$1.dx, closeTo(head, 0.01));
    });

    test('carry the playhead onto the note in a bar that changes tempo', () {
      // The first sixteenth lasts 200 ms, the rest of the bar goes faster: a
      // share of the time elapsed (1/8) would miss the note written at 1/16.
      const tempo = TempoTimeline(
        segments: [
          TempoSegment(startMs: 0, startQuarters: 0, quarterBpm: 75),
          TempoSegment(startMs: 200, startQuarters: .25, quarterBpm: 160.7),
        ],
        barQuarters: [0, 4],
        beatsMs: [],
      );
      final canvas = _LineCanvas();
      final index = _paint(
        [_bar(0, notes, columns: tight)],
        canvas: canvas,
        elapsedMs: 200,
        starts: const [0],
        tempo: tempo,
      );
      final head = _regions(index, SymbolKind.note)[1].center.dx;
      expect(canvas.lines.last.$1.dx, closeTo(head, 0.01));
    });

    test('widen a bar, whose tap area follows', () {
      List<MeasureHit> hits(List<OnsetColumn> columns) {
        final out = <MeasureHit>[];
        _paint([_bar(0, notes, columns: columns), _bar(1, notes)], hits: out);
        return out;
      }

      const wide = [
        OnsetColumn(positionDivisions: 0, minX: 1),
        OnsetColumn(positionDivisions: 16, minX: 40),
      ];
      final [a, b] = hits(const []);
      expect(a.rect.width, closeTo(b.rect.width, 0.01));
      final [c, d] = hits(wide);
      expect(c.rect.width, closeTo(41.4 * 12, 0.01));
      expect(d.rect.left, c.rect.right);
      expect(d.rect.right, closeTo(b.rect.right, 0.01));
    });
  });

  test('a grace note stands left of the accidental of its principal', () {
    double gap(String? accidental) {
      final heads = _regions(
        _paint([
          _bar(0, [
            _note(4, _c5, duration: 0, type: 'eighth', isGrace: true),
            _note(4, _c5, accidental: accidental),
          ]),
        ]),
        SymbolKind.note,
      );
      return heads[1].center.dx - heads[0].center.dx;
    }

    expect(gap('sharp') - gap(null), closeTo(18, 0.01));
  });

  group('facing stems', () {
    // The Prelude in E minor bar 41 shape: a flagged note hanging from the
    // upper staff over a beam rising from the lower one.
    double beamY(List<NoteEvent> above) => _regions(
      _paint([
        _bar(0, [
          ...above,
          _note(0, _a3, staff: 2, voice: 5, beams: const [BeamState.begin]),
          _note(4, _a3, staff: 2, voice: 5, beams: const [BeamState.end]),
        ]),
      ]),
      SymbolKind.beam,
    ).single.center.dy;

    test('give way to each other', () {
      final flagged = _note(
        0,
        _b3,
        voice: 2,
        type: 'eighth',
        stem: StemDir.down,
      );
      expect(beamY([flagged]), greaterThan(beamY(const []) + 5));
    });

    test('keep their length when shortening is not enough', () {
      const e3 = Pitch(step: 'E', octave: 3, alter: 0);
      final low = _note(0, e3, voice: 2, type: 'eighth', stem: StemDir.down);
      expect(beamY([low]), beamY(const []));
    });
  });
}
