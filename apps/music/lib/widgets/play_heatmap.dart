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

import 'package:intl/intl.dart';

import '../components/activity_calendar.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/play_activity.dart';
import '../theme/cymbra_metrics.dart';

/// Date-only key (ignores time/timezone) used to match a day to its activity.
DateTime heatmapDayKey(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// The heatmap grid as week-columns of 7 days (Mon→Sun), the last column
/// containing [end]. Pure so the layout is unit-testable. Days later than [end]
/// in the final week are still returned (the widget renders them blank).
List<List<DateTime>> heatmapColumns(DateTime end, int weeks) {
  final endDay = heatmapDayKey(end);
  // Monday on/before `end`, then step back to the first visible week.
  final endMonday = endDay.subtract(
    Duration(days: (endDay.weekday - DateTime.monday) % 7),
  );
  final startMonday = endMonday.subtract(Duration(days: (weeks - 1) * 7));
  return [
    for (var w = 0; w < weeks; w++)
      [for (var d = 0; d < 7; d++) startMonday.add(Duration(days: w * 7 + d))],
  ];
}

/// The month each column starts, for the ones that hold its first day. The first
/// column names its month too, unless the next one comes right after it.
List<DateTime?> heatmapMonths(List<List<DateTime>> columns) {
  final months = <DateTime?>[
    for (final (index, column) in columns.indexed)
      column.where((day) => day.day == 1).firstOrNull ??
          (index == 0 ? column.first : null),
  ];
  if (months.length > 2 && (months[1] ?? months[2]) != null) {
    if (months[0]?.day != 1) months[0] = null;
  }
  return months;
}

/// The days the player played these last weeks (change: add-play-activity-profile,
/// drawn again by restyle-music-app). A day takes a stronger colour the more was
/// done; how well it went is said on hover or long press.
///
/// Drawings: `Refonte-profil-*`.
class PlayHeatmap extends StatelessWidget {
  const PlayHeatmap({
    super.key,
    required this.activity,
    this.endDate,
    this.weeks,
  });

  final PlayActivity activity;

  /// The last (most recent) day shown; defaults to today.
  final DateTime? endDate;

  /// How many weeks to show; as many as the format has room for by default.
  final int? weeks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final weeks =
        this.weeks ??
        (context.metrics.compact ? 15 : (context.isUpright ? 18 : 26));
    final end = heatmapDayKey(endDate ?? DateTime.now());
    final columns = heatmapColumns(end, weeks);
    final byDay = activity.byDay();
    final month = DateFormat.MMM(l10n.localeName);
    final initials = MaterialLocalizations.of(context).narrowWeekdays;
    final active = [
      for (final column in columns)
        for (final day in column)
          if (byDay[day]?.hasActivity ?? false) day,
    ];
    return ActivityCalendar(
      semanticLabel: l10n.profileActivityLabel(active.length),
      monthLabels: [
        for (final first in heatmapMonths(columns))
          first == null ? null : month.format(first),
      ],
      // Material counts the days from Sunday.
      dayLabels: [for (var i = 1; i <= 7; i++) initials[i % 7]],
      weeks: [
        for (final column in columns)
          [
            for (final day in column)
              CalendarDay(
                sessions: switch (byDay[day]) {
                  null => 0,
                  final a => a.count + a.practiceCount,
                },
                isToday: day == end,
                isFuture: day.isAfter(end),
                tooltip: switch (byDay[day]) {
                  final a? when a.hasActivity => _dayText(a),
                  _ => null,
                },
              ),
          ],
      ],
    );
  }

  /// Compact and the same in every language: "84% · ×3" for the pieces played,
  /// "⟳×2" for the passages practised. A day of practice alone has no percentage.
  static String _dayText(DayActivity day) => [
    if (day.count > 0) '${day.avgSyncPct.round()}% · ×${day.count}',
    if (day.practiceCount > 0) '⟳×${day.practiceCount}',
  ].join(' · ');
}
