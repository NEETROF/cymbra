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
import '../painters/podium_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';

/// The first letter of a player's name in a disc, or a silhouette when the
/// player shows no name.
///
/// Drawings: `Refonte-classements-*`.
class InitialDisc extends StatelessWidget {
  const InitialDisc({super.key, required this.name, required this.diameter});

  final String? name;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final letters = (name ?? '').replaceFirst('@', '').trim().characters;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: diameter / 2,
        backgroundColor: tokens.raised,
        child: letters.isEmpty
            ? Icon(Icons.person, size: diameter * .6, color: tokens.mutedText)
            : MediaQuery.withNoTextScaling(
                child: Text(
                  letters.first.toUpperCase(),
                  style: switch (diameter) {
                    > 70 => context.type.title(
                      TitleSize.s36,
                      weight: FontWeight.w700,
                    ),
                    > 50 => context.type.title(
                      TitleSize.s26,
                      weight: FontWeight.w700,
                    ),
                    > 35 => context.type.text(
                      TextSize.s17,
                      weight: FontWeight.w700,
                    ),
                    _ => context.type.text(
                      TextSize.s13,
                      weight: FontWeight.w700,
                    ),
                  },
                ),
              ),
      ),
    );
  }
}

/// One player of a ranking: place, name, what the score comes from, score.
///
/// Drawings: `Refonte-classements-{saison,toi,seul,morceau}-*`.
class RankRow extends StatelessWidget {
  const RankRow({
    super.key,
    required this.rank,
    required this.name,
    required this.value,
    required this.minHeight,
    this.initialOf,
    this.detail,
    this.isPlayer = false,
    this.onTap,
    this.tapHint,
  });

  final int rank;
  final String name;

  /// The name behind the disc, null for a player who shows none.
  final String? initialOf;
  final String? detail;
  final String value;
  final double minHeight;

  /// The row of the player reading it.
  final bool isPlayer;
  final VoidCallback? onTap;
  final String? tapHint;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final figures = compact ? TitleSize.s17 : TitleSize.s22;
    // The coloured row stands inside the rounded card, away from its corners;
    // its words stay in line with those of the others.
    final inset = !isPlayer
        ? EdgeInsets.zero
        : compact
        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
        : const EdgeInsets.symmetric(horizontal: 8, vertical: 6);
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        onTapHint: onTap == null ? null : tapHint,
        child: Padding(
          padding: inset,
          child: Material(
            color: isPlayer ? tokens.accentSoft : Colors.transparent,
            borderRadius: isPlayer
                ? BorderRadius.circular(compact ? 10 : 16)
                : null,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: minHeight - inset.vertical,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: (compact ? 14 : 22) - inset.left,
                  ),
                  child: Row(
                    spacing: compact ? 10 : 16,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: compact ? 28 : 38,
                        ),
                        child: Text(
                          '$rank',
                          style: context.type.title(
                            figures,
                            weight: FontWeight.w700,
                            color: isPlayer ? tokens.accent : tokens.mutedText,
                          ),
                        ),
                      ),
                      InitialDisc(name: initialOf, diameter: compact ? 30 : 40),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.text(
                                compact ? TextSize.s15 : TextSize.s18,
                                weight: FontWeight.w600,
                                height: compact ? 1.2 : 1.28,
                              ),
                            ),
                            if (detail case final detail?)
                              Text(
                                detail,
                                style: context.type.muted(
                                  compact ? TextSize.s12 : TextSize.s14,
                                  height: 1.34,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        value,
                        style: context.type.title(
                          figures,
                          weight: FontWeight.w700,
                          color: isPlayer ? tokens.accent : null,
                        ),
                      ),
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
}

/// A player on the [Podium].
typedef PodiumPlace = ({
  String rank,
  String name,
  String value,
  VoidCallback? onTap,
  String? tapHint,
});

/// The first three players as three notes on a staff, the first one highest.
/// A place nobody holds yet has no note.
///
/// Drawings: `Refonte-classements-saison-*`.
class Podium extends StatelessWidget {
  const Podium({super.key, required this.places, required this.semanticLabel});

  /// From the first to the third.
  final List<PodiumPlace> places;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return PaperSurface(
      child: Builder(
        builder: (context) => Column(
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: Semantics(
                  image: true,
                  label: semanticLabel,
                  child: CustomPaint(
                    painter: PodiumPainter(
                      count: places.length,
                      first: context.tokens.accent,
                      others: context.tokens.rightHand,
                      line: CymbraTokens.staffLine,
                      figure: context.tokens.onAccent,
                      compact: compact,
                    ),
                  ),
                ),
              ),
            ),
            FractionallySizedBox(
              widthFactor: .9,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final index in const [1, 0, 2])
                    Expanded(
                      child: index < places.length
                          ? _PodiumName(place: places[index])
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            SizedBox(height: compact ? 16 : 28),
          ],
        ),
      ),
    );
  }
}

class _PodiumName extends StatelessWidget {
  const _PodiumName({required this.place});

  final PodiumPlace place;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        button: place.onTap != null,
        label: place.rank,
        onTapHint: place.tapHint,
        child: InkWell(
          onTap: place.onTap,
          borderRadius: BorderRadius.circular(CymbraMetrics.entry),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 50 : 76),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title(
                    compact ? TitleSize.s16 : TitleSize.s23,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  place.value,
                  maxLines: 1,
                  style: context.type.muted(
                    compact ? TextSize.s13 : TextSize.s17,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The place of the player in one line, and the way to the ranking.
///
/// Drawings: `Refonte-profil-*`.
class StandingCard extends StatelessWidget {
  const StandingCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.onTap,
  });

  final String title;
  final String subtitle;

  /// Where it leads, for a screen reader.
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      onTapHint: hint,
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: context.isUpright
                ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
                : const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.type.title(
                          context.isUpright ? TitleSize.s22 : TitleSize.s24,
                        ),
                      ),
                      Text(subtitle, style: context.type.muted(TextSize.s15)),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 26,
                  color: context.tokens.mutedText,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
