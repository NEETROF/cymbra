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

import 'package:music/src/rust/api/musicxml.dart';

import 'notation_fakes.dart';

/// Two bars of short notes, sixteen divisions to a quarter: a run of
/// thirty-seconds over both staves and dotted rhythms, then sixty-fourths, mixed
/// values under one beam and lone short notes.
ScoreDocument fastNotesDocument() {
  const time = TimeSignature(beats: 4, beatType: 4);
  Pitch at(int degree) =>
      Pitch(step: 'CDEFGAB'[degree % 7], octave: degree ~/ 7, alter: 0);
  List<NoteEvent> group(
    int start,
    List<(String, int, int, {int dots})> notes, {
    int voice = 1,
    int Function(int index)? staffOf,
  }) {
    var position = start;
    return [
      for (final (i, (type, length, degree, :dots)) in notes.indexed)
        noteEvent(
          pitch: at(degree),
          noteType: type,
          durationDivisions: length,
          dots: dots,
          voice: voice,
          staff: staffOf?.call(i) ?? 1,
          positionDivisions: (position += length) - length,
          beams: [
            if (notes.length > 1)
              i == 0
                  ? BeamState.begin
                  : i == notes.length - 1
                  ? BeamState.end
                  : BeamState.continue_,
          ],
        ),
    ];
  }

  NotationMeasure bar(int index, List<NoteEvent> notes) => NotationMeasure(
    repeats: noRepeats,
    index: index,
    clefs: const [],
    keyFifths: 0,
    time: time,
    minWidth: 700,
    columns: const [],
    directions: const [],
    notes: notes,
  );
  return ScoreDocument(
    tempoMap: [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Short notes', composer: 'Tester'),
    staves: 2,
    attributes: const Attributes(
      divisions: 16,
      clefs: [
        Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
        Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: 0),
      ],
      keyFifths: 0,
      time: time,
    ),
    measures: [
      bar(0, [
        ...group(
          0,
          [for (var i = 0; i < 16; i++) ('32nd', 2, 17 + i, dots: 0)],
          voice: 5,
          staffOf: (i) => i < 10 ? 2 : 1,
        ),
        ...group(32, [('eighth', 12, 32, dots: 1), ('16th', 4, 33, dots: 0)]),
        ...group(48, [('16th', 4, 34, dots: 0), ('eighth', 12, 35, dots: 1)]),
      ]),
      bar(1, [
        ...group(0, [for (var i = 0; i < 8; i++) ('64th', 1, 30 + i, dots: 0)]),
        ...group(16, [
          ('eighth', 8, 35, dots: 0),
          ('16th', 4, 36, dots: 0),
          ('32nd', 2, 37, dots: 0),
          ('32nd', 2, 38, dots: 0),
        ]),
        ...group(32, [('32nd', 2, 32, dots: 0)]),
        ...group(48, [('64th', 1, 33, dots: 0)]),
      ]),
    ],
  );
}
