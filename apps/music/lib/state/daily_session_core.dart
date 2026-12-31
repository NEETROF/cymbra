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

/// Today's session (change: add-music-daily-session): which activities make the
/// day. Pure rules, with nothing of the app around them.
library;

import 'dart:math' as math;

enum ActivityKind {
  /// The next lesson of the path.
  lesson,

  /// A piece in progress.
  piece,

  /// An exercise of a lesson already done.
  review,
}

/// Something done on a [day] of the player, at [at] (epoch ms). [id] is that of
/// the lesson or of the piece, the same on every device.
typedef DoneActivity = ({ActivityKind kind, String id, String day, int at});

/// How many activities make a day, chosen at `changedAt` (epoch ms).
typedef GoalChoice = ({int activities, int changedAt});

/// Where the learning path starts: at the lesson `lessonId`, answered at `placedAt`
/// (epoch ms). An empty id is the first lesson, chosen without the placement test.
typedef PathPlacement = ({String lessonId, int placedAt});

/// What the server knows of a day, and of where the path starts.
typedef DayRecord = ({
  List<DoneActivity> done,
  GoalChoice? goal,
  PathPlacement? placement,
});

/// One activity of the session.
typedef PlannedActivity = ({ActivityKind kind, String id, bool done});

const int leastGoal = 1;
const int usualGoal = 2;
const int mostGoal = 3;

/// Activities proposed in a day, whatever the goal.
const int activitiesOfDay = 3;

/// Played this long in a day, a piece counts without being played to its end.
const Duration enoughPractice = Duration(minutes: 3);

/// How much of [enoughPractice] a piece [played] for that long has, 0 to 1.
double shareOfPractice(Duration played) =>
    (played.inMilliseconds / enoughPractice.inMilliseconds).clamp(0, 1);

/// Whole minutes still to play, one at least.
int minutesLeft(Duration played) =>
    math.max(1, ((enoughPractice - played).inSeconds / 60).ceil());

/// The day of the player at [now], as `2026-12-31`.
String localDayOf(DateTime now) =>
    '${now.year.toString().padLeft(4, '0')}-'
    '${now.month.toString().padLeft(2, '0')}-'
    '${now.day.toString().padLeft(2, '0')}';

/// A number that grows by one each [day], whatever the clock changes.
int dayNumber(String day) =>
    DateTime.parse('${day}T00:00:00Z').millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// The lessons whose exercises can be done again today, the first one first: those
/// of the last block done, else those done so far. Never one of today: it would
/// take the place of another activity the moment it is finished.
///
/// [blocks] has the lessons of each block of the path, in order. The choice turns
/// with the day, and is the same on every device.
List<String> reviewsOf({
  required List<List<String>> blocks,
  required Set<String> doneBefore,
  required String day,
}) {
  final whole = blocks.where(
    (block) => block.isNotEmpty && block.every(doneBefore.contains),
  );
  final from = whole.isNotEmpty
      ? whole.last
      : [
          for (final block in blocks)
            for (final id in block)
              if (doneBefore.contains(id)) id,
        ];
  if (from.isEmpty) return const [];
  final first = dayNumber(day) % from.length;
  return [...from.skip(first), ...from.take(first)];
}

/// The activities of the day: a lesson, a piece and a review; two pieces and a
/// review once every lesson is done. Where one is missing, another kind takes its
/// place, a lesson first.
///
/// What was [done] today keeps its place, so the session does not change while it
/// is played. [lessons], [pieces] and [reviews] are what is left to propose, in
/// order; [reviews] is null while they are not known, and the review is then left
/// out rather than replaced.
List<PlannedActivity> composeDay({
  required List<DoneActivity> done,
  required List<String> lessons,
  required List<String> pieces,
  required List<String>? reviews,
}) {
  List<PlannedActivity> queueOf(ActivityKind kind, List<String> left) {
    final today = {
      for (final a in done)
        if (a.kind == kind) a.id,
    };
    return [
      for (final id in today) (kind: kind, id: id, done: true),
      for (final id in left)
        if (!today.contains(id)) (kind: kind, id: id, done: false),
    ];
  }

  final queues = {
    ActivityKind.lesson: queueOf(ActivityKind.lesson, lessons),
    ActivityKind.piece: queueOf(ActivityKind.piece, pieces),
    ActivityKind.review: queueOf(ActivityKind.review, reviews ?? const []),
  };
  final wanted = [
    queues[ActivityKind.lesson]!.isEmpty
        ? ActivityKind.piece
        : ActivityKind.lesson,
    ActivityKind.piece,
    ActivityKind.review,
  ];
  // Each kind takes its own places first, then fills those left empty.
  final places = <PlannedActivity?>[
    for (final kind in wanted)
      queues[kind]!.isEmpty ? null : queues[kind]!.removeAt(0),
  ];
  for (var i = 0; i < places.length; i++) {
    if (places[i] != null) continue;
    if (wanted[i] == ActivityKind.review && reviews == null) continue;
    for (final kind in ActivityKind.values) {
      // The place of the review is not known yet: nothing else takes one.
      if (queues[kind]!.isEmpty) continue;
      places[i] = queues[kind]!.removeAt(0);
      break;
    }
  }
  return [for (final place in places) ?place];
}
