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

import 'package:music/src/rust/api/musicxml.dart' show BeamState;
import 'package:music/state/drum_kit.dart' show kKickPieceId;
import 'package:music/state/player_data.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/widgets/run_step_view.dart';

import 'played_samples.dart';
import 'run_fixtures.dart';

/// The ends of a piece that change something, as drawn.
enum StepRun { placeFreed, mastered, oneHand, noKick }

typedef StepSample = ({RunReview run, SummaryStep step});

const _beat = 500;

typedef _Note = (double beat, int pitch, double quarters, BeamState? beam);

ReplayScore _opening(
  int beats,
  int fifths,
  List<_Note> right, {
  List<_Note> left = const [],
  List<double> rests = const [],
}) => ReplayScore(
  notes: [
    for (final (hand, notes) in [(1, right), (2, left)])
      for (final (beat, pitch, quarters, beam) in notes)
        TimedNote(
          pitch: pitch,
          startMs: (beat * _beat).round(),
          durationMs: (quarters * _beat).round(),
          staff: hand,
          voice: hand == 1 ? 1 : 5,
          clefSign: hand == 1 ? 'G' : 'F',
          clefLine: hand == 1 ? 2 : 4,
          quarters: quarters,
          noteType: quarters == 1 ? 'quarter' : 'eighth',
          beams: [?beam],
        ),
  ],
  rests: [
    for (final beat in rests)
      TimedRest(
        startMs: (beat * _beat).round(),
        durationMs: _beat,
        staff: 1,
        noteType: 'quarter',
        quarters: 1,
      ),
  ],
  bpm: 120,
  songEndMs: 3.0 * beats * _beat,
  keyFifths: fifths,
  beats: beats,
  beatType: 4,
  measureStartMs: [for (var m = 0; m < 3; m++) m * beats * _beat],
);

const _begin = BeamState.begin, _go = BeamState.continue_, _end = BeamState.end;

final _gymnopedie = _opening(
  3,
  2,
  const [
    (1, 78, 1, null), (2, 81, 1, null), (3, 79, 1, null), (4, 78, 1, null), //
    (5, 73, 1, null), (6, 71, 1, null), (7, 73, 1, null), (8, 74, 1, null),
  ],
  rests: const [0],
);

final _minuet = _opening(3, 1, const [
  (0, 74, 1, null), (1, 67, .5, _begin), (1.5, 69, .5, _go), //
  (2, 71, .5, _go), (2.5, 72, .5, _end), (3, 74, 1, null), (4, 67, 1, null),
  (5, 67, 1, null), (6, 76, 1, null), (7, 72, .5, _begin), (7.5, 74, .5, _go),
  (8, 76, .5, _go), (8.5, 78, .5, _end),
]);

final _arabesque = _opening(
  4,
  4,
  const [
    (1, 71, .5, _begin), (1.5, 73, .5, _go), (2, 76, .5, _go), //
    (2.5, 78, .5, _end), (5, 71, .5, _begin), (5.5, 73, .5, _go),
    (6, 76, .5, _go), (6.5, 78, .5, _end),
  ],
  left: const [
    (0, 45, .5, _begin), (.5, 52, .5, _end), (3, 57, .5, _begin), //
    (3.5, 52, .5, _end), (4, 44, .5, _begin), (4.5, 52, .5, _end),
    (7, 56, .5, _begin), (7.5, 52, .5, _end),
  ],
);

StepSample stepRun(StepRun kind) {
  final drums = kind == StepRun.noKick;
  final (title, hands, score, before) = switch (kind) {
    StepRun.placeFreed => ('Gymnopédie n° 1', 'both', 64.0, 52),
    StepRun.mastered => ('Menuet en sol', 'both', 91.0, 78),
    StepRun.oneHand => ('Arabesque n° 1', 'right', 85.0, 45),
    StepRun.noKick => ('Groove ouvert', 'both', 85.0, 48),
  };
  final base = drums
      ? drumRun(DrumRun.passage)
      : pianoRun(kind == StepRun.placeFreed ? PianoRun.slow : PianoRun.passage);
  final review = RunReview.of(
    base.score,
    SessionResult.fromJson({
      ...base.result.toJson(),
      'title': title,
      'hands': hands,
    }),
  );
  final piece = playedSample(title, playedNow, [
    before,
  ], holds: kind != StepRun.mastered);
  final run = RunCount(
    score: score,
    part: switch (kind) {
      StepRun.oneHand => (hand: 'right', muted: const {}),
      StepRun.noKick => (hand: null, muted: const {kKickPieceId}),
      _ => null,
    },
    atSpeed: kind != StepRun.placeFreed,
    withoutWait: true,
  );
  return (
    run: review,
    step: (
      step: runStepOf(piece, run, (free: 60, mastered: 90))!,
      piece: piece,
      opening: switch (kind) {
        StepRun.placeFreed => _gymnopedie,
        StepRun.mastered => _minuet,
        StepRun.oneHand => _arabesque,
        StepRun.noKick => review.score,
      },
    ),
  );
}
