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
import 'dart:ui' show PictureRecorder;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/tuplet_groups.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _triplet = Tuplet(actual: 3, normal: 2);

/// 12 divisions a quarter: an eighth of a triplet lasts 4, a quarter of one 8.
const _divisions = 12;

/// Notes one after the other: a negative length is a rest.
List<NoteEvent> _line(
  List<int> lengths, {
  Tuplet? tuplet = _triplet,
  int voice = 1,
  int staff = 1,
  int from = 0,
  List<BeamState?> beams = const [],
}) {
  var at = from;
  return [
    for (final (i, length) in lengths.indexed)
      noteEvent(
        positionDivisions: (at += length.abs()) - length.abs(),
        durationDivisions: length.abs(),
        isRest: length < 0,
        voice: voice,
        staff: staff,
        noteType: length.abs() == 8 ? 'quarter' : 'eighth',
        pitch: length < 0 ? null : const Pitch(step: 'B', octave: 4, alter: 0),
        tuplet: tuplet,
        beams: [if (i < beams.length) ?beams[i]],
      ),
  ];
}

/// Where each tuplet starts, then what it holds.
List<List<int>> _groups(List<NoteEvent> notes) => [
  for (final g in tupletGroupsOf(notes))
    [g.from, for (final n in g.members) n.positionDivisions],
];

ScoreDocument _document(List<List<NoteEvent>> measures) => ScoreDocument(
  meta: const ScoreMeta(title: 'Tuplets', composer: 'Tester'),
  staves: 1,
  attributes: const Attributes(
    divisions: _divisions,
    keyFifths: 0,
    time: _time,
    clefs: [Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0)],
  ),
  instruments: const [],
  measures: [
    for (final (i, notes) in measures.indexed)
      NotationMeasure(
        index: i,
        notes: notes,
        directions: const [],
        clefs: const [],
        keyFifths: 0,
        time: _time,
        minWidth: 200,
        columns: const [],
        repeats: noRepeats,
      ),
  ],
  playOrder: const [],
  tempoMap: steadyTempo(60),
  mainTempo: 60,
);

const _time = TimeSignature(beats: 4, beatType: 4);
const _size = Size(900, 400);
final _paper = NotationPalette.drawn(NotationTheme.paper, CymbraTokens.light);

PartitionPainter _page(
  ScoreDocument document, {
  StaffHitIndex? index,
  double at = -1,
  Set<int> held = const {},
}) => PartitionPainter(
  document: document,
  systems: [
    System(
      measures: Uint32List.fromList([
        for (final m in document.measures) m.index,
      ]),
      staves: 1,
    ),
  ],
  palette: _paper,
  hitIndex: index,
  elapsedMs: at,
  activeNotes: held,
  measureStartMs: [for (final m in document.measures) m.index * 4000],
  songEndMs: document.measures.length * 4000,
);

StaffPainter _staff(
  ScoreDocument document, {
  StaffHitIndex? index,
  double at = 0,
}) {
  final played = notationToTimedNotes(document);
  return StaffPainter(
    notes: played.notes,
    tieContinuations: played.tieContinuations,
    rests: played.rests,
    elapsedMs: at,
    activeNotes: const {},
    bpm: 60,
    songEndMs: document.measures.length * 4000,
    measureStartMs: played.measureStartMs,
    palette: _paper,
    hitIndex: index,
  );
}

/// Whether the ring of the note to play is drawn: nothing else has its plain
/// colour.
Future<bool> _ringed(CustomPainter painter) async {
  final recorder = PictureRecorder();
  painter.paint(Canvas(recorder), _size);
  final image = await recorder.endRecording().toImage(900, 400);
  final pixels = (await image.toByteData())!;
  final ring = _paper.accent.toARGB32();
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint32(i) >> 8 == ring & 0xFFFFFF) return true;
  }
  return false;
}

List<Rect> _numbers(CustomPainter painter, StaffHitIndex index) {
  painter.paint(Canvas(PictureRecorder()), _size);
  return [
    for (final e in index.entries)
      if (e.descriptor.kind == SymbolKind.tuplet) e.region,
  ];
}

void main() {
  setUpAll(loadBravura);

  group('a tuplet is as long as its notes say', () {
    test('three eighths, twice', () {
      expect(_groups(_line([4, 4, 4, 4, 4, 4])), [
        [0, 0, 4, 8],
        [12, 12, 16, 20],
      ]);
    });

    test('a rest in it counts', () {
      expect(_groups(_line([-4, 4, 4, 4, -4, 4])), [
        [0, 0, 4, 8],
        [12, 12, 16, 20],
      ]);
    });

    test('a quarter and an eighth fill it', () {
      expect(_groups(_line([8, 4, 4, 8, 4, 4, 4])), [
        [0, 0, 8],
        [12, 12, 16],
        [24, 24, 28, 32],
      ]);
    });

    test('notes struck together count once', () {
      final low = _line([4, 4, 4]);
      expect(
        _groups([
          for (final n in low) ...[
            n,
            noteEvent(
              positionDivisions: n.positionDivisions,
              durationDivisions: 4,
              noteType: 'eighth',
              isChord: true,
              tuplet: _triplet,
            ),
          ],
        ]),
        [
          [0, 0, 0, 4, 4, 8, 8],
        ],
      );
    });

    test('a plain note ends it; rests alone need no number', () {
      expect(
        _groups([
          ..._line([4, 4]),
          ..._line([12], from: 8, tuplet: null),
          ..._line([-4, -4, -4], from: 24),
        ]),
        [
          [0, 0, 4],
        ],
      );
    });

    test('the same voice on both staves is two lines', () {
      expect(
        _groups([
          ..._line([4, 4, 4]),
          ..._line([4, 4, 4], staff: 2),
        ]).length,
        2,
      );
    });
  });

  test('both notations put one number over each tuplet', () {
    // A rest first: the second triplet used to start one note too early.
    final document = _document([
      _line(
        [-4, 4, 4, 4, 4, 4],
        beams: const [
          null,
          BeamState.begin,
          BeamState.end,
          BeamState.begin,
          BeamState.continue_,
          BeamState.end,
        ],
      ),
    ]);
    for (final painter in <CustomPainter Function(StaffHitIndex)>[
      (index) => _page(document, index: index),
      (index) => _staff(document, index: index),
    ]) {
      final index = StaffHitIndex();
      final numbers = _numbers(painter(index), index);
      final heads = [
        for (final e in index.entries)
          if (e.descriptor.kind == SymbolKind.note) e.region.center.dx,
      ];
      expect(heads, hasLength(5));
      expect(numbers, hasLength(2));
      expect(numbers.first.right, closeTo(heads[1], 1));
      expect(numbers.last.left, closeTo(heads[2], 1));
      expect(numbers.last.right, closeTo(heads[4], 1));
    }
  });

  test('a note held over the bar is not shown as one to play', () async {
    NoteEvent whole({bool start = false, bool stop = false}) => noteEvent(
      pitch: const Pitch(step: 'B', octave: 4, alter: 0),
      durationDivisions: 48,
      noteType: 'whole',
      tieStart: start,
      tieStop: stop,
    );
    final document = _document([
      [whole(start: true)],
      [whole(stop: true)],
    ]);
    expect(await _ringed(_page(document, at: 100)), isTrue);
    expect(await _ringed(_page(document, at: 4100)), isFalse);
    expect(await _ringed(_staff(document, at: 100)), isTrue);
    // By then the note struck has left the staff on the left.
    expect(await _ringed(_staff(document, at: 7900)), isFalse);
  });
}
