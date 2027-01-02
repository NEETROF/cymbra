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
import 'package:music/courses/lesson_pitch.dart';
import 'package:music/state/placement_core.dart';

void main() {
  test('one exercise for each of the first six units, in order', () {
    expect(
      [for (final e in placementExercises) e.unit],
      ['u1', 'u2', 'u3', 'u4', 'u5', 'u6'],
    );
    for (final exercise in placementExercises) {
      expect(
        exercise.chords.isEmpty,
        exercise.ask == PlacementAsk.rhythm,
        reason: exercise.unit,
      );
      expect(exercise.rhythm.isEmpty, exercise.ask != PlacementAsk.rhythm);
    }
    final hands = placementExercises[3];
    expect(
      [for (final c in hands.chords) c[LessonClef.treble]!.midi],
      [64, 62, 60],
    );
    expect(
      [for (final c in hands.chords) c[LessonClef.bass]!.midi],
      [48, 55, 48],
    );
  });

  test('goes on until six answers or two failures in a row', () {
    expect(unitToStartAt(const []), isNull);
    expect(unitToStartAt(const [false]), isNull);
    expect(unitToStartAt(const [true, false, true, false]), isNull);
    expect(unitToStartAt(const [true, false, false]), 1);
    expect(unitToStartAt(const [false, false]), 0);
  });

  test('the first failure decides, whatever comes after', () {
    expect(unitToStartAt(const [true, true, false, true, true, true]), 2);
    expect(unitToStartAt(const [true, true, true, true, true, false]), 5);
  });

  test('six exercises passed lead to the unit after them', () {
    expect(unitToStartAt(List.filled(6, true)), 6);
  });

  test('time up places by what was passed', () {
    expect(unitToStartAt(const [], timeIsUp: true), 0);
    expect(unitToStartAt(const [true, true], timeIsUp: true), 2);
    expect(unitToStartAt(const [true, false, true], timeIsUp: true), 1);
  });
}
