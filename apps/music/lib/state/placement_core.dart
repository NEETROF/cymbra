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
/// The placement test of the learning path (change: add-music-placement-test):
/// what it asks, and where it makes the player start. Pure rules, with nothing of
/// the app around them.
library;

import '../courses/lesson_pitch.dart';
import '../courses/lesson_rhythm.dart';
import 'note_label.dart' show NoteFigure;

/// The test never lasts longer.
const Duration placementTime = Duration(minutes: 2);

/// Mistakes that do not fail an exercise.
const int forgivenMistakes = 1;

/// What an exercise asks for.
enum PlacementAsk { notes, rhythm, hands, signs }

/// Notes to play at once, one for each staff.
typedef PlacementChord = Map<LessonClef, LessonPitch>;

/// One exercise. It tells whether the player knows the [unit] of the path.
class PlacementExercise {
  const PlacementExercise._(
    this.unit,
    this.ask, {
    this.chords = const [],
    this.rhythm = const [],
  });

  factory PlacementExercise._notes(
    String unit,
    PlacementAsk ask,
    String treble, [
    String bass = '',
  ]) {
    final low = bass.split(' ');
    return PlacementExercise._(
      unit,
      ask,
      chords: [
        for (final (i, note) in treble.split(' ').indexed)
          {
            LessonClef.treble: LessonPitch.parse(note)!,
            if (bass.isNotEmpty) LessonClef.bass: LessonPitch.parse(low[i])!,
          },
      ],
    );
  }

  /// Slug of the unit.
  final String unit;
  final PlacementAsk ask;

  /// What to play, one after the other. Empty for [PlacementAsk.rhythm].
  final List<PlacementChord> chords;

  /// What to tap, in four beats.
  final List<RhythmFigure> rhythm;
}

const _quarter = RhythmFigure(NoteFigure.quarter);
const _eighth = RhythmFigure(NoteFigure.eighth);

/// The exercises, one for each of the first units of the path.
final List<PlacementExercise> placementExercises = [
  PlacementExercise._notes('u1', PlacementAsk.notes, 'E4 G4 D4 F4'),
  const PlacementExercise._(
    'u2',
    PlacementAsk.rhythm,
    rhythm: [_quarter, _quarter, RhythmFigure(NoteFigure.half)],
  ),
  PlacementExercise._notes('u3', PlacementAsk.notes, 'C5 A4 E5 B4'),
  PlacementExercise._notes('u4', PlacementAsk.hands, 'E4 D4 C4', 'C3 G3 C3'),
  const PlacementExercise._(
    'u5',
    PlacementAsk.rhythm,
    rhythm: [_quarter, _eighth, _eighth, _quarter, _quarter],
  ),
  PlacementExercise._notes('u6', PlacementAsk.signs, 'G4 F#4 G4 Bb4'),
];

/// Rank of the unit to start at once [answers] are given, or null while the test
/// goes on. The first failure decides, whatever comes after it.
int? unitToStartAt(List<bool> answers, {bool timeIsUp = false}) {
  final [..., beforeLast, last] = [true, true, ...answers];
  final isOver =
      timeIsUp ||
      answers.length == placementExercises.length ||
      (!beforeLast && !last);
  if (!isOver) return null;
  final failed = answers.indexOf(false);
  return failed < 0 ? answers.length : failed;
}
