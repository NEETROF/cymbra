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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/gen/app_localizations.dart';
import 'catalog_names.dart';
import 'drums_access.dart';

part 'score_catalog.g.dart';

/// Practice difficulty of a bundled score.
enum PracticeLevel { beginner, intermediate, advanced }

/// Instrument family of a score (change: add-drums-access). Mirrors the wire
/// values `keyboard` | `percussion`; an unrecorded/`unknown` instrument is
/// represented as `null` on [CatalogEntry] and shows nothing in the UI.
enum ScoreInstrument { keyboard, percussion }

/// Maps a wire instrument (`keyboard` | `percussion` | `unknown`/absent) to
/// [ScoreInstrument]; anything undeterminable maps to `null` (show nothing).
ScoreInstrument? scoreInstrumentFromWire(String? s) => switch (s) {
  'keyboard' => ScoreInstrument.keyboard,
  'percussion' => ScoreInstrument.percussion,
  _ => null,
};

/// Localized label for a [ScoreInstrument] ("Keyboard" / "Drums").
extension ScoreInstrumentLabel on ScoreInstrument {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ScoreInstrument.keyboard => l10n.instrumentKeyboard,
    ScoreInstrument.percussion => l10n.instrumentDrums,
  };
}

/// Human-readable label for a [PracticeLevel].
extension PracticeLevelLabel on PracticeLevel {
  String get label => switch (this) {
    PracticeLevel.beginner => 'Beginner',
    PracticeLevel.intermediate => 'Intermediate',
    PracticeLevel.advanced => 'Advanced',
  };

  /// Localized label (use in the UI; [label] is only a debug/fallback string).
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    PracticeLevel.beginner => l10n.levelBeginner,
    PracticeLevel.intermediate => l10n.levelIntermediate,
    PracticeLevel.advanced => l10n.levelAdvanced,
  };
}

/// The identity a piece is keyed by outside the app — the BACKEND id the server
/// ranks and aggregates by (change: add-play-leaderboards), and the key its
/// device-local per-score data is stored under: the bare catalog UUID
/// ([CatalogEntry.catalogId]) for a public catalog score — what the leaderboard's
/// accepted-catalog check matches — else the upload id, else the app id, else the
/// piece [title]. [CatalogEntry.id] is namespaced (`catalog-…`/`contrib-…`), so it
/// must never be used on its own. Pure, so every caller resolves the same id.
String pieceIdentityOf(CatalogEntry? entry, String? title) =>
    entry?.catalogId ?? entry?.contributedId ?? entry?.id ?? title ?? 'demo';

/// One entry in the bundled score catalog: a public-domain MusicXML asset
/// tagged with display metadata and a practice level.
class CatalogEntry {
  /// Stable identifier (used as a list key and selection identity).
  final String id;

  /// The original title, empty when the score has none. Identifies the piece;
  /// to SHOW it use [displayTitle].
  final String title;

  /// The original composer. To show it use [displayComposer].
  final String composer;

  /// The title and composer by language code (change:
  /// localize-music-catalog-names). Every language is kept, so a language change
  /// needs no new request. Empty for bundled scores and uploads.
  final Map<String, LocalizedName> localizedNames;

  /// Bundle path of the uncompressed `.musicxml`/`.xml` asset. Empty for a
  /// user-contributed score, whose bytes come from the backend instead.
  final String assetPath;
  final PracticeLevel level;

  /// Backend id when this entry is a user-contributed score (loaded via the
  /// backend byte source); `null` for a bundled-catalog entry.
  final String? contributedId;

  /// Backend catalog id when this entry is a public-catalog score saved from the
  /// Score Hub (loaded via the catalog byte source); `null` otherwise.
  final String? catalogId;

