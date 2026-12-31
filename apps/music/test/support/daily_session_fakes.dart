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

import 'package:music/services/daily_session_service.dart';
import 'package:music/state/daily_session_core.dart';

/// The days of one account, as the server joins them. [error] makes every call
/// fail.
class FakeDailySessionServer implements DailySessionService {
  final done = <DoneActivity>[];
  GoalChoice? goal;
  Object? error;
  int calls = 0;

  @override
  Future<DayRecord> syncDay({
    required String day,
    required List<DoneActivity> done,
    GoalChoice? goal,
  }) async {
    calls++;
    if (error case final error?) throw error;
    for (final a in done) {
      if (!this.done.any(
        (b) => b.kind == a.kind && b.id == a.id && b.day == a.day,
      )) {
        this.done.add(a);
      }
    }
    if (goal != null && goal.changedAt > (this.goal?.changedAt ?? 0)) {
      this.goal = goal;
    }
    return (
      done: [
        for (final a in this.done)
          if (a.day == day) a,
      ],
      goal: this.goal,
    );
  }
}
