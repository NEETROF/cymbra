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

import 'colour_mark.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'opening_staff.dart';
import 'piece_title.dart';
import 'score_bar.dart';

/// The name of a group of [ScoreRow]s, with what is still to reach in it.
///
/// Drawings: `Refonte-scores-*`.
class ScoreGroupHeader extends StatelessWidget {
  const ScoreGroupHeader({super.key, required this.title, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 26 : 38),
      child: Padding(
        padding: EdgeInsets.only(left: 4, right: compact ? 10 : 12),
        child: Row(
          spacing: Gaps.md,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: context.type.title(
                  compact ? TitleSize.s15 : TitleSize.s19,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Text(
                hint ?? '',
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s12 : TextSize.s14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A piece played, with its best score. Pressing it shows it in detail.
///
/// Drawings: `Refonte-scores-*`, `Refonte-batterie-scores-*`.
class ScoreRow extends StatelessWidget {
  const ScoreRow({
    super.key,
    required this.openingNotes,
    required this.drums,
    this.timeSignature,
    required this.title,
    required this.subtitle,
    required this.score,
    required this.scoreLabel,
    required this.steps,
    this.mastered,
    this.part,
    this.mark,
    required this.day,
    required this.tries,
    this.network,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;

  /// From 0 to 100.
  final int score;
  final String scoreLabel;

  /// The scores that count, from 0 to 100.
  final List<int> steps;

  /// The word that takes the place of the bar once the piece is mastered.
  final String? mastered;

  /// The only part of the piece the score is about.
  final ({String name, Color color})? part;

  /// The hands the score was made with, a `WayMark`.
  final Widget? mark;
  final String day;

  /// How many, or null when it is not known.
  final String? tries;

  /// The words that take the place of the tries for a piece that cannot be
  /// opened offline.
  final String? network;
  final bool selected;

  /// Read aloud for the whole row.
  final String semanticLabel;
  final VoidCallback onTap;

  /// Under that width, the row is written as on a phone.
  static const _wide = 560.0;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final height = context.byFormat<double>(phone: 56, tablet: 64, desktop: 60);
    final radius = BorderRadius.circular(compact ? 12 : 16);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticLabel,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? tokens.raised : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected
                ? BorderSide(color: tokens.accent, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                // A title on two lines goes as high as the row.
                padding: EdgeInsets.fromLTRB(6, 1, compact ? 10 : 14, 1),
                child: LayoutBuilder(
                  builder: (context, box) => Row(
                    children: [
                      SizedBox(
                        width: compact ? 84 : 112,
                        height: height - (compact ? 10 : 12),
                        child: OpeningStaff(
                          openingNotes: openingNotes,
                          drums: drums,
                          timeSignature: timeSignature,
                          space: compact ? 3.7 : 4.4,
                          atMost: compact ? 4 : 5,
                          radius: compact ? 8 : 10,
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 16),
                      ...(compact || box.maxWidth < _wide
                          ? _short(context)
                          : _long(context)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _long(BuildContext context) {
    final type = context.type;
    return [
      Expanded(child: _names(context, _said(context, subtitle))),
      const SizedBox(width: Gaps.sm),
      SizedBox(
        width:
            context.byFormat<double>(phone: 74, tablet: 160, desktop: 170) -
            (mark == null ? 0 : 34),
        child: _bar(context),
      ),
      if (mark case final mark?)
        SizedBox(
          width: 46,
          child: Align(alignment: AlignmentDirectional.centerEnd, child: mark),
        )
      else
        const SizedBox(width: 12),
      SizedBox(
        width: 58,
        child: Text(
          scoreLabel,
          textAlign: TextAlign.end,
          maxLines: 1,
          style: type.title(TitleSize.s20, weight: FontWeight.w700),
        ),
      ),
      const SizedBox(width: Gaps.md),
      SizedBox(
        width: 106,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              day,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.text(TextSize.s14, weight: FontWeight.w600),
            ),
            if (network case final words?)
              _Network(words)
            else if (tries case final tries?)
              Text(tries, maxLines: 1, style: type.muted(TextSize.s13)),
          ],
        ),
      ),
    ];
  }

  List<Widget> _short(BuildContext context) => [
    Expanded(
      child: _names(
        context,
        network == null
            ? _said(context, [day, ?tries].join(' · '))
            : _Network(network!),
      ),
    ),
    const SizedBox(width: Gaps.sm),
    ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 74),
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: Gaps.xs,
              children: [
                ?mark,
                Text(
                  scoreLabel,
                  style: context.type.title(
                    TitleSize.s15,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            _bar(context),
          ],
        ),
      ),
    ),
  ];

  Widget _names(BuildContext context, Widget under) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        PieceTitle(
          title,
          size: compact ? TitleSize.s14 : TitleSize.s17,
          longSize: compact ? TitleSize.s14 : TitleSize.s16,
        ),
        under,
      ],
    );
  }

  /// [words], or the part of the piece the score is about.
  Widget _said(BuildContext context, String words) {
    final size = context.metrics.compact ? TextSize.s12 : TextSize.s14;
    return switch (part) {
      (:final name, :final color) => MarkedText(
        text: name,
        color: color,
        maxLines: 1,
      ),
      null => Text(
        words,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.muted(size),
      ),
    };
  }

  Widget _bar(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    if (mastered case final word?) {
      return Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        spacing: compact ? 4 : 6,
        children: [
          Icon(
            Icons.check_circle,
            size: compact ? 14 : 18,
            color: tokens.success,
          ),
          Flexible(
            child: Text(
              word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.text(
                compact ? TextSize.s12 : TextSize.s14,
                weight: FontWeight.w600,
                color: tokens.success,
              ),
            ),
          ),
        ],
      );
    }
    return ScoreBar(
      value: score / 100,
      steps: [for (final step in steps) step / 100],
      height: compact ? 7 : 10,
      behind: selected ? tokens.raised : tokens.background,
      // Only the word says mastered: ninety alone is not enough.
      masteredAt: double.infinity,
      semanticLabel: scoreLabel,
    );
  }
}

class _Network extends StatelessWidget {
  const _Network(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Icon(Icons.wifi_off, size: 14, color: context.tokens.leftHand),
      Flexible(
        child: Text(
          words,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.muted(
            context.metrics.compact ? TextSize.s12 : TextSize.s13,
          ),
        ),
      ),
    ],
  );
}
