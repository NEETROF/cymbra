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
import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../courses/course_manifest.dart';
import 'course_completion_notifier.dart';
import 'home_pieces.dart';
import 'placement_core.dart';
import 'today_ledger.dart';

part 'path_placement.freezed.dart';
part 'path_placement.g.dart';

/// The lessons before the one the path starts at, that are not done: already
/// acquired (change: add-music-placement-test).
@riverpod
Set<String> acquiredLessons(Ref ref) {
  final from = ref.watch(
    todayLedgerProvider.select((s) => s.placement?.lessonId),
  );
  final before = ref.watch(pianoLessonsProvider).map((l) => l.id).toList();
  final rank = before.indexOf(from ?? '');
  if (rank <= 0) return const {};
  final completed = ref.watch(
    courseCompletionProvider.select((s) => s.completed),
  );
  return before.take(rank).toSet().difference(completed);
}

/// The lessons still to do, in the order of the path: neither done nor acquired.
/// Whatever proposes a lesson takes it from here.
@riverpod
List<CourseListing> lessonsLeft(Ref ref) {
  final completed = ref.watch(
    courseCompletionProvider.select((s) => s.completed),
  );
  final acquired = ref.watch(acquiredLessonsProvider);
  return [
    for (final lesson in ref.watch(pianoLessonsProvider))
      if (!completed.contains(lesson.id) && !acquired.contains(lesson.id))
        lesson,
  ];
}

/// Where the test can make the player start: the first lesson of each unit it
/// asks about, then that of the next unit. Null when the path is another one than
/// the test was made for.
@riverpod
List<CourseListing>? placementStarts(Ref ref) {
  final firsts = <String, CourseListing>{};
  for (final lesson in ref.watch(pianoLessonsProvider)) {
    firsts.putIfAbsent(lesson.unit, () => lesson);
  }
  final asked = [for (final exercise in placementExercises) exercise.unit];
  final units = firsts.keys.take(asked.length + 1).toList();
  if (units.length <= asked.length ||
      !listEquals(units.take(asked.length).toList(), asked)) {
    return null;
  }
  return [for (final unit in units) firsts[unit]!];
}

/// Whether to ask the player if they already play: once, and never to someone who
/// did a lesson.
@riverpod
bool placementOffered(Ref ref) {
  final ledger = ref.watch(todayLedgerProvider);
  final progress = ref.watch(courseCompletionProvider);
  return ledger.loaded &&
      ledger.settled &&
      ledger.placement == null &&
      progress.loaded &&
      progress.completed.isEmpty &&
      ref.watch(placementStartsProvider) != null;
}

/// The test under way.
@freezed
abstract class PlacementRun with _$PlacementRun {
  const PlacementRun._();

  const factory PlacementRun({
    /// See [placementStarts].
    required List<CourseListing> starts,

    /// Whether each exercise so far was passed.
    @Default(<bool>[]) List<bool> answers,

    /// Rank in [starts] of the lesson found, or null while the test goes on.
    int? found,
  }) = _PlacementRun;

  /// The exercise to do now, while the test goes on.
  PlacementExercise get exercise => placementExercises[answers.length];
}

/// Runs the placement test. Its result is kept as soon as it is known; left
/// before, it changes nothing.
@riverpod
class PlacementTest extends _$PlacementTest {
  late Timer _limit;

  @override
  PlacementRun build() {
    _limit = Timer(placementTime, () => _goOn(state.answers, timeIsUp: true));
    ref.onDispose(() => _limit.cancel());
    // Read once: the test does not start again when the lessons are refreshed.
    return PlacementRun(starts: ref.read(placementStartsProvider) ?? const []);
  }

  /// The exercise under way is over.
  void answer({required bool passed}) {
    if (state.found == null) _goOn([...state.answers, passed]);
  }

  void _goOn(List<bool> answers, {bool timeIsUp = false}) {
    final found = unitToStartAt(answers, timeIsUp: timeIsUp);
    state = state.copyWith(answers: answers, found: found);
    if (found == null) return;
    _limit.cancel();
    unawaited(
      ref.read(todayLedgerProvider.notifier).place(state.starts[found].id),
    );
  }
}
