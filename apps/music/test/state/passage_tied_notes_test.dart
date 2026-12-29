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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';

import '../support/notation_fakes.dart';

TimedNote _note(int at, int ms, {int pitch = 76, int staff = 1, int? from}) =>
    TimedNote(
      pitch: pitch,
      startMs: at,
      durationMs: ms,
      staff: staff,
      tieFromMs: from,
      sustainFromMs: from == null && at + ms > 1000 && at < 1000 ? 1000 : null,
    );

/// Three bars of a second. In both hands, the last note of the first bar is
/// held through the second one; the right one into the third.
PlayerData _player({int? from, int? to}) => PlayerData(
  measureStartMs: const [0, 1000, 2000],
  songEndMs: 3000,
  waitMode: true,
  elapsedMs: 1000,
  practiceStartMeasure: from,
  practiceEndMeasure: to,
  notes: [
    _note(0, 500, pitch: 81),
    _note(500, 1700),
    _note(500, 1000, pitch: 57, staff: 2),
    _note(1750, 250, pitch: 73),
  ],
  tieContinuations: [
    _note(1000, 1000, from: 500),
    _note(1000, 500, pitch: 57, staff: 2, from: 500),
    _note(2000, 200, from: 1000),
  ],
);

void main() {
  test('a passage asks for the notes tied over its first bar line', () {
    final passage = _player(from: 1, to: 1);
    expect(passage.onsetPitchesAt(1000), {76, 57});
    expect(passage.expectedKeys, {76, 57});
    final right = passage.visibleNotes.first;
    expect(right.durationMs, 1200, reason: 'to the end of the tied note');
    expect(right.tieFromMs, isNull);
    expect(right.sustainFromMs, 2000);
    expect(passage.visibleNotes.map((n) => n.startMs), [1000, 1000, 1750]);
    // Drawn once, as notes to play.
    expect(passage.visibleTieContinuations, isEmpty);
  });

  test('ties inside the passage stay held', () {
    final passage = _player(from: 1, to: 2);
    expect(passage.onsetPitchesAt(2000), isEmpty);
    expect(passage.visibleTieContinuations.single.startMs, 2000);
  });

  test('only the hand that plays', () {
    final passage = _player(from: 1, to: 1).copyWith(selectedHands: Hand.left);
    expect(passage.onsetPitchesAt(1000), {57});
  });

  test('the whole piece, or a passage from its start, keeps its ties', () {
    for (final player in [_player(), _player(from: 0, to: 1)]) {
      expect(player.onsetPitchesAt(1000), isEmpty);
      expect(player.visibleNotes, hasLength(4));
    }
  });

  test(
    'from a written score, at a tempo that does not fall on a round time',
    () {
      const tied = Pitch(step: 'E', octave: 5, alter: 0);
      NotationMeasure bar(int index, NoteEvent note) => NotationMeasure(
        repeats: noRepeats,
        index: index,
        clefs: const [],
        keyFifths: 0,
        time: const TimeSignature(beats: 4, beatType: 4),
        minWidth: 100,
        columns: const [],
        directions: const [],
        notes: [note],
      );
      final score = sampleFourMeasureDocument();
      final played = notationToTimedNotes(
        ScoreDocument(
          tempoMap: steadyTempo(98),
          mainTempo: 98,
          instruments: const [],
          playOrder: const [],
          meta: score.meta,
          staves: 1,
          attributes: score.attributes,
          measures: [
            bar(
              0,
              noteEvent(pitch: tied, durationDivisions: 16, tieStart: true),
            ),
            bar(
              1,
              noteEvent(pitch: tied, durationDivisions: 16, tieStop: true),
            ),
            bar(2, noteEvent(pitch: tied, durationDivisions: 16)),
          ],
        ),
      );
      final passage = PlayerData(
        notes: played.notes,
        tieContinuations: played.tieContinuations,
        measureStartMs: played.measureStartMs,
        songEndMs: played.songEndMs,
        waitMode: true,
        practiceStartMeasure: 1,
        practiceEndMeasure: 1,
      );
      expect(passage.onsetPitchesAt(passage.startMs), {76});
      expect(passage.visibleNotes, hasLength(1));
    },
  );
}
