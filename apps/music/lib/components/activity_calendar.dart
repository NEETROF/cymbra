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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// One day of an [ActivityCalendar].
@immutable
class CalendarDay {
  const CalendarDay({
    this.sessions = 0,
    this.isToday = false,
    this.isFuture = false,
    this.tooltip,
  });

  final int sessions;
  final bool isToday;

  /// Not drawn.
  final bool isFuture;

  /// What was done that day.
  final String? tooltip;
}

/// The days of the last weeks, one column a week from Monday to Sunday, the
/// more played the stronger, with the months above and today outlined.
///
/// Drawings: `Refonte-profil-*`.
class ActivityCalendar extends StatelessWidget {
  const ActivityCalendar({
    super.key,
    required this.weeks,
    required this.monthLabels,
    required this.dayLabels,
    required this.semanticLabel,
  });

  final List<List<CalendarDay>> weeks;

  /// The month that starts at each column, or null.
  final List<String?> monthLabels;

  /// The initials of the seven days, from Monday.
  final List<String> dayLabels;
  final String semanticLabel;

  /// The strength of a day played once, twice, three times, or more.
  static double strengthOf(int sessions) => switch (sessions) {
    <= 1 => .42,
    2 => .62,
    3 => .82,
    _ => 1,
  };

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final labels = context.type.muted(
      compact ? TextSize.s12 : TextSize.s13,
      height: 1.3,
    );
    // The initials of the days only where there is room for them.
    final gutter = compact ? 0.0 : 28.0;
    return Semantics(
      image: true,
      label: semanticLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pitch = (constraints.maxWidth - gutter) / weeks.length;
          return ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(20),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (index, month) in monthLabels.indexed)
                        if (month != null)
                          Positioned(
                            left: gutter + index * pitch,
                            child: Text(month, style: labels),
                          ),
                    ],
                  ),
                ),
                SizedBox(
                  height: pitch * 7,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (!compact)
                        for (var day = 0; day < 7; day += 2)
                          Positioned(
                            top: day * pitch,
                            height: pitch,
                            child: Center(
                              child: Text(dayLabels[day], style: labels),
                            ),
                          ),
                      for (final (column, week) in weeks.indexed)
                        for (final (row, day) in week.indexed)
                          if (!day.isFuture)
                            Positioned(
                              left: gutter + column * pitch,
                              top: row * pitch,
                              width: pitch,
                              height: pitch,
                              child: _Square(day),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Square extends StatelessWidget {
  const _Square(this.day);
  final CalendarDay day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final corner = BorderRadius.circular(compact ? 3 : 5);
    final square = Padding(
      padding: EdgeInsets.all(compact ? 1.5 : 2.5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: day.sessions <= 0
              ? tokens.raised
              : tokens.accent.withValues(
                  alpha: ActivityCalendar.strengthOf(day.sessions),
                ),
          borderRadius: corner,
          border: day.isToday
              ? Border.all(
                  color: tokens.text,
                  width: 2,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : null,
        ),
        child: const SizedBox.expand(),
      ),
    );
    final tooltip = day.tooltip;
    return tooltip == null ? square : Tooltip(message: tooltip, child: square);
  }
}
