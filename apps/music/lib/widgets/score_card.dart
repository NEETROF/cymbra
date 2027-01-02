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

import '../components/piece_card.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/score_catalog.dart';
import '../state/score_preview_playback.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// A friendly name for a crawler source code, or `null` to omit (dev/unknown).
String? _sourceLabel(String? source) => switch (source) {
  'pdmx' => 'PDMX',
  'openscore' => 'OpenScore',
  'musetrainer' => 'MuseTrainer',
  'mutopia' => 'Mutopia',
  'eduardomourar' => 'GitHub · eduardomourar',
  // A user-proposed score has no dataset origin — it is credited to its proposer
  // instead, and only when they opted into a public profile (change:
  // add-score-catalog-proposal). Never surface the raw sentinel.
  null || '' || 'seed' || 'user-proposal' => null,
  final s => s,
};

/// Where a catalogue score comes from, and who arranged it; `null` when unknown.
String? scoreSource(CatalogEntry entry, AppLocalizations l10n) {
  final parts = [
    if (entry.contributorCredit case final credit? when credit.isNotEmpty)
      l10n.scoreContributorCredit(credit)
    else
      ?_sourceLabel(entry.source),
    if (entry.arranger case final arranger? when arranger.isNotEmpty)
      'arr. $arranger',
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// The line under the title: the composer, else that the player added it.
String scoreSubtitle(CatalogEntry entry, AppLocalizations l10n) {
  final composer = entry.displayComposer(l10n);
  return composer.isEmpty && entry.isContributed
      ? l10n.catalogueAddedByYou
      : composer;
}

/// How fast a piece is, in one word: the bands of the tempo filter. `null` when
/// its tempo is unknown.
String? tempoWord(AppLocalizations l10n, int? bpm) => switch (bpm) {
  null => null,
  <= 75 => l10n.scoreHubTempoSlow,
  <= 120 => l10n.scoreHubTempoModerate,
  _ => l10n.scoreHubTempoFast,
};

/// [entry] as a card of the redesign: its opening notes, its words in the app's
/// language, and the button that plays its extract when it has one.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`.
class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.entry,
    required this.onPressed,
    this.selected = false,
    this.showTempo = true,
    this.barsOnly = false,
    this.trailing,
  });

  final CatalogEntry entry;
  final VoidCallback onPressed;
  final bool selected;

  /// Left out when [trailing] needs the room.
  final bool showTempo;

  /// Whether the word of the level gives its room to [trailing].
  final bool barsOnly;

  /// At the end of the level line, such as a score.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final catalogId = entry.catalogId;
    return PieceCard(
      openingNotes: entry.openingNotes,
      drums: entry.instrument == ScoreInstrument.percussion,
      timeSignature: entry.timeSig,
      title: entry.displayTitle(l10n),
      subtitle: scoreSubtitle(entry, l10n),
      level: entry.level.index + 1,
      levelLabel: [
        entry.level.localizedLabel(l10n),
        // A row has no room for the tempo.
        if (showTempo && !context.metrics.compact)
          ?tempoWord(l10n, entry.tempoBpm),
      ].join(' · '),
      barsOnly: barsOnly,
      selected: selected,
      onPressed: onPressed,
      trailing: trailing,
      corner: entry.hasPreview && catalogId != null
          ? _PreviewDisc(
              catalogId: catalogId,
              title: entry.displayTitle(l10n),
              behind: selected ? context.tokens.raised : null,
            )
          : null,
    );
  }
}

/// Plays the extract of a piece from its card, or stops it.
class _PreviewDisc extends ConsumerWidget {
  const _PreviewDisc({
    required this.catalogId,
    required this.title,
    required this.behind,
  });

  final String catalogId;
  final String title;
  final Color? behind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final playback = ref.watch(scorePreviewPlaybackProvider);
    // Asked for, whether its sound has arrived or not: the same tap stops it.
    final active =
        playback.playingId == catalogId || playback.loadingId == catalogId;
    return DiscButton(
      key: Key('score-preview-$catalogId'),
      icon: active ? Icons.stop : Icons.play_arrow,
      label: active ? l10n.catalogPreviewStop : l10n.listenToExtractOf(title),
      behind: behind,
      onPressed: playback.missing.contains(catalogId)
          ? null
          : () => ref
                .read(scorePreviewPlaybackProvider.notifier)
                .toggle(catalogId),
    );
  }
}