  // Attribution + musical facets used to generate the cover art and the
  // attribution line (all optional; `null`/absent for bundled scores or until a
  // catalog row is backfilled). See widgets/score_card.dart.
  final String? source;
  final String? arranger;
  final int? minNoteValue;
  final int? tempoBpm;
  final int? noteCount;
  final int? lowestMidi;
  final int? highestMidi;
  final String? timeSig;
  final int? keyFifths;

  /// The score's instrument family (change: add-drums-access); `null` when
  /// unknown/unrecorded — the card then shows no instrument indication.
  final ScoreInstrument? instrument;

  /// For a contributed (upload) entry: whether it is in the user's favorites.
  /// Meaningless (and `true`) for bundled/catalog entries.
  final bool favorite;

  /// For an upload: the handle of the account that uploaded it (attribution
  /// "{handle} · Cymbra"); `null` for bundled/catalog entries.
  final String? uploaderHandle;

  /// For an upload: its public-catalog proposal state — `null` (not proposed),
  /// `pending` / `accepted` / `rejected` (change: add-score-catalog-proposal). Drives
  /// the propose action + status tag on the "mes partitions" card.
  final String? proposalStatus;

  /// The moderator's rejection reason, shown when [proposalStatus] is `rejected`.
  final String? proposalRejectionReason;

  /// For one of the caller's own uploads, the rights basis it was imported under
  /// (change: add-private-score-catalog). `private_use` means the score can never
  /// be shared or proposed, so no such affordance is offered. Null for catalog
  /// entries, which are not the caller's private files.
  final String? rightsBasis;

  /// For an `accepted` user-proposed catalog score: the proposer's public handle,
  /// shown as a "proposé par @pseudo" credit (change: add-score-catalog-proposal).
  /// `null` for a crawler-ingested score or when the proposer kept their profile
  /// private — the server gates this fail-closed, so the app just shows what it gets.
  final String? contributorCredit;

  /// For a catalog score: a server-rendered audio teaser exists (change:
  /// add-score-daily-access-rewards) — enables the "listen" control of the
  /// unlock flow without a probe. `false` for bundled/upload entries.
  final bool hasPreview;

  /// The first notes as text (change: add-music-opening-notes), read by
  /// `OpeningNotes.tryParse`; `null` when none are known.
  final String? openingNotes;

  /// Number of measures (change: extend-music-list-details); `null` when unknown.
  final int? measureCount;

  /// The collections it is in, newest first (change: extend-music-list-details).
  /// Empty as well when the server does not send them.
  final List<String> collectionIds;

  /// What a player must own to play it, and whether the hi-hat opens (change:
  /// extend-music-catalogue-filters); `null` when unknown or not a drum score.
  final int? kitPieces;
  final bool? hasOpenHiHat;

  const CatalogEntry({
    required this.id,
    required this.title,
    required this.composer,
    required this.level,
    this.localizedNames = const {},
    this.assetPath = '',
    this.contributedId,
    this.catalogId,
    this.source,
    this.arranger,
    this.minNoteValue,
    this.tempoBpm,
    this.noteCount,
    this.lowestMidi,
    this.highestMidi,
    this.timeSig,
    this.keyFifths,
    this.instrument,
    this.favorite = true,
    this.uploaderHandle,
    this.rightsBasis,
    this.proposalStatus,
    this.proposalRejectionReason,
    this.contributorCredit,
    this.hasPreview = false,
    this.openingNotes,
    this.measureCount,
    this.collectionIds = const [],
    this.kitPieces,
    this.hasOpenHiHat,
  });

  /// The title in [language], else in English, else the original (may be empty).
  String titleIn(String language) =>
      resolveCatalogName(localizedNames, language, title, (n) => n.title);

  /// The title to show in the app's current language.
  String displayTitle(AppLocalizations l10n) {
    final name = titleIn(l10n.localeName);
    return name.isEmpty ? l10n.scoreUntitled : name;
  }

  /// The composer to show in the app's current language, following the same
  /// order as the title but independently of it. Empty when unknown.
  String displayComposer(AppLocalizations l10n) => resolveCatalogName(
    localizedNames,
    l10n.localeName,
    composer,
    (n) => n.composer,
  );

