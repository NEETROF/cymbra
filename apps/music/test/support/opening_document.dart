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

/// Two bars for both hands: a chord of [low] opens the left hand, [high] is the
/// highest note of the right one.
ScoreDocument openingDocument({
  List<Pitch> low = const [Pitch(step: 'A', octave: 3, alter: 0)],
  Pitch high = const Pitch(step: 'A', octave: 5, alter: 0),
}) {
  const time = TimeSignature(beats: 4, beatType: 4);
  Pitch p(String step, int octave) =>
      Pitch(step: step, octave: octave, alter: 0);
  final right = [p('G', 5), p('E', 5), p('D', 5), high];
  final left = [p('C', 4), p('E', 3), p('G', 3)];
  return ScoreDocument(
    tempoMap: [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Sample', composer: 'Tester'),
    staves: 2,
    attributes: const Attributes(
      divisions: 4,
      clefs: [
        Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
        Clef(staff: 2, sign: ClefSign.f, line: 4, positionDivisions: 0),
      ],
      keyFifths: 3,
      time: time,
    ),
    measures: [
      for (var bar = 0; bar < 4; bar++)
        NotationMeasure(
          repeats: noRepeats,
          index: bar,
          clefs: const [],
          keyFifths: 3,
          time: time,
          minWidth: 120,
          columns: const [],
          directions: const [],
          notes: [
            for (final (i, pitch) in right.indexed)
              if (bar > 0 || i > 0)
                noteEvent(pitch: pitch, positionDivisions: i * 4),
            for (final (i, pitch) in low.indexed)
              noteEvent(staff: 2, pitch: pitch, isChord: i > 0),
            for (final (i, pitch) in left.indexed)
              noteEvent(staff: 2, pitch: pitch, positionDivisions: (i + 1) * 4),
          ],
        ),
    ],
  );
}
