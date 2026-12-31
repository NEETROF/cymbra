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
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../courses/course_manifest.dart';
import '../services/course_catalog_service.dart';
import 'course_completion_notifier.dart';
import 'daily_session_core.dart';
import 'home_pieces.dart';
import 'instrument_context.dart';
import 'player_notifier.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';
import 'today_ledger.dart';

part 'daily_session.freezed.dart';
part 'daily_session.g.dart';

/// One activity of today's session, with what it opens.
@freezed
sealed class SessionActivity with _$SessionActivity {
  const SessionActivity._();

  const factory SessionActivity.lesson({
    required CourseListing lesson,
    required bool done,
  }) = LessonActivity;

  const factory SessionActivity.piece({
    required PlayedPiece piece,
    required bool done,
  }) = PieceActivity;

  /// An exercise of a [lesson] already done.
  const factory SessionActivity.review({
    required CourseListing lesson,
    required bool done,
  }) = ReviewActivity;

  /// Tells it from the others of the day.
  String get id => switch (this) {
    LessonActivity(:final lesson) => 'lesson:${lesson.id}',
    PieceActivity(:final piece) => 'piece:${sessionPieceId(piece.entry)}',
    ReviewActivity(:final lesson) => 'review:${lesson.id}',
  };
}

/// Today's session (change: add-music-daily-session).
@freezed
abstract class DailySession with _$DailySession {
  const DailySession._();

  const factory DailySession({
    required List<SessionActivity> activities,

    /// How many of them make a day.
    required int goal,
  }) = _DailySession;

  /// Done today, as counted towards the [goal].
  int get done {
    final done = activities.where((a) => a.done).length;
    return done > goal ? goal : done;
  }

  bool get isReached => done >= goal;

  /// What is still proposed, once the goal is reached too.
  List<SessionActivity> get left => [
    for (final a in activities)
      if (!a.done) a,
  ];
}

/// The id of a piece in the session, the same on every device of the account.
String sessionPieceId(CatalogEntry entry) => pieceIdentityOf(entry, null);

/// Whether [block] is an exercise that can be done again on its own.
bool isExercise(CourseBlock block) => switch (block) {
  ReadPlayBlock() ||
  NameNoteBlock() ||
  PlaceNoteBlock() ||
  RhythmTapBlock() ||
  EarChoiceBlock() ||
  BuildChordBlock() => true,
  _ => false,
};

/// The exercise of [blocks] to do again on [day]: it turns with the day, and is
/// the same on every device. Null when there is none.
CourseBlock? exerciseOfDay(List<CourseBlock> blocks, String day) {
  final exercises = blocks.where(isExercise).toList();
  return exercises.isEmpty
      ? null
      : exercises[dayNumber(day) ~/ 7 % exercises.length];
}

/// The piano pieces in progress that can be opened now: the easiest first, then the
/// shortest. A day must not start with the longest one because it was played last.
@riverpod
List<PlayedPiece> piecesOfSession(Ref ref) {
  final unreachable =
      ref.watch(unreachablePiecesProvider).valueOrNull ?? const <String>{};
  final pieces = [
    for (final piece
        in ref.watch(recentPiecesProvider).valueOrNull ?? const <PlayedPiece>[])
      if (piece.instrument == AppInstrument.keyboard &&
          piece.holdsPlace &&
          !unreachable.contains(piece.entry.id))
        piece,
  ];
  // A length that is not known goes last.
  int lengthOf(PlayedPiece piece) => piece.entry.measureCount ?? 1 << 30;
  final latest = {for (final (i, piece) in pieces.indexed) piece: i};
  return pieces..sort((a, b) {
    for (final order in [
      a.entry.level.index.compareTo(b.entry.level.index),
      lengthOf(a).compareTo(lengthOf(b)),
    ]) {
      if (order != 0) return order;
    }
    return latest[a]!.compareTo(latest[b]!);
  });
}