  /// Whether this is one of the caller's own uploads imported for their strictly
  /// personal use (change: add-private-score-catalog): it can never be shared or
  /// proposed, so no such affordance is offered for it.
  bool get isPrivateUse => rightsBasis == 'private_use';

  /// Whether this is a user upload (byte-sourced) rather than a bundled score.
  bool get isContributed => contributedId != null;

  /// Whether this is a saved public-catalog score (byte-sourced from the
  /// catalog) rather than a bundled or contributed score.
  bool get isCatalog => catalogId != null;

  /// The same piece, in the collections [ids].
  CatalogEntry filedIn(List<String> ids) => CatalogEntry(
    id: id,
    title: title,
    composer: composer,
    level: level,
    localizedNames: localizedNames,
    assetPath: assetPath,
    contributedId: contributedId,
    catalogId: catalogId,
    source: source,
    arranger: arranger,
    minNoteValue: minNoteValue,
    tempoBpm: tempoBpm,
    noteCount: noteCount,
    lowestMidi: lowestMidi,
    highestMidi: highestMidi,
    timeSig: timeSig,
    keyFifths: keyFifths,
    instrument: instrument,
    favorite: favorite,
    uploaderHandle: uploaderHandle,
    rightsBasis: rightsBasis,
    proposalStatus: proposalStatus,
    proposalRejectionReason: proposalRejectionReason,
    contributorCredit: contributorCredit,
    hasPreview: hasPreview,
    openingNotes: openingNotes,
    measureCount: measureCount,
    collectionIds: ids,
    kitPieces: kitPieces,
    hasOpenHiHat: hasOpenHiHat,
  );

  @override
  int get hashCode => id.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CatalogEntry &&
          runtimeType == other.runtimeType &&
          id == other.id;
}

/// The curated catalog of bundled scores. Exposed through a provider so tests
/// can override it with in-memory entries (no asset bundle).
///
/// The bundled DRUM scores are listed only while the drum feature is visible
/// (change: add-instrument-context): their bytes ship in every binary, but
/// while `drums.enabled` is off for this caller they appear in no listing —
/// this provider is the single source every listing reads, so the gate holds
/// everywhere at once.
@riverpod
List<CatalogEntry> scoreCatalog(Ref ref) {
  final drumsVisible = ref.watch(drumsEnabledProvider);
  return [
    for (final e in _bundledEntries)
      if (e.instrument != ScoreInstrument.percussion || drumsVisible) e,
  ];
}

/// The piece shipped in the app under [id], drums included whoever may see them.
CatalogEntry? includedPiece(String id) =>
    _bundledEntries.where((e) => e.id == id).firstOrNull;

/// The piece a lesson plays under [id]: one of the app, or one that only lessons
/// use and no list shows (change: add-music-piece-lessons).
CatalogEntry? lessonPiece(String id) =>
    lessonOnlyPieces.where((e) => e.id == id).firstOrNull ?? includedPiece(id);

