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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/activity_calendar.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/play_heatmap.dart';

import '../support/localized.dart';
import '../support/prefs_fakes.dart';

Widget _host(PlayActivity activity, DateTime end) {
  final container = ProviderContainer(
    overrides: [
      preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
    ],
  );
  addTearDown(container.dispose);
  return UncontrolledProviderScope(
    container: container,
    child: localizedApp(
      RedesignTheme(
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 160,
              child: PlayHeatmap(activity: activity, endDate: end, weeks: 4),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The days drawn, without the ones to come.
List<CalendarDay> _days(WidgetTester tester) => [
  for (final week
      in tester.widget<ActivityCalendar>(find.byType(ActivityCalendar)).weeks)
    ...week.where((day) => !day.isFuture),
];

void main() {
  group('heatmapColumns', () {
    test('returns `weeks` Mon→Sun columns, the last containing `end`', () {
      final end = DateTime(2024, 6, 15); // a Saturday
      final cols = heatmapColumns(end, 4);
      expect(cols, hasLength(4));
      expect(cols.every((c) => c.length == 7), isTrue);
      for (final c in cols) {
        expect(c.first.weekday, DateTime.monday);
        expect(c.last.weekday, DateTime.sunday);
      }
      expect(
        cols.last.any((d) => d.year == 2024 && d.month == 6 && d.day == 15),
        isTrue,
      );
    });
  });

  group('heatmapMonths', () {
    test('a column with a first of the month names that month', () {
      final months = heatmapMonths(heatmapColumns(DateTime(2024, 6, 15), 8));
      expect(months.map((m) => m?.month), [
        null, 5, null, null, null, 6, null, null, //
      ]);
    });

    test('the first column names its month when there is room', () {
      final months = heatmapMonths(heatmapColumns(DateTime(2024, 6, 30), 4));
      expect(months.map((m) => m?.month), [6, null, null, null]);
    });
  });

  testWidgets('a played day has a count+avg tooltip', (tester) async {
    final activity = PlayActivity(
      days: [DayActivity(day: DateTime(2024, 6, 13), count: 3, avgSyncPct: 84)],
      totalSessions: 3,
    );
    await tester.pumpWidget(_host(activity, DateTime(2024, 6, 15)));

    // Exactly one played day → exactly one tooltip; empty days are blank.
    expect(find.byType(Tooltip), findsOneWidget);
    expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, '84% · ×3');
  });

  testWidgets('a practice-only day is neutral, never a failure colour', (
    tester,
  ) async {
    final activity = PlayActivity(
      days: [
        DayActivity(
          day: DateTime(2024, 6, 13),
          count: 0,
          avgSyncPct: 0,
          practiceCount: 2,
        ),
      ],
      totalSessions: 0,
      totalPractices: 2,
    );
    await tester.pumpWidget(_host(activity, DateTime(2024, 6, 15)));

    expect(find.byType(Tooltip), findsOneWidget);
    // Only the practice count — the day has no synchronization percentage.
    expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, '⟳×2');

    // It is a played day like another one, not a failure.
    expect(_days(tester).where((d) => d.sessions > 0).single.sessions, 2);
  });

  testWidgets('a mixed day adds both and says both', (tester) async {
    final activity = PlayActivity(
      days: [
        DayActivity(
          day: DateTime(2024, 6, 13),
          count: 2,
          avgSyncPct: 90,
          practiceCount: 1,
        ),
      ],
      totalSessions: 2,
      totalPractices: 1,
    );
    await tester.pumpWidget(_host(activity, DateTime(2024, 6, 15)));

    expect(
      tester.widget<Tooltip>(find.byType(Tooltip)).message,
      '90% · ×2 · ⟳×1',
    );
    expect(_days(tester).where((d) => d.sessions > 0).single.sessions, 3);
  });

  testWidgets('an empty activity still renders the full (blank) grid', (
    tester,
  ) async {
    await tester.pumpWidget(_host(PlayActivity.empty, DateTime(2024, 6, 15)));
    // No played days → no tooltips...
    expect(find.byType(Tooltip), findsNothing);
    // ...but the calendar grid is still drawn: weeks × 7 visible cells, so the
    // heatmap reads as a grid rather than an empty gap (change: visible grid).
    final days = _days(tester);
    expect(days, hasLength(4 * 7 - 1), reason: 'Sunday is still to come');
    expect(days.every((d) => d.sessions == 0), isTrue);
    expect(days.last.isToday, isTrue);
  });
}