/// The lessons with an exercise to do again today, as many as the session needs,
/// without those already reviewed.
@riverpod
Future<List<CourseListing>> reviewsOfSession(Ref ref) async {
  final lessons = ref.watch(pianoLessonsProvider);
  final completed = ref.watch(
    courseCompletionProvider.select((s) => s.completed),
  );
  final today = ref.watch(todayLedgerProvider.select((s) => s.done));
  final day = ref.watch(localDayProvider);
  final pieces = ref.watch(piecesOfSessionProvider);
  Set<String> doneToday(ActivityKind kind) => {
    for (final a in today)
      if (a.kind == kind) a.id,
  };
  final doneBefore = completed.difference(doneToday(ActivityKind.lesson));
  final reviewed = doneToday(ActivityKind.review);
  final byId = {for (final lesson in lessons) lesson.id: lesson};
  final blocks = <String, List<String>>{};
  for (final lesson in lessons) {
    (blocks['${lesson.level}/${lesson.unit}'] ??= []).add(lesson.id);
  }
  final left = lessons.where((l) => !completed.contains(l.id)).length;
  final needed = (activitiesOfDay - left - pieces.length).clamp(
    1,
    activitiesOfDay,
  );
  final reviews = <CourseListing>[];
  for (final id in reviewsOf(
    blocks: blocks.values.toList(),
    doneBefore: doneBefore,
    day: day,
  )) {
    if (reviews.length == needed) break;
    if (reviewed.contains(id)) continue;
    // One that plays pieces, or that cannot be read now, has none.
    final manifest = await ref.watch(courseManifestProvider(id).future);
    if (manifest?.blocks.any(isExercise) ?? false) reviews.add(byId[id]!);
  }
  return reviews;
}

/// Today's session: what is proposed, and what was done. Null while it is not
/// known, or when there is nothing to propose.
@riverpod
DailySession? dailySession(Ref ref) {
  final ledger = ref.watch(todayLedgerProvider);
  final progress = ref.watch(courseCompletionProvider);
  final lessons = {
    for (final lesson in ref.watch(pianoLessonsProvider)) lesson.id: lesson,
  };
  if (!ledger.loaded || !progress.loaded || lessons.isEmpty) return null;
  final played = ref.watch(recentPiecesProvider).valueOrNull ?? const [];
  final inProgress = ref.watch(piecesOfSessionProvider);
  final reviews = ref.watch(reviewsOfSessionProvider);

  PlayedPiece? pieceOf(String id) => played
      .where((p) => sessionPieceId(p.entry) == id || p.isAnyOf({id}))
      .firstOrNull;
  final planned = composeDay(
    done: [
      for (final a in ledger.done)
        // What this device does not know yet, done on another one, is left out.
        if (a.kind == ActivityKind.piece)
          if (pieceOf(a.id) case final piece?)
            // One name for a piece known under several.
            (
              kind: a.kind,
              id: sessionPieceId(piece.entry),
              day: a.day,
              at: a.at,
            )
          else
            ...[]
        else if (lessons.containsKey(a.id))
          a,
    ],
    lessons: [
      for (final id in lessons.keys)
        if (!progress.completed.contains(id)) id,
    ],
    pieces: [for (final p in inProgress) sessionPieceId(p.entry)],
    reviews: reviews.hasError
        ? const []
        : reviews.valueOrNull?.map((lesson) => lesson.id).toList(),
  );
  if (planned.isEmpty) return null;
  return DailySession(
    // Never more than there is to do.
    goal: reviews.isLoading || ledger.activities < planned.length
        ? ledger.activities
        : planned.length,
    activities: [
      for (final (:kind, :id, :done) in planned)
        switch (kind) {
          ActivityKind.lesson => SessionActivity.lesson(
            lesson: lessons[id]!,
            done: done,
          ),
          ActivityKind.piece => SessionActivity.piece(
            piece: pieceOf(id)!,
            done: done,
          ),
          ActivityKind.review => SessionActivity.review(
            lesson: lessons[id]!,
            done: done,
          ),
        },
    ],
  );
}

/// How long the piece of today's session that is on the stand was played, and
/// whether it is done. Null for any other piece, and in a lesson.
@riverpod
({Duration played, bool done})? piecePractice(Ref ref) {
  final entry = ref.watch(selectedScoreProvider);
  if (entry == null ||
      ref.watch(playerProvider.select((d) => d.lessonContext != null))) {
    return null;
  }
  bool isIt(PlayedPiece piece) => piece.isAnyOf({entry.id});
  // The session is not composed for a piece that cannot be in it.
  final played = ref.watch(recentPiecesProvider).valueOrNull ?? const [];
  if (!played.any(isIt)) return null;
  final activity = ref
      .watch(dailySessionProvider)
      ?.activities
      .whereType<PieceActivity>()
      .where((a) => isIt(a.piece))
      .firstOrNull;
  if (activity == null) return null;
  final id = sessionPieceId(activity.piece.entry);
  return (
    played: ref.watch(todayLedgerProvider.select((s) => s.practiceOf(id))),
    done: activity.done,
  );
}
