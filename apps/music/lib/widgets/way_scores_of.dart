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
import 'package:flutter/widgets.dart';

import '../components/way_scores.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/instrument_context.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../theme/cymbra_tokens.dart';
import 'run_part_name.dart';

/// Whether the scores of [piece] are shown for each way of playing: always for
/// two hands, and for the drums once part of the kit was left out.
bool hasWays(PlayedPiece piece) => piece.instrument == AppInstrument.drums
    ? piece.partBests.isNotEmpty
    : !piece.oneHanded;

/// The colour of the scores made this [way].
Color wayColor(CymbraTokens tokens, PlayedWay way) => switch (way) {
  PlayedWay.rightHand || PlayedWay.partOfKit => tokens.rightScore,
  PlayedWay.leftHand => tokens.leftScore,
  PlayedWay.whole => tokens.wholeScore,
};

/// What [way] is called next to a score of [piece].
String wayName(AppLocalizations l10n, PlayedPiece piece, PlayedWay way) =>
    switch (way) {
      PlayedWay.rightHand => l10n.summaryHands('right'),
      PlayedWay.leftHand => l10n.summaryHands('left'),
      PlayedWay.partOfKit => switch (piece.partBest) {
        final best? => runPartName(l10n, best.part),
        null => l10n.wayPartOfKit,
      },
      PlayedWay.whole => l10n.wayWhole(wholeName(piece)),
    };

/// The word for the whole of [piece] in the texts that say `kit` or `hands`.
String wholeName(PlayedPiece piece) =>
    piece.instrument == AppInstrument.drums ? 'kit' : 'hands';

/// The scores of [piece] for each way of playing it.
List<WayScore> wayScores(BuildContext context, PlayedPiece piece) {
  final l10n = AppLocalizations.of(context);
  final tokens = context.tokens;
  final drums = piece.instrument == AppInstrument.drums;
  return [
    for (final way
        in drums
            ? const [PlayedWay.partOfKit, PlayedWay.whole]
            : const [PlayedWay.rightHand, PlayedWay.leftHand, PlayedWay.whole])
      _score(l10n, tokens, piece, way, drums: drums),
  ];
}

WayScore _score(
  AppLocalizations l10n,
  CymbraTokens tokens,
  PlayedPiece piece,
  PlayedWay way, {
  required bool drums,
}) {
  final best = piece.bestOf(way);
  final value = best == null ? 0 : shownScore(best);
  final name = wayName(l10n, piece, way);
  return (
    name: name,
    letters: drums ? null : wayLetters(l10n, way),
    color: wayColor(tokens, way),
    onColor: way == PlayedWay.leftHand ? tokens.onLeftScore : tokens.onScore,
    score: best == null ? null : l10n.homeScore(value),
    value: value,
    whole: way == PlayedWay.whole,
    mastered: way == PlayedWay.whole && piece.mastered,
    semanticLabel: best == null
        ? l10n.wayNotPlayed(name)
        : l10n.homePartScore(name, value),
  );
}

String wayLetters(AppLocalizations l10n, PlayedWay way) =>
    l10n.wayMark(switch (way) {
      PlayedWay.leftHand => 'left',
      PlayedWay.rightHand => 'right',
      _ => 'both',
    });

/// The score a piece is listed with, and the way it was played: the whole piece
/// first, else the best of its parts. Null while it has none.
({int score, PlayedWay way})? listedScore(PlayedPiece? piece) =>
    switch ((piece?.best, piece?.partBest)) {
      (final best?, _) => (score: shownScore(best), way: PlayedWay.whole),
      (_, final part?) => (
        score: shownScore(part.score),
        way: PlayedWay.of(part.part),
      ),
      _ => null,
    };

/// The mark of the hands in front of a listed score: none for the drums, for a
/// piece of one hand, nor once it is mastered.
class ListedWayMark extends StatelessWidget {
  const ListedWayMark({super.key, required this.way, this.large = false});

  final PlayedWay way;
  final bool large;

  static bool isFor(PlayedPiece piece) =>
      piece.instrument != AppInstrument.drums &&
      !piece.oneHanded &&
      !piece.mastered;

  @override
  Widget build(BuildContext context) => WayMark(
    letters: wayLetters(AppLocalizations.of(context), way),
    color: wayColor(context.tokens, way),
    onColor: way == PlayedWay.leftHand
        ? context.tokens.onLeftScore
        : context.tokens.onScore,
    large: large,
  );
}
