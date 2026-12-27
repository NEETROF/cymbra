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

/// One day of an [ActivityGrid]: how many times something was played, and what
/// to say about it on hover or long press.
typedef ActivityDay = ({int sessions, String? tooltip});

/// The days of the last weeks, one column a week from Monday to Sunday, the
/// more played the stronger. It fills the width it is given.
///
/// Drawings: `Refonte-classements-joueur-*`.
class ActivityGrid extends StatelessWidget {
  const ActivityGrid({
    super.key,
    required this.weeks,
    required this.semanticLabel,
    this.gap = 4,
  });

  /// The days, by week; null for a day still to come.
  final List<List<ActivityDay?>> weeks;
  final String semanticLabel;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final corner = BorderRadius.circular(context.metrics.compact ? 3 : 5);
    Color? colorOf(int? sessions) => switch (sessions) {
      null => null,
      <= 0 => tokens.raised,
      1 => tokens.accent.withValues(alpha: 1 / 3),
      2 => tokens.accent.withValues(alpha: .65),
      _ => tokens.accent,
    };
    return Semantics(
      image: true,
      label: semanticLabel,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final week in weeks)
            Expanded(
              child: Column(
                children: [
                  for (final day in week)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: gap,
                        bottom: gap,
                      ),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Tooltip(
                          message: day?.tooltip ?? '',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: colorOf(day?.sessions),
                              borderRadius: corner,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
