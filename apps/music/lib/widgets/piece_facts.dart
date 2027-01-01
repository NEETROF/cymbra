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

import '../components/piece_panel.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/score_upload_service.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../layout/device_class.dart';
import 'score_card.dart';

/// What the panel of the catalogue says about [entry]. Nothing is said of what
/// is not known.
List<PieceFact> pieceFacts(
  BuildContext context,
  CatalogEntry entry, {
  List<ScoreCollection> collections = const [],
}) {
  final l10n = AppLocalizations.of(context);
  final compact = context.metrics.compact;
  // The line under the picture has room for short words only.
  final short = compact || context.isUpright;
  final drums = entry.instrument == ScoreInstrument.percussion;
  final bpm = entry.tempoBpm;
  final note = _noteName(entry.minNoteValue);
  final level = (
    label: l10n.catalogueLevel,
    value: entry.level.localizedLabel(l10n),
  );
  final tempo = bpm == null
      ? null
      : (
          label: l10n.scoreHubTempo,
          value: short
              ? '${tempoWord(l10n, bpm)}, $bpm'
              : l10n.catalogueTempoFact(tempoWord(l10n, bpm)!, bpm),
        );
  final rhythm = note == null
      ? null
      : (
          label: l10n.catalogueRhythm,
          value: short
              ? l10n.catalogueRhythmShort(note)
              : l10n.catalogueRhythmFact(note),
        );
  if (compact) return [level, ?tempo, ?rhythm];
  final range = drums ? null : _range(l10n, entry);
  final source = scoreSource(entry, l10n);
  final inside = _collectionsOf(entry, collections);
  final kit = drums ? entry.kitPieces : null;
  final reach = switch ((range, kit)) {
    (final range?, _) => (label: l10n.catalogueRange, value: range),
    (_, final pieces?) => (
      label: l10n.catalogueKit,
      value: l10n.catalogueKitFact(pieces),
    ),
    _ => null,
  };
  final length = switch (entry.measureCount) {
    final measures? => (
      label: l10n.catalogueLength,
      value: l10n.catalogueLengthFact(measures),
    ),
    null => null,
  };
  // Beside the picture, the one with the longest words.
  final first = context.isUpright ? reach ?? length : null;
  return [
    ?first,
    level,
    ?tempo,
    ?rhythm,
    if (reach != first) ?reach,
    if (length != first) ?length,
    if (inside.length == 1)
      (label: l10n.catalogueCollection, value: inside.single)
    else if (inside.isNotEmpty)
      (label: l10n.collectionsShort, value: '${inside.length}'),
    if (entry.isContributed)
      (label: l10n.cataloguePublic, value: ownState(l10n, entry).label)
    else if (source != null)
      (label: l10n.catalogueSource, value: source),
  ];
}

List<String> _collectionsOf(
  CatalogEntry entry,
  List<ScoreCollection> collections,
) => [
  for (final c in collections)
    if (entry.collectionIds.contains(c.id)) c.name,
];

/// The two sentences a phone has room for about one of the player's scores:
/// the names of several collections are left to the window that ticks them.
List<String> ownNotes(
  AppLocalizations l10n,
  CatalogEntry entry,
  List<ScoreCollection> collections,
) => [
  ...switch (_collectionsOf(entry, collections)) {
    [] => const [],
    [final name] => [l10n.catalogueInCollection(name)],
    final several => [l10n.catalogueInCollections(several.length)],
  },
  ownState(l10n, entry).sentence,
];

/// Where one of the player's scores stands with the public catalogue.
({String label, String sentence, IconData icon, PieceMarkTone tone}) ownState(
  AppLocalizations l10n,
  CatalogEntry entry,
) => switch (entry.proposalStatus) {
  _ when entry.isPrivateUse => (
    label: l10n.cataloguePrivate,
    sentence: l10n.catalogueNotePrivate,
    icon: Icons.lock,
    tone: PieceMarkTone.quiet,
  ),
  null => (
    label: l10n.catalogueNotProposed,
    sentence: l10n.catalogueNoteNotProposed,
    icon: Icons.person,
    tone: PieceMarkTone.quiet,
  ),
  'accepted' => (
    label: l10n.catalogueAccepted,
    sentence: l10n.catalogueNoteAccepted,
    icon: Icons.check_circle,
    tone: PieceMarkTone.quiet,
  ),
  'rejected' => (
    label: l10n.catalogueRefused,
    sentence: l10n.catalogueNoteRefused,
    icon: Icons.highlight_off,
    tone: PieceMarkTone.error,
  ),
  _ => (
    label: l10n.cataloguePending,
    sentence: l10n.catalogueNotePending,
    icon: Icons.schedule,
    tone: PieceMarkTone.accent,
  ),
};

/// The case of the messages about the fastest note.
String? _noteName(int? value) => switch (value) {
  null => null,
  1 => 'whole',
  2 => 'half',
  4 => 'quarter',
  8 => 'eighth',
  16 => 'sixteenth',
  32 => 'thirtySecond',
  _ => 'other',
};

String? _range(AppLocalizations l10n, CatalogEntry entry) {
  final (low, high) = (entry.lowestMidi, entry.highestMidi);
  if (low == null || high == null || high < low) return null;
  final octaves = (high - low) ~/ 12;
  return switch ((high - low) % 12) {
    0 when octaves > 0 => l10n.catalogueRangeExact(octaves),
    > 6 => l10n.catalogueRangeAlmost(octaves + 1),
    _ when octaves == 0 => l10n.catalogueRangeSmall,
    _ => l10n.catalogueRangeOver(octaves),
  };
}
