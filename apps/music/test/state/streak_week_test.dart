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
import 'package:music/services/streak_service.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/streak_week.dart';

import '../support/profile_fixture.dart';

/// One letter a day: P played, m missed, - nothing.
String _week(StreakView streak, {PlayActivity activity = PlayActivity.empty}) =>
    streakWeek(streak, drawnNow, activity: activity)
        .map(
          (d) => d.missed
              ? 'm'
              : d.played
              ? 'P'
              : '-',
        )
        .join();

void main() {
  test('a streak secured today ends today', () {
    expect(_week(drawnStreak), '--PPPPP');
  });

  test('a streak not secured yet ends yesterday', () {
    expect(
      _week(drawnStreak.copyWith(current: 4, playedToday: false)),
      '--PPPP-',
    );
  });

  test('a stopped streak leaves yesterday out', () {
    expect(_week(drawnStoppedStreak), '-PPPPm-');
    expect(_week(drawnShortStreak), '-PPPPm-');
  });

  test('yesterday stays missed whatever the activity says', () {
    expect(_week(drawnStoppedStreak, activity: drawnActivity()), '-PPPPmP');
  });

  test('the days before the streak come from the activity', () {
    final activity = PlayActivity(
      days: [
        DayActivity(day: DateTime(2026, 12, 4), count: 1, avgSyncPct: 70),
        DayActivity(
          day: DateTime(2026, 12, 6),
          count: 0,
          avgSyncPct: 0,
          practiceCount: 1,
        ),
      ],
      totalSessions: 1,
    );
    expect(_week(StreakView.none, activity: activity), 'P-P----');
  });

  test('only the last day is today', () {
    final week = streakWeek(drawnStreak, drawnNow);
    expect(week.map((d) => d.isToday), [...List.filled(6, false), true]);
    expect(week.last.day, DateTime.utc(2026, 12, 10));
  });

  test('a month change and a long streak fill the seven days', () {
    final week = streakWeek(
      drawnStreak.copyWith(current: 40),
      DateTime(2026, 3, 2),
    );
    expect(week.every((d) => d.played), isTrue);
    expect(week.first.day, DateTime.utc(2026, 2, 24));
  });
}
