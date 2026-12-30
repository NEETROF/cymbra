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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/message_dialog.dart' show showCymbraDialog;
import '../components/piece_card.dart' show LevelBars;
import '../components/score_bar.dart';
import '../components/swap_window.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/app_area.dart';
import '../state/home_pieces.dart';
import '../state/instrument_context.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/run_part_name.dart';
import 'open_area.dart';

/// Makes sure [entry] has a place before it is played: with the three taken, the
/// player says which piece leaves. False when they keep the three: [entry] must
/// then not open.
///
/// Drawings: `Refonte-echange-*`, `Refonte-batterie-echange-catalogue-*`.
Future<bool> askForPlace(
  BuildContext context,
  WidgetRef ref,
  CatalogEntry entry,
) async {
  final pieces = ref.read(recentPiecesProvider).valueOrNull;
  if (pieces == null) return true;
  final instrument = switch (entry.instrument) {
    ScoreInstrument.percussion => AppInstrument.drums,
    null => ref.read(effectiveInstrumentContextProvider),
    _ => AppInstrument.keyboard,
  };
  final steps = ref.read(practiceStepsProvider);
  final swap = ref.read(pendingSwapProvider.notifier)..clear();
  if (!needsSwap(pieces, entry, instrument, steps)) return true;
  final leaving = await showCymbraDialog<String>(
    context,
    builder: (_) => RedesignTheme(
      child: _WhichLeaves(
        arriving: entry,
        steps: steps,
        pieces: [
          for (final p in pieces)
            if (p.holdsPlace && p.instrument == instrument) p,
        ],
      ),
    ),
  );
  if (leaving == null) return false;
  swap.choose(leaving: leaving, arriving: entry.id);
  return true;
}

/// Asks which piece takes the place of [leaving], one of the home.
///
/// Drawings: `Refonte-echange-accueil-*`, `Refonte-batterie-echange-accueil-*`.
///
/// The caller leads to the catalogue when that is what the player chose.
Future<SwapChoice?> askForArriving(BuildContext context, PlayedPiece leaving) =>
    showCymbraDialog<SwapChoice>(
      context,
      builder: (_) => RedesignTheme(child: _WhichTakes(leaving: leaving)),
    );

/// What came out of the swap window; null when the piece keeps its place.
enum SwapChoice { swapped, catalogue }

/// [askForArriving] from the home.
Future<void> showSwapFromHome(
  BuildContext context,
  WidgetRef ref,
  PlayedPiece leaving,
) async {
  final choice = await askForArriving(context, leaving);
  if (choice != SwapChoice.catalogue || !context.mounted) return;
  await goToArea(context, ref, AppArea.catalogue);
}

class _WhichLeaves extends StatelessWidget {
  const _WhichLeaves({
    required this.arriving,
    required this.steps,
    required this.pieces,
  });

  final CatalogEntry arriving;
  final PracticeSteps steps;
  final List<PlayedPiece> pieces;