/// The pieces shipped only for the lessons, which the credits name too.
const List<CatalogEntry> lessonOnlyPieces = [
  CatalogEntry(
    id: 'au-clair-de-la-lune',
    title: 'Au clair de la lune',
    composer: 'Traditional',
    assetPath: 'assets/scores/beginner/au_clair_de_la_lune.musicxml',
    level: PracticeLevel.beginner,
    openingNotes:
        '1 G2 0 4/4 C4/4 C4/4 C4/4 D4/4 | '
        'E4/2 D4/2 | '
        'C4/4 E4/4 D4/4 D4/4 | '
        'C4/1',
  ),
  CatalogEntry(
    id: 'mary-had-a-little-lamb',
    title: 'Mary Had a Little Lamb',
    composer: 'Traditional',
    assetPath: 'assets/scores/beginner/mary_had_a_little_lamb.musicxml',
    level: PracticeLevel.beginner,
    openingNotes:
        '1 G2 0 4/4 E4/4 D4/4 C4/4 D4/4 | '
        'E4/4 E4/4 E4/2 | '
        'D4/4 D4/4 D4/4 r/4 | '
        'E4/4 G4/4 G4/4 r/4',
  ),
  CatalogEntry(
    id: 'twinkle-simple',
    title: 'Twinkle, Twinkle (simple)',
    composer: 'Traditional',
    assetPath: 'assets/scores/beginner/twinkle_simple.musicxml',
    level: PracticeLevel.beginner,
    openingNotes:
        '1 G2 0 4/4 C4/4 C4/4 G4/4 G4/4 | '
        'A4/4 A4/4 G4/2 | '
        'F4/4 F4/4 E4/4 E4/4 | '
        'D4/4 D4/4 C4/2',
  ),
  CatalogEntry(
    id: 'frere-jacques',
    title: 'Frère Jacques',
    composer: 'Traditional',
    assetPath: 'assets/scores/beginner/frere_jacques.musicxml',
    level: PracticeLevel.beginner,
    openingNotes:
        '1 G2 0 4/4 C4/4 D4/4 E4/4 C4/4 | '
        'C4/4 D4/4 E4/4 C4/4 | '
        'E4/4 F4/4 G4/2 | '
        'E4/4 F4/4 G4/2',
  ),
];

