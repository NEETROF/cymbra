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

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'daily_session.dart';

part 'day_goal_cue.g.dart';

/// Whether the goal of the day was just reached and not celebrated yet (change:
/// add-music-celebrations).
///
/// Only an activity done while the app is open counts: neither a day already full
/// when the app starts, nor a goal lowered to what is done. It outlives the screens,
/// because the last activity is often opened from another one.
@Riverpod(keepAlive: true)
class DayGoalCue extends _$DayGoalCue {
  DailySession? _last;

  @override
  bool build() {
    ref.listen(dailySessionProvider, (_, session) {
      // Not known for a moment, while it is composed again.
      if (session == null) return;
      final last = _last;
      _last = session;
      if (!session.isReached) {
        state = false;
      } else if (last != null &&
          !last.isReached &&
          _doneIn(session) > _doneIn(last)) {
        state = true;
      }
    });
    _last = ref.read(dailySessionProvider);
    return false;
  }

  static int _doneIn(DailySession session) =>
      session.activities.where((a) => a.done).length;

  /// It was celebrated.
  void shown() => state = false;
}
