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
import 'colour_mark.dart';
import 'score_bar.dart';

/// The best score of a piece played in one way: one hand, both, or part of the
/// kit.
typedef WayScore = ({
  String name,

  /// The initials of the hands; null for the drums, that have a plain mark.
  String? letters,
  Color color,
  Color onColor,

  /// In words, null while it was not played this way.
  String? score,

  /// From 0 to 100.
  int value,

  /// Whether it is the score of the whole piece: the only one with steps.
  bool whole,
  bool mastered,

  /// Read aloud.
  String semanticLabel,
});

/// The initials of the hands a score was made with.
///
/// Drawings: `Refonte-scores-*`, `Refonte-catalogue-scores-*`,
/// `Refonte-catalogue-une-main-*`.
class WayMark extends StatelessWidget {
  const WayMark({
    super.key,
    required this.letters,
    required this.color,
    required this.onColor,
    this.large = false,
  });

  final String letters;
  final Color color;
  final Color onColor;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final side = large ? 18.0 : 16.0;
    return Container(
      constraints: BoxConstraints(minWidth: side, minHeight: side),
      padding: letters.length > 1
          ? EdgeInsets.symmetric(horizontal: side / 4)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          letters,
          maxLines: 1,
          style: context.type.text(
            large ? TextSize.s13 : TextSize.s11,
            weight: FontWeight.w700,
            color: onColor,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// The scores of each way of playing a piece, one under the other.
///
/// Drawings: `Refonte-scores-*`, `Refonte-catalogue-scores-*`,
/// `Refonte-catalogue-une-main-*`, `Refonte-batterie-catalogue-partiel-*`.
class WayScores extends StatelessWidget {
  const WayScores({super.key, required this.ways, required this.steps});

  final List<WayScore> ways;

  /// The scores that count for the whole piece, from 0 to 100.
  final List<int> steps;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final names = ways.length < 3
        ? (compact ? 164.0 : 186.0)
        : (compact ? 112.0 : 138.0);
    return LayoutBuilder(
      builder: (context, box) => Table(
        columnWidths: {
          0: MinColumnWidth(
            MaxColumnWidth(
              FixedColumnWidth(names),
              const IntrinsicColumnWidth(),
            ),
            FixedColumnWidth(box.maxWidth * .62),
          ),
          2: MaxColumnWidth(
            FixedColumnWidth(compact ? 46 : 54),
            const IntrinsicColumnWidth(),
          ),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [for (final way in ways) _row(context, way)],
      ),
    );
  }

  TableRow _row(BuildContext context, WayScore way) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final type = context.type;
    final score = way.score;
    return TableRow(
      children: [
        Semantics(
          label: way.semanticLabel,
          excludeSemantics: true,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 24 : 36),
            padding: const EdgeInsets.only(right: Gaps.sm),
            child: Row(
              spacing: 6,
              children: [
                if (way.letters case final letters?)
                  WayMark(
                    letters: letters,
                    color: way.color,
                    onColor: way.onColor,
                    large: !compact,
                  )
                else
                  ColourMark(color: way.color, size: 10),
                Flexible(
                  child: Text(
                    way.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.text(
                      compact ? TextSize.s13 : TextSize.s15,
                      weight: FontWeight.w600,
                      color: score == null ? tokens.mutedText : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ExcludeSemantics(
          child: ScoreBar(
            value: way.value / 100,
            steps: way.whole
                ? [for (final step in steps) step / 100]
                : const [],
            height: compact ? 8 : 10,
            color: way.color,
            masteredAt: way.mastered ? 0 : double.infinity,
            flatEnd: true,
            semanticLabel: way.semanticLabel,
          ),
        ),
        ExcludeSemantics(
          child: Text(
            score ?? '—',
            textAlign: TextAlign.end,
            maxLines: 1,
            style: type.text(
              compact ? TextSize.s14 : TextSize.s17,
              weight: FontWeight.w700,
              color: score == null
                  ? tokens.mutedText
                  : (way.mastered ? tokens.success : null),
            ),
          ),
        ),
      ],
    );
  }
}

/// The scores of each hand on one line, where rows have no room.
///
/// Drawings: `Refonte-scores-mobile`.
class WayScoresLine extends StatelessWidget {
  const WayScoresLine({super.key, required this.ways});

  final List<WayScore> ways;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        spacing: Gaps.lg,
        children: [
          for (final way in ways)
            Semantics(
              label: way.semanticLabel,
              excludeSemantics: true,
              child: Row(
                spacing: 5,
                children: [
                  WayMark(
                    letters: way.letters!,
                    color: way.color,
                    onColor: way.onColor,
                    large: true,
                  ),
                  Text(
                    way.score ?? '—',
                    style: context.type.title(
                      TitleSize.s17,
                      color: way.score == null
                          ? tokens.mutedText
                          : (way.mastered ? tokens.success : null),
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

/// The line above the scores of each way of playing, with how many tries.
class ScoresTitle extends StatelessWidget {
  const ScoresTitle({super.key, required this.title, this.tries});

  final String title;
  final String? tries;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Gaps.sm,
    children: [
      Expanded(
        child: Text(
          title,
          style: context.type.text(TextSize.s15, weight: FontWeight.w600),
        ),
      ),
      if (tries case final tries?)
        Text(tries, style: context.type.muted(TextSize.s14)),
    ],
  );
}