// The first notes are written here because the server, which computes them for
// the catalogue, never sees these files.
const List<CatalogEntry> _bundledEntries = [
  CatalogEntry(
    id: 'ode-to-joy',
    title: 'Ode to Joy (theme)',
    composer: 'Ludwig van Beethoven',
    assetPath: 'assets/scores/beginner/ode_to_joy.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'fr': LocalizedName(title: 'Ode à la joie'),
      'es': LocalizedName(title: 'Himno a la alegría'),
      'it': LocalizedName(title: 'Inno alla gioia'),
    },
    openingNotes:
        '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | '
        'G4/4 F4/4 E4/4 D4/4 | '
        'C4/4 C4/4 D4/4 E4/4',
  ),
  CatalogEntry(
    id: 'twinkle',
    title: 'Twinkle, Twinkle, Little Star',
    composer: 'Traditional',
    assetPath: 'assets/scores/beginner/twinkle.musicxml',
    level: PracticeLevel.beginner,
    localizedNames: {
      'fr': LocalizedName(title: 'Ah ! vous dirai-je, maman'),
      'es': LocalizedName(title: 'Estrellita, ¿dónde estás?'),
      'it': LocalizedName(title: 'Brilla, brilla la stellina'),
    },
    openingNotes:
        '1 G2 0 2/4 C5/4 C5/4 | '
        'G5/4 G5/4 | '
        'A5/4 A5/4',
  ),
  // Four short traditional tunes authored for the learning path's piece
  // lessons (change: add-music-piece-lessons): each uses only what its unit
  // taught — the corpus test holds them to it.
  CatalogEntry(
    id: 'minuet-in-g',
    title: 'Minuet in G (BWV Anh. 114)',
    composer: 'Christian Petzold',
    assetPath: 'assets/scores/intermediate/minuet_in_g.musicxml',
    level: PracticeLevel.intermediate,
    localizedNames: {
      'fr': LocalizedName(title: 'Menuet en sol'),
      'es': LocalizedName(title: 'Minueto en sol'),
      'it': LocalizedName(title: 'Minuetto in sol'),
    },
    openingNotes:
        '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | '
        'D5/4 G4/4 G4/4 | '
        'E5/4 C5/8 D5/8 E5/8 F5/8',
  ),
  CatalogEntry(
    id: 'arabesque-l-66-no-1-in-e-major',
    title: 'Arabesque, L. 66 No. 1 in E Major',
    composer: 'Claude Debussy',
    assetPath:
        'assets/scores/intermediate/arabesque-l-66-no-1-in-e-major.musicxml',
    level: PracticeLevel.intermediate,
  ),
  CatalogEntry(
    id: 'prelude-e-minor',
    title: 'Prelude No. 10 in E minor, BWV 855',
    composer: 'Johann Sebastian Bach',
    assetPath: 'assets/scores/advanced/prelude_e_minor.musicxml',
    level: PracticeLevel.advanced,
    localizedNames: {
      'fr': LocalizedName(
        title: 'Prélude n° 10 en mi mineur, BWV 855',
        composer: 'Jean-Sébastien Bach',
      ),
      'es': LocalizedName(title: 'Preludio n.º 10 en mi menor, BWV 855'),
      'it': LocalizedName(title: 'Preludio n. 10 in mi minore, BWV 855'),
    },
  ),
  // Bundled drum grooves (change: add-instrument-context) — authored for the
  // project (see assets/scores/CREDITS.md), listed only while drums are
  // visible.
  CatalogEntry(
    id: 'premiers-pas-batterie',
    title: 'Premiers pas',
    composer: 'Cymbra',
    assetPath: 'assets/scores/beginner/premiers_pas_batterie.musicxml',
    level: PracticeLevel.beginner,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'First Steps'),
      'es': LocalizedName(title: 'Primeros pasos'),
      'it': LocalizedName(title: 'Primi passi'),
      'fr': LocalizedName(title: 'Premiers pas'),
    },
    openingNotes:
        '1 P 0 4/4 G5x/4 C5+G5x/4 G5x/4 C5+G5x/4 & '
        'F4/4 r/4 F4/4 r/4',
  ),
  CatalogEntry(
    id: 'rock-basique',
    title: 'Rock basique',
    composer: 'Cymbra',
    assetPath: 'assets/scores/beginner/rock_basique.musicxml',
    level: PracticeLevel.beginner,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Basic Rock'),
      'es': LocalizedName(title: 'Rock básico'),
      'it': LocalizedName(title: 'Rock di base'),
      'fr': LocalizedName(title: 'Rock basique'),
    },
    openingNotes:
        '1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
        'F4/4 r/4 F4/4 r/4',
  ),
  CatalogEntry(
    id: 'groove-ouvert',
    title: 'Groove ouvert',
    composer: 'Cymbra',
    assetPath: 'assets/scores/intermediate/groove_ouvert.musicxml',
    level: PracticeLevel.intermediate,
    instrument: ScoreInstrument.percussion,
    localizedNames: {
      'en': LocalizedName(title: 'Open Groove'),
      'es': LocalizedName(title: 'Groove abierto'),
      'it': LocalizedName(title: 'Groove aperto'),
      'fr': LocalizedName(title: 'Groove ouvert'),
    },
    openingNotes:
        '1 P 0 4/4 G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 & '
        'F4/8 r/8 r/4 F4/8 F4/8 r/4',
  ),
  CatalogEntry(
    id: 'autour-des-futs',
    title: 'Autour des fûts',
    composer: 'Cymbra',
    assetPath: 'assets/scores/advanced/autour_des_futs.musicxml',
    level: PracticeLevel.advanced,
    instrument: ScoreInstrument.percussion,
  ),
];

/// The score the user picked in the library, or null before any selection.
/// Watched by the notation notifier to know which asset to load.
///
/// `keepAlive` so the selection survives the gap between the library setting it
/// and the partition screen mounting to watch it (an auto-dispose provider would
/// drop the state in that window).
@Riverpod(keepAlive: true)
class SelectedScore extends _$SelectedScore {
  @override
  CatalogEntry? build() => null;

  /// Records [entry] as the active score (drives the partition screen).
  void select(CatalogEntry entry) => state = entry;

  /// Clears the selection (change: add-client-transport-deadlines): cancelling
  /// the score-open wait clears it so the notation load's stale-entry guards
  /// discard the late result — no separate "cancelled" flag needed.
  void clear() => state = null;
}
