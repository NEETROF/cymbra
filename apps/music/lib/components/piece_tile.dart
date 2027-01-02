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
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'ghost_block.dart';
import 'cards.dart';
import 'opening_staff.dart';
import 'piece_card.dart';
import 'piece_title.dart';
import 'text_height.dart';

/// A piece to play at once: its first notes with the button on them, its title,
/// a line under it.
///
/// Drawings: `Refonte-catalogue-sans-compte-*`, `Refonte-etat-hors-*`,
/// `Refonte-etat-aucun-*`, `Refonte-catalogue-sans-compte-petit-*`.
class PieceTile extends StatelessWidget {
  const PieceTile({
    super.key,
    required this.openingNotes,
    required this.drums,
    required this.title,
    required this.subtitle,
    required this.playLabel,
    required this.onPlay,
    this.timeSignature,
    this.small = false,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;

  /// Read aloud for the button.
  final String playLabel;
  final VoidCallback onPlay;

  /// In a row of four rather than three (`Refonte-etat-lecteur-absent-*`).
  final bool small;

  /// Height of the words under the paper.
  static double wordsHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) *
      (context.metrics.compact ? 38 : 56);

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final staff = OpeningStaff(
      openingNotes: openingNotes,
      drums: drums,
      timeSignature: timeSignature,
      space: compact ? 4.7 : 9,
      radius: compact ? 12 : (small ? 18 : 20),
    );
    final size = compact
        ? TitleSize.s14
        : small
        ? TitleSize.s18
        : TitleSize.s20;
    final longSize = compact ? TitleSize.s14 : TitleSize.s18;
    return GestureDetector(
      onTap: onPlay,
      excludeFromSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          // A narrow card keeps its whole width for the title: the button stays
          // above it.
          final narrow = !compact && !small && box.maxWidth < 210;
          // Beside the button that comes down over the title.
          final beside = compact || narrow ? 0.0 : 74.0;
          final long = PieceTitle.isLong(
            context,
            title,
            longSize,
            box.maxWidth - 4 - beside,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    if (compact)
                      PaperSurface(
                        radius: 12,
                        child: Row(
                          children: [
                            Expanded(child: staff),
                            Builder(
                              builder: (context) => DiscButton(
                                icon: Icons.play_arrow,
                                label: playLabel,
                                onPressed: onPlay,
                                size: 32,
                                behind: context.tokens.paper,
                              ),
                            ),
                            const SizedBox(width: Gaps.xs),
                          ],
                        ),
                      )
                    else ...[
                      staff,
                      Positioned(
                        right: small ? 4 : 8,
                        bottom: narrow ? -10 : (small ? -24 : -20),
                        child: DiscButton(
                          icon: Icons.play_arrow,
                          label: playLabel,
                          onPressed: onPlay,
                          size: small || narrow ? 48 : 56,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                // The paper leaves its room to a second line.
                height:
                    wordsHeight(context) +
                    (long ? heightForText(context, compact ? 17 : 22) : 0),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 2,
                    top: compact ? 2 : (small || narrow ? 11 : 6),
                    right: 2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(right: beside),
                        child: PieceTitle(
                          title,
                          size: size,
                          longSize: longSize,
                          height: 1.25,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.muted(
                          compact
                              ? TextSize.s12
                              : small
                              ? TextSize.s14
                              : TextSize.s15,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Where a piece will appear, while the list is on its way.
///
/// Drawings: `Refonte-etat-chargement-*`.
class PieceGhost extends StatelessWidget {
  const PieceGhost({super.key, this.panel = false});

  /// The panel beside the list, rather than a card in it.
  final bool panel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    GhostBlock block({double? width, double? height, double radius = 7}) =>
        GhostBlock(
          width: width,
          height: height,
          radius: radius,
          onPage: !panel && !compact,
        );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: panel ? 16 : 10,
      children: [
        block(width: panel ? 224 : 142, height: panel ? 24 : 15, radius: 12),
        block(width: panel ? 150 : 92, height: panel ? 16 : 12, radius: 8),
      ],
    );
    if (!panel && !compact) {
      return Padding(
        padding: const EdgeInsets.all(PieceCard.frame),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: block(width: double.infinity, radius: 18)),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 50),
              child: words,
            ),
          ],
        ),
      );
    }
    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(
        compact ? (panel ? 16 : CymbraMetrics.entry) : 24,
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 8 : 12),
        child: panel && context.isUpright
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Gaps.lg,
                    children: [
                      block(width: 206, height: 136, radius: 16),
                      Flexible(child: words),
                    ],
                  ),
                  const Spacer(),
                  block(height: 52, radius: 28),
                ],
              )
            : panel
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  block(height: compact ? 88 : 178, radius: compact ? 12 : 16),
                  Padding(
                    padding: EdgeInsets.all(compact ? 10 : 24),
                    child: words,
                  ),
                  const Spacer(),
                  Padding(
                    padding: EdgeInsets.all(compact ? 6 : 12),
                    child: block(height: compact ? 44 : 56, radius: 28),
                  ),
                ],
              )
            : Row(
                spacing: Gaps.md,
                children: [
                  block(width: 146, radius: 10),
                  Flexible(child: words),
                ],
              ),
      ),
    );
  }
}
