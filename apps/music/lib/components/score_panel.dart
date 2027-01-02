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

import '../layout/device_class.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'opening_staff.dart';
import 'piece_panel.dart';
import 'piece_title.dart';
import 'way_scores.dart';

/// A piece played, in detail: its best score, how it came, and what to do next.
///
/// Drawings: `Refonte-scores-*`, `Refonte-batterie-scores-*`.
class ScorePanel extends StatelessWidget {
  const ScorePanel({
    super.key,
    required this.openingNotes,
    required this.drums,
    this.timeSignature,
    required this.title,
    required this.subtitle,
    required this.score,
    this.ways,
    this.steps = const [],
    required this.scoreTitle,
    required this.scoreText,
    this.curve,
    required this.main,
    this.secondary,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;
  final String score;

  /// The scores of each way of playing, that take the place of [score].
  final List<WayScore>? ways;

  /// The scores that count for the whole piece, from 0 to 100.
  final List<int> steps;

  /// What [score] is, then what is still missing.
  final String scoreTitle;
  final String scoreText;

  /// Null while no try is known on this device.
  final Widget? curve;
  final Widget main;

  /// Under [main]; a round button at its left on a phone.
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final type = context.type;
    final margin = compact ? 16.0 : 24.0;
    final edge = compact ? 8.0 : 12.0;
    final longSize = compact ? TitleSize.s17 : TitleSize.s26;
    final paper = compact ? 64.0 : (isDesktopOrWebPlatform ? 140.0 : 168.0);
    final head = LayoutBuilder(
      builder: (context, box) {
        final long = PieceTitle.isLong(
          context,
          title,
          longSize,
          box.maxWidth - margin - edge,
          weight: FontWeight.w800,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: paper - (long && !compact ? PiecePanel.longTitleRoom : 0),
              margin: EdgeInsets.fromLTRB(edge, edge, edge, compact ? 6 : 16),
              child: OpeningStaff(
                openingNotes: openingNotes,
                drums: drums,
                timeSignature: timeSignature,
                title: title,
                space: compact ? 5 : 9.6,
                radius: compact ? 10 : 16,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: margin, right: edge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PieceTitle(
                    title,
                    size: compact ? TitleSize.s18 : TitleSize.s30,
                    longSize: longSize,
                    weight: FontWeight.w800,
                    height: 1.2,
                  ),
                  if (!compact)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.muted(TextSize.s17),
                    ),
                  if (ways case final ways?)
                    _ways(context, ways)
                  else
                    _best(context),
                ],
              ),
            ),
          ],
        );
      },
    );
    return ColumnPanel(
      scrolls: false,
      body: LayoutBuilder(
        builder: (context, box) => CustomScrollView(
          // Beside a list that scrolls too.
          primary: false,
          shrinkWrap: !box.hasBoundedHeight,
          slivers: [
            SliverToBoxAdapter(child: head),
            if (curve case final curve?)
              SliverLayoutBuilder(
                builder: (context, sliver) {
                  final least = compact ? 104.0 : 170.0;
                  final left =
                      sliver.viewportMainAxisExtent -
                      sliver.precedingScrollExtent;
                  return SliverToBoxAdapter(
                    child: Container(
                      height: left.isFinite && left > least ? left : least,
                      padding: EdgeInsets.fromLTRB(
                        margin,
                        compact ? 4 : 14,
                        margin,
                        compact ? 8 : 18,
                      ),
                      child: curve,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      footer: Padding(
        padding: EdgeInsets.fromLTRB(
          margin,
          compact ? 0 : 4,
          margin,
          context.byFormat(phone: 14, tablet: 38, desktop: 26),
        ),
        child: compact
            ? Row(
                spacing: 10,
                children: [
                  ?secondary,
                  Expanded(child: main),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [main, ?secondary],
              ),
      ),
    );
  }

  Widget _best(BuildContext context) {
    final compact = context.metrics.compact;
    final type = context.type;
    return Padding(
      padding: EdgeInsets.only(top: compact ? 2 : 14),
      child: MergeSemantics(
        child: Row(
          spacing: compact ? 10 : 14,
          children: [
            Text(
              score,
              style: type.title(compact ? TitleSize.s28 : TitleSize.s52),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scoreTitle,
                    style: type.text(
                      compact ? TextSize.s14 : TextSize.s16,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    scoreText,
                    style: type.muted(compact ? TextSize.s13 : TextSize.s15),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ways(BuildContext context, List<WayScore> ways) {
    if (context.metrics.compact) {
      // The drums have names, not letters.
      if (ways.any((way) => way.letters == null)) {
        return Padding(
          padding: const EdgeInsets.only(top: 5, right: Gaps.sm),
          child: WayScores(ways: ways, steps: steps),
        );
      }
      return Container(
        height: 43,
        padding: const EdgeInsets.only(top: 5),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: WayScoresLine(ways: ways),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 13, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScoresTitle(title: scoreTitle),
          const SizedBox(height: 5),
          WayScores(ways: ways, steps: steps),
          const SizedBox(height: 6),
          Text(scoreText, style: context.type.muted(TextSize.s14)),
        ],
      ),
    );
  }
}
