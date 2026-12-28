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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../courses/course_manifest.dart';
import '../services/connectivity_service.dart';
import '../services/course_catalog_service.dart';
import '../services/offline_score_cache.dart';
import 'course_completion_notifier.dart';
import 'drum_input_mapping_notifier.dart';
import 'drum_kit.dart';
import 'instrument_context.dart';
import 'now_provider.dart';
import 'play_activity_notifier.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';
import 'session_notifier.dart';

part 'home_pieces.g.dart';

/// The included pieces of the current instrument that were not played yet,
/// easiest first then shortest (change: restyle-music-app). The order is that of
/// the bundled list: it depends on no player, date or network.
@riverpod
Future<List<CatalogEntry>> piecesToDiscover(Ref ref) async {
  final drums =
      ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
  final included = ref.watch(scoreCatalogProvider);
  final played = await ref.watch(recentPiecesOfInstrumentProvider.future);
  final ids = {for (final piece in played) piece.entry.id};
  return [
    for (final entry in included)
      if ((entry.instrument == ScoreInstrument.percussion) == drums &&
          !ids.contains(entry.id))
        entry,
  ];
}

/// The played pieces that cannot be opened now: offline, and not kept on the
/// device. Empty when online.
@riverpod
Future<Set<String>> unreachablePieces(Ref ref) async {
  final online = ref.watch(isOnlineNowProvider).valueOrNull ?? true;
  if (online) return const {};
  final cache = ref.watch(offlineScoreCacheProvider);
  final played = await ref.watch(recentPiecesOfInstrumentProvider.future);
  return {
    for (final PlayedPiece(:entry) in played)
      if (offlineCacheKeyFor(entry) case final key? when !await cache.has(key))
        entry.id,
  };
}

/// The days played this week, from 1 for Monday to 7: those the server knows,
/// and those of this device, which a guest or a player offline has alone.
@riverpod
Set<int> playedDaysOfWeek(Ref ref) {
  final now = ref.watch(nowFnProvider)();
  final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
  final userId = ref.watch(currentUserIdProvider);
  final days = [
    if (userId != null)
      ...?ref
          .watch(playActivityProvider(userId))
          .valueOrNull
          ?.days
          .map((day) => day.day),
    ...?ref
        .watch(recentPiecesProvider)
        .valueOrNull
        ?.map((piece) => piece.playedAt),
  ];
  return {
    for (final day in days)
      if (!day.isBefore(monday)) day.weekday,
  };
}

/// How many pads and cymbals the connected kit has, null while it was not set
/// up: nothing tells it before.
@riverpod
int? connectedKitPieces(Ref ref) {
  final pieces = {
    for (final id in ref.watch(activeDrumMappingProvider).byPiece.keys)
      if (canonicalGmOfPiece(id) case final gm?) drumPieceIdOf(gm),
  };
  return pieces.isEmpty ? null : pieces.length;
}

/// Where the player is on the learning path.
enum PathStep {
  /// No lesson was done yet.
  first,
  next,

  /// Every lesson was done.
  finished,
}

/// The lesson to go on with, and how far its block is.
typedef NextLesson = ({
  CourseListing lesson,
  int done,
  int total,
  PathStep step,
});

/// The next piano lesson: the first one not done, or the last one when all are.
/// Null while no lesson is known, such as for a guest who never
/// received them.
@riverpod
NextLesson? nextLesson(Ref ref) {
  final stored = ref.watch(storedCoursesProvider).valueOrNull;
  final received = ref.watch(canUseOnlineServicesProvider)
      ? ref.watch(coursesProvider).valueOrNull
      : null;
  final lessons = [
    for (final lesson in received ?? stored ?? const <CourseListing>[])
      if (lesson.instrument case 'piano' || 'keyboard') lesson,
  ];
  if (lessons.isEmpty) return null;
  final completed = ref.watch(
    courseCompletionProvider.select((state) => state.completed),
  );
  bool isDone(CourseListing lesson) => completed.contains(lesson.id);
  final next = lessons.firstWhere(
    (lesson) => !isDone(lesson),
    orElse: () => lessons.last,
  );
  final block = lessons.where(
    (lesson) => lesson.unit == next.unit && lesson.level == next.level,
  );
  return (
    lesson: next,
    done: block.where(isDone).length,
    total: block.length,
    step: isDone(next)
        ? PathStep.finished
        : lessons.any(isDone)
        ? PathStep.next
        : PathStep.first,
  );
}
