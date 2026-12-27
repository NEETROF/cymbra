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

import '../services/streak_service.dart';
import 'play_activity.dart';

/// What happened on one of the last days.
typedef StreakDay = ({DateTime day, bool played, bool missed, bool isToday});

/// The seven days up to [today], from the streak the server gives and the days
/// known to have been played.
///
/// The streak alone is enough: [activity] only adds the days before it.
List<StreakDay> streakWeek(
  StreakView streak,
  DateTime today, {
  PlayActivity activity = PlayActivity.empty,
}) {
  final now = DateTime.utc(today.year, today.month, today.day);
  DateTime ago(int days) => now.subtract(Duration(days: days));

  // A break that can be saved left out one day, yesterday.
  final broken = streak.hasRecoveryToShow;
  final run = broken ? streak.recoverableStreak : streak.current;
  final lastPlayed = broken ? 2 : (streak.playedToday ? 0 : 1);
  final played = {
    for (var i = 0; i < run && i < 7; i++) ago(lastPlayed + i),
    for (final MapEntry(key: day, value: activity) in activity.byDay().entries)
      if (activity.hasActivity) day,
  };
  if (broken) played.remove(ago(1));
  return [
    for (var i = 6; i >= 0; i--)
      (
        day: ago(i),
        played: played.contains(ago(i)),
        missed: broken && i == 1,
        isToday: i == 0,
      ),
  ];
}
