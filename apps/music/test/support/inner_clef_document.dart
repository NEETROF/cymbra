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

/// The columns the engine gives a bar of the document: one per beat, with room
/// for the clefs written inside the bar and for the accidental of beat 3.
List<OnsetColumn> _columns(List<Clef> clefs, String? accidentalOnBeat3) {
  var x = 1.0;
  return [
    for (var position = 0; position <= 16; position += 4)
      OnsetColumn(
        positionDivisions: position,
        minX: position == 0
            ? x
            : x += clefs.any((c) => c.positionDivisions == position)
                  ? (position == 16
                        ? 1.8
                        : position == 8 && accidentalOnBeat3 != null
                        ? 5.14
                        : 3.64)
                  : position == 8 && accidentalOnBeat3 != null
                  ? 2.93
                  : 1.6,
      ),
  ];
}

/// Two 4/4 bars whose left hand plays C4 on every beat, starting in bass clef.
/// [firstBarClefs] and [secondBarClefs] are the staff-2 changes to write;
/// [playOrder] is the engine-resolved order when the score repeats.
ScoreDocument innerClefDocument({
  List<Clef> firstBarClefs = const [],
  List<Clef> secondBarClefs = const [],
  String? accidentalOnBeat3,
  List<PlayedMeasure> playOrder = const [],
}) {
  NotationMeasure bar(int index, List<Clef> clefs) => NotationMeasure(
    repeats: noRepeats,
    index: index,
    clefs: clefs,
    keyFifths: 0,
    time: const TimeSignature(beats: 4, beatType: 4),
    minWidth: 200,
    columns: _columns(clefs, accidentalOnBeat3),
    directions: const [],
    notes: [
      for (var beat = 0; beat < 4; beat++) ...[
        noteEvent(
          positionDivisions: beat * 4,
          pitch: const Pitch(step: 'B', octave: 4, alter: 0),
        ),
        noteEvent(
          staff: 2,
          voice: 5,
          positionDivisions: beat * 4,
          pitch: const Pitch(step: 'C', octave: 4, alter: 0),
          accidental: beat == 2 ? accidentalOnBeat3 : null,
        ),
      ],
    ],
  );
  return ScoreDocument(
    tempoMap: [],
    instruments: const [],
    playOrder: playOrder,
    meta: const ScoreMeta(title: 'InnerClef', composer: 'Tester'),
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
    measures: [bar(0, firstBarClefs), bar(1, secondBarClefs)],
  );
}

/// A treble clef for the left hand at [position].
Clef leftTreble(int position) =>
    Clef(staff: 2, sign: ClefSign.g, line: 2, positionDivisions: position);

/// A bass clef for the left hand at [position].
Clef leftBass(int position) =>
    Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: position);
