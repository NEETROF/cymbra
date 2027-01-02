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

import 'package:music/src/rust/api/musicxml.dart';

import 'notation_fakes.dart';

/// Where the trill of [trillDocument] starts and ends, and where the note after
/// it is, in milliseconds.
const trillStartMs = 2000.0;
const trillEndMs = 3500.0;
const afterTrillMs = 3750.0;

Pitch _pitch(String step, int octave, [int alter = 0]) =>
    Pitch(step: step, octave: octave, alter: alter);

/// The ornament [kind] of an F sharp, in E minor.
Ornament fSharpOrnament(OrnamentKind kind) => Ornament(
  kind: kind,
  above: kind == OrnamentKind.lowerMordent ? null : _pitch('G', 5),
  below: kind == OrnamentKind.trill || kind == OrnamentKind.mordent
      ? null
      : _pitch('E', 5),
);

/// The end of bar 10 of the Prelude in E minor, one second to the quarter: an
/// ornamented F sharp over a bass F sharp, the small notes the file writes for
/// the sound and hides, then an E and a printed F sharp.
ScoreDocument trillDocument([OrnamentKind? kind = OrnamentKind.trill]) {
  final high = _pitch('F', 5, 1);
  final notes = [
    noteEvent(
      positionDivisions: 32,
      durationDivisions: 24,
      dots: 1,
      pitch: high,
      stem: StemDir.up,
      ornament: kind == null ? null : fSharpOrnament(kind),
    ),
    noteEvent(
      positionDivisions: 60,
      durationDivisions: 2,
      noteType: '32nd',
      pitch: _pitch('E', 5),
    ),
    noteEvent(
      positionDivisions: 62,
      durationDivisions: 2,
      noteType: '32nd',
      pitch: high,
    ),
    for (var i = 0; i < 8; i++)
      noteEvent(
        voice: 3,
        isHidden: true,
        positionDivisions: 32 + 3 * i,
        durationDivisions: 3,
        noteType: '32nd',
        pitch: i.isEven ? _pitch('G', 5) : high,
      ),
    noteEvent(
      staff: 2,
      voice: 5,
      positionDivisions: 32,
      durationDivisions: 32,
      noteType: 'half',
      pitch: _pitch('F', 3, 1),
    ),
  ];
  return _document(notes);
}

/// A quarter each, an F sharp with each of [kinds]. A null [title] is that of a
/// file without one.
ScoreDocument ornamentsDocument(
  List<OrnamentKind> kinds, {
  String? title = 'Trill',
}) => _document(title: title, [
  for (final (i, kind) in kinds.indexed)
    noteEvent(
      positionDivisions: 16 * i,
      durationDivisions: 16,
      noteType: 'quarter',
      pitch: _pitch('F', 5, 1),
      ornament: fSharpOrnament(kind),
    ),
]);

/// An A, then a small B before a C.
ScoreDocument graceNoteDocument() => _document([
  noteEvent(pitch: const Pitch(step: 'A', octave: 4, alter: 0)),
  noteEvent(
    pitch: const Pitch(step: 'B', octave: 4, alter: 0),
    positionDivisions: 4,
    durationDivisions: 0,
    noteType: 'eighth',
    isGrace: true,
  ),
  noteEvent(
    pitch: const Pitch(step: 'C', octave: 5, alter: 0),
    positionDivisions: 4,
  ),
]);

ScoreDocument _document(List<NoteEvent> notes, {String? title = 'Trill'}) {
  const time = TimeSignature(beats: 4, beatType: 4);
  return ScoreDocument(
    tempoMap: const [
      TempoChange(measureIndex: 0, positionDivisions: 0, quarterBpm: 60),
    ],
    mainTempo: 60,
    instruments: const [],
    playOrder: const [],
    meta: ScoreMeta(title: title, composer: 'Tester'),
    staves: 2,
    attributes: const Attributes(
      divisions: 16,
      keyFifths: 1,
      time: time,
      clefs: [
        Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
        Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: 0),
      ],
    ),
    measures: [
      NotationMeasure(
        repeats: noRepeats,
        index: 0,
        clefs: const [],
        keyFifths: 1,
        time: time,
        minWidth: 500,
        columns: const [],
        directions: const [],
        notes: notes,
      ),
    ],
  );
}

/// The whole of [trillDocument] on one line.
List<System> trillSystems() => [
  System(measures: Uint32List.fromList([0]), staves: 2),
];
