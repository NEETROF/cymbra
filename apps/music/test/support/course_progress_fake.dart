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

import 'package:music/services/course_catalog_service.dart';

/// A server that keeps the progress of the lessons, and what it was sent. By hand:
/// what is sent changes what is read next.
class FakeCourseProgress implements CourseProgressService {
  FakeCourseProgress({
    Set<String> completed = const {},
    Map<String, (bool, double)> pieces = const {},
  }) : serverIds = {...completed},
       pieces = {...pieces};

  final Set<String> serverIds;

  /// Makes every call fail.
  Object? error;

  /// Whether the goal of a lesson's piece was reached, and its best score.
  final Map<String, (bool, double)> pieces;
  final List<String> recorded = [];
  final List<(String, bool, double)> pieceRecorded = [];

  /// The erasure each call named.
  final List<int> marks = [];

  @override
  Future<void> recordCompletion(
    String courseId, {
    int knownErasedAt = 0,
  }) async {
    if (error case final error?) throw error;
    marks.add(knownErasedAt);
    recorded.add(courseId);
    serverIds.add(courseId);
  }

  @override
  Future<List<CourseProgressRecord>> progress() async {
    if (error case final error?) throw error;
    return [
      for (final id in {...serverIds, ...pieces.keys})
        CourseProgressRecord(
          courseId: id,
          completed: serverIds.contains(id),
          passed: pieces[id]?.$1 ?? false,
          bestSyncPct: pieces[id]?.$2,
        ),
    ];
  }

  @override
  Future<void> recordPieceResult(
    String courseId, {
    required bool passed,
    required double syncPct,
    int knownErasedAt = 0,
  }) async {
    if (error case final error?) throw error;
    marks.add(knownErasedAt);
    pieceRecorded.add((courseId, passed, syncPct));
    final (before, best) = pieces[courseId] ?? (false, 0.0);
    pieces[courseId] = (before || passed, syncPct > best ? syncPct : best);
  }
}
