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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/piece_row.dart';
import '../components/piece_tile.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/playable_now.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'score_card.dart';

/// [child], with what can be played instead: under it, or beside it on a phone.
/// Nothing is added when there is nothing to play.
///
/// Drawings: `Refonte-etat-lecteur-absent-*`.
class WithPlayableNow extends StatelessWidget {
  const WithPlayableNow({
    super.key,
    required this.entries,
    this.bests = const {},
    required this.onOpen,
    required this.child,
  });

  final List<CatalogEntry> entries;

  /// The best score of a piece by its id, when it has one.
  final Map<String, int> bests;
  final ValueChanged<CatalogEntry> onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return child;
    return context.metrics.compact ? _beside(context) : _under(context);
  }

  Widget _beside(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.xl,
      children: [
        Expanded(child: child),
        SizedBox(
          width: math.min(300, constraints.maxWidth * .48),
          child: ListView(
            padding: const EdgeInsets.only(top: Gaps.xs),
            children: [
              const _Heading(),
              const SizedBox(height: 10),
              // Three fill the height of the drawing.
              for (final entry in entries.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: Gaps.sm),
                  child: _piece(context, entry),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _under(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final words = PieceTile.wordsHeight(context);
      // As drawn, and lower in a small window, where the message comes first.
      final share = context.byFormat(phone: 0, tablet: .254, desktop: .285);
      final paper = (constraints.maxHeight * share).clamp(110.0, 224.0);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: child),
          const SizedBox(height: Gaps.xl),
          const _Heading(),
          const SizedBox(height: Gaps.md),
          SizedBox(
            height: paper + words,
            child: Row(
              spacing: 18,
              children: [
                for (var i = 0; i < kPlayableNowCount; i++)
                  Expanded(
                    child: i < entries.length
                        ? _piece(context, entries[i])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _piece(BuildContext context, CatalogEntry entry) {
    final l10n = AppLocalizations.of(context);
    final title = entry.displayTitle(l10n);
    final key = Key('playable-${entry.id}');
    final drums = entry.instrument == ScoreInstrument.percussion;
    final compact = context.metrics.compact;
    final subtitle = switch (bests[entry.id]) {
      null => scoreSubtitle(entry, l10n),
      final score when score < kReplayFrom && !compact =>
        l10n.playerPlayableResumeAt(score),
      final score => l10n.homeScore(score),
    };
    void open() => onOpen(entry);
    return compact
        ? PieceRow(
            key: key,
            openingNotes: entry.openingNotes,
            drums: drums,
            timeSignature: entry.timeSig,
            title: title,
            subtitle: subtitle,
            playLabel: l10n.cataloguePlayTitle(title),
            onPlay: open,
          )
        : PieceTile(
            key: key,
            small: true,
            openingNotes: entry.openingNotes,
            drums: drums,
            timeSignature: entry.timeSig,
            title: title,
            subtitle: subtitle,
            playLabel: l10n.cataloguePlayTitle(title),
            onPlay: open,
          );
  }
}

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      AppLocalizations.of(context).playerPlayableNow,
      style: context.metrics.compact
          ? context.type.text(TextSize.s14, weight: FontWeight.w700)
          : context.type.title(TitleSize.s24, weight: FontWeight.w700),
    ),
  );
}