  /// The part that is good enough while the whole is not.
  static PartBest? _part(PlayedPiece piece, PracticeSteps steps) =>
      switch (piece.partBest) {
        final best? when isFreed(best.score, steps) => best,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final title = arriving.displayTitle(l10n);
    final part = pieces.map((p) => _part(p, steps)).nonNulls.firstOrNull;
    final sentence = switch ((part, compact)) {
      (null, true) => l10n.swapKeptShort,
      (null, false) => l10n.swapKept,
      (final part?, true) when part.part.hand != null =>
        l10n.swapKeptHandsShort,
      (final part?, false) when part.part.hand != null => l10n.swapKeptHands,
      (_, true) => l10n.swapKeptKitShort,
      (_, false) => l10n.swapKeptKit,
    }(steps.free);
    final kept = Text(
      sentence,
      style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
    );
    void keep() => Navigator.of(context).pop();
    final keepLabel = Text(l10n.swapKeepAll(pieces.length));
    return SwapWindow(
      title: l10n.swapPlacesTaken(pieces.length),
      text: l10n.swapWhichLeaves,
      piece: title,
      rows: [
        for (final piece in pieces)
          SwapRow(
            openingNotes: piece.entry.openingNotes,
            drums: piece.instrument == AppInstrument.drums,
            timeSignature: piece.entry.timeSig,
            title: piece.entry.displayTitle(l10n),
            state: piece.best == null && _part(piece, steps) != null
                ? null
                : _State(piece.entry, piece, steps),
            note: switch (_part(piece, steps)) {
              null => null,
              final best => (
                text: _why(l10n, best),
                color: best.part.hand == 'right'
                    ? tokens.rightHand
                    : tokens.leftHand,
              ),
            },
            action: l10n.swapExchange,
            actionIcon: Icons.swap_horiz,
            actionLabel: l10n.swapExchangeFor(
              piece.entry.displayTitle(l10n),
              title,
            ),
            onPressed: () => Navigator.of(context).pop(piece.entry.id),
          ),
      ],
      foot: compact
          ? Row(
              spacing: Gaps.md,
              children: [
                Expanded(child: kept),
                ButtonScale(
                  size: ButtonSize.small,
                  child: TextButton(
                    onPressed: keep,
                    style: TextButton.styleFrom(foregroundColor: tokens.text),
                    child: keepLabel,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gaps.lg,
              children: [
                kept,
                OutlinedButton(onPressed: keep, child: keepLabel),
              ],
            ),
    );
  }

  static String _why(AppLocalizations l10n, PartBest best) {
    final score = shownScore(best.score);
    if (best.part.hand case final hand?) {
      return l10n.swapMissingHand(score, hand);
    }
    final part = runPartName(l10n, best.part);
    return l10n.swapMissingPiece(
      score,
      part.substring(0, 1).toLowerCase() + part.substring(1),
    );
  }
}

class _WhichTakes extends ConsumerWidget {
  const _WhichTakes({required this.leaving});

  final PlayedPiece leaving;

  static const _atMost = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final steps = ref.watch(practiceStepsProvider);
    final unreachable =
        ref.watch(unreachablePiecesProvider).valueOrNull ?? const <String>{};
    final title = leaving.entry.displayTitle(l10n);
    // Those set aside first, then included ones.
    final candidates = <(CatalogEntry, PlayedPiece?)>[
      for (final p
          in ref.watch(recentPiecesOfInstrumentProvider).valueOrNull ??
              const <PlayedPiece>[])
        if (groupOf(p, steps) == PieceGroup.setAside &&
            !p.isAnyOf(leaving.ids) &&
            !unreachable.contains(p.entry.id))
          (p.entry, p),
      for (final entry
          in ref.watch(piecesToDiscoverProvider).valueOrNull ??
              const <CatalogEntry>[])
        (entry, null),
    ].take(_atMost);
    final score = leaving.best;
    final keep = OutlinedButton(
      onPressed: () => Navigator.of(context).pop(),
      child: Text(
        l10n.swapKeepOne(title),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final all = FilledButton.icon(
      onPressed: () => Navigator.of(context).pop(SwapChoice.catalogue),
      icon: const Icon(Icons.search),
      label: Text(
        l10n.swapCatalogue,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return SwapWindow(
      title: l10n.swapWhichTakes,
      text: (title) => score == null
          ? l10n.swapSetAsideUnscored(title)
          : l10n.swapSetAside(title, shownScore(score)),
      piece: title,
      rows: [
        for (final (entry, played) in candidates)
          SwapRow(
            openingNotes: entry.openingNotes,
            drums: leaving.instrument == AppInstrument.drums,
            timeSignature: entry.timeSig,
            title: entry.displayTitle(l10n),
            state: _State(entry, played, steps),
            action: l10n.swapChoose,
            actionLabel: l10n.swapChooseFor(entry.displayTitle(l10n), title),
            onPressed: () {
              unawaited(
                ref
                    .read(recentPiecesProvider.notifier)
                    .swap(
                      leaving: leaving.entry.id,
                      arriving: entry,
                      isPercussion: leaving.instrument == AppInstrument.drums,
                    ),
              );
              Navigator.of(context).pop(SwapChoice.swapped);
            },
          ),
      ],
      foot: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: Gaps.md,
        children: compact
            ? [Flexible(child: keep), Flexible(child: all)]
            : [Expanded(child: keep), Expanded(child: all)],
      ),
    );
  }
}

/// The score of a piece with its bar, or its level when it was never finished.
class _State extends StatelessWidget {
  const _State(this.entry, this.played, this.steps);

  final CatalogEntry entry;
  final PlayedPiece? played;
  final PracticeSteps steps;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final best = played?.best;
    if (best == null) {
      final level = entry.level.localizedLabel(l10n);
      return Row(
        spacing: Gaps.sm,
        children: [
          LevelBars(level: entry.level.index + 1),
          Flexible(
            child: Text(
              played == null || played!.onlyChosen
                  ? l10n.swapNeverPlayed(level)
                  : '$level · ${l10n.homeNoScore}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
            ),
          ),
        ],
      );
    }
    final score = shownScore(best);
    return Row(
      spacing: 10,
      children: [
        ExcludeSemantics(
          child: Text(
            l10n.homeScore(score),
            style: context.type.muted(
              compact ? TextSize.s13 : TextSize.s16,
              weight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: ScoreBar(
            value: score / 100,
            steps: [steps.free / 100, steps.mastered / 100],
            semanticLabel: l10n.homeScoreSteps(
              score,
              steps.free,
              steps.mastered,
            ),
          ),
        ),
      ],
    );
  }
}
