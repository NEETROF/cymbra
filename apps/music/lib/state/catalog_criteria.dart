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
import 'package:freezed_annotation/freezed_annotation.dart';

import '../services/catalog_service.dart';
import 'score_catalog.dart';
import 'search_text.dart';

part 'catalog_criteria.freezed.dart';

/// How many pieces of the drum kit a score may need (change:
/// extend-music-catalogue-filters).
enum KitSize {
  small(max: 3),
  medium(max: 5),

  /// Says something the two others do not: more than five.
  full(min: 6);

  const KitSize({this.min, this.max});
  final int? min;
  final int? max;
}

/// The three tempos of the filter, in beats per minute. The same limits name
/// the tempo of a piece on its card.
enum TempoBand {
  slow(max: 75),
  moderate(min: 76, max: 120),
  fast(min: 121);

  const TempoBand({this.min, this.max});
  final int? min;
  final int? max;

  static TempoBand of(int bpm) => values.firstWhere((b) => b._holds(bpm));

  bool _holds(int bpm) => bpm >= (min ?? bpm) && bpm <= (max ?? bpm);
}

/// One filter that can be removed on its own.
enum CatalogFilter {
  level,
  rhythm,
  span,
  kit,
  tempo,
  chords,
  tuplets,
  dotted,
  openHiHat,
  composer,
}

/// Every filter of the catalogue. A `null` or `false` filter asks for nothing.
@freezed
abstract class CatalogCriteria with _$CatalogCriteria {
  const CatalogCriteria._();

  const factory CatalogCriteria({
    PracticeLevel? level,

    /// Fastest note allowed, as a division of the whole note: 4, 8 or 16.
    int? maxNoteValue,
    int? maxAmbitusSemitones,
    KitSize? kit,
    TempoBand? tempo,
    @Default(false) bool chords,
    @Default(false) bool tuplets,
    @Default(false) bool dotted,
    @Default(false) bool openHiHat,

    /// What the composers are searched by, and the name to show for it.
    @Default('') String author,
    @Default('') String authorName,
  }) = _CatalogCriteria;

  bool isSet(CatalogFilter filter) => switch (filter) {
    CatalogFilter.level => level != null,
    CatalogFilter.rhythm => maxNoteValue != null,
    CatalogFilter.span => maxAmbitusSemitones != null,
    CatalogFilter.kit => kit != null,
    CatalogFilter.tempo => tempo != null,
    CatalogFilter.chords => chords,
    CatalogFilter.tuplets => tuplets,
    CatalogFilter.dotted => dotted,
    CatalogFilter.openHiHat => openHiHat,
    CatalogFilter.composer => author.isNotEmpty,
  };

  /// The first filter set, in the order they are shown; `null` when none is.
  CatalogFilter? get first => CatalogFilter.values.where(isSet).firstOrNull;

  CatalogCriteria without(CatalogFilter filter) => switch (filter) {
    CatalogFilter.level => copyWith(level: null),
    CatalogFilter.rhythm => copyWith(maxNoteValue: null),
    CatalogFilter.span => copyWith(maxAmbitusSemitones: null),
    CatalogFilter.kit => copyWith(kit: null),
    CatalogFilter.tempo => copyWith(tempo: null),
    CatalogFilter.chords => copyWith(chords: false),
    CatalogFilter.tuplets => copyWith(tuplets: false),
    CatalogFilter.dotted => copyWith(dotted: false),
    CatalogFilter.openHiHat => copyWith(openHiHat: false),
    CatalogFilter.composer => copyWith(author: '', authorName: ''),
  };

  /// What still makes sense once the player changes instrument.
  CatalogCriteria get forAnyInstrument => CatalogCriteria(
    level: level,
    maxNoteValue: maxNoteValue,
    tempo: tempo,
    tuplets: tuplets,
  );

  /// What applies to "Mes partitions". The app is not told whether a score has
  /// chords, tuplets or dotted notes, so these would empty the list.
  CatalogCriteria get forShelf =>
      copyWith(chords: false, tuplets: false, dotted: false);

  CatalogFilters toServer(ScoreInstrument? instrument) => CatalogFilters(
    instrument: instrument,
    maxNoteValue: maxNoteValue,
    hasChords: chords ? true : null,
    hasTuplets: tuplets ? true : null,
    hasDotted: dotted ? true : null,
    maxAmbitusSemitones: maxAmbitusSemitones,
    minBpm: tempo?.min,
    maxBpm: tempo?.max,
    minKitPieces: kit?.min,
    maxKitPieces: kit?.max,
    hasOpenHiHat: openHiHat ? true : null,
  );

  /// Whether one of the player's own scores passes. The server never sees them,
  /// so every filter it applies has its twin here, with the same rule: what is
  /// unknown never matches.
  bool matches(CatalogEntry e) =>
      matchesNames(author, [e.composer]) &&
      (level == null || e.level == level) &&
      _atMost(e.minNoteValue, maxNoteValue) &&
      _atMost(_span(e), maxAmbitusSemitones) &&
      _within(e.tempoBpm, tempo?.min, tempo?.max) &&
      _within(e.kitPieces, kit?.min, kit?.max) &&
      (!openHiHat || e.hasOpenHiHat == true) &&
      // The app is not told these about the player's own scores.
      !(chords || tuplets || dotted);

  static int? _span(CatalogEntry e) => switch ((e.lowestMidi, e.highestMidi)) {
    (final low?, final high?) => high - low,
    _ => null,
  };

  static bool _atMost(int? value, int? max) => _within(value, null, max);

  static bool _within(int? value, int? min, int? max) {
    if (min == null && max == null) return true;
    return value != null && value >= (min ?? value) && value <= (max ?? value);
  }
}
