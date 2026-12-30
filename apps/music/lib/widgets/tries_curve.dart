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

import '../components/score_curve.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/now_provider.dart';
import '../state/points_movement.dart' show shortDay;
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'way_scores_of.dart';

/// The last scores of [piece], between the two steps: one line for each way of
/// playing it.
///
/// Drawings: `Refonte-scores-*`, `Refonte-catalogue-scores-*`.
class TriesCurve extends ConsumerWidget {
  const TriesCurve({super.key, required this.piece, this.named = true});

  /// With one try at least.
  final PlayedPiece piece;

  /// Whether words under the curve say how many tries, and when the last was.
  final bool named;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final steps = ref.watch(practiceStepsProvider);
    final tries = piece.tries;
    final shown = tries.length;
    final count = piece.tryCount;
    final ways = hasWays(piece);
    String spoken(Iterable<PieceTry> tries) =>
        tries.map((t) => l10n.homeScore(shownScore(t.score))).join(', ');
    String label({required bool short}) => switch (count) {
      <= 1 => l10n.scoresFirstTry,
      _ when count <= shown => l10n.scoresYourTries(count),
      _ when short => l10n.scoresLastTriesShort(shown, count),
      _ => l10n.scoresLastTries(shown, count),
    };
    return ScoreCurve(
      scores: [
        for (final t in tries)
          (
            score: shownScore(t.score),
            color: ways ? wayColor(context.tokens, t.way) : null,
          ),
      ],
      steps: [steps.mastered, steps.free],
      stepLabel: l10n.homeScore,
      label: named ? label(short: context.metrics.compact) : null,
      last: named
          ? shortDay(l10n, tries.last.at, ref.watch(nowFnProvider)())
          : null,
      semanticLabel: l10n.scoresCurveSpoken(
        label(short: false),
        ways
            ? [
                for (final way in PlayedWay.values)
                  if (tries.where((t) => t.way == way).toList() case final own
                      when own.isNotEmpty)
                    l10n.scoresCurveSpoken(
                      wayName(l10n, piece, way),
                      spoken(own),
                    ),
              ].join(' ; ')
            : spoken(tries),
      ),
    );
  }
}
