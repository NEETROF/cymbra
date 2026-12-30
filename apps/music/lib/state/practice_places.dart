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

import 'instrument_context.dart';
import 'player_data.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';
import 'session_summary.dart';

part 'practice_places.g.dart';

/// How many pieces are in progress at most, for each instrument (change:
/// add-music-practice-places).
const int placesPerInstrument = 3;

/// The scores that free a place and that master a piece, out of 100.
typedef PracticeSteps = ({int free, int mastered});

/// The one place where both steps are set.
@Riverpod(keepAlive: true)
PracticeSteps practiceSteps(Ref ref) => (free: 60, mastered: 90);

/// A score as the player reads it. The steps compare this one: a piece shown at
/// 60 % has its place freed.
int shownScore(double score) => score.round();

/// Which part of a piece a run left out of the score of the whole.
///
/// [hand] is `left` or `right` for a piano piece; [muted] holds the kit pieces
/// that were not played.
typedef RunPart = ({String? hand, Set<String> muted});

Map<String, dynamic> runPartToJson(RunPart part) => {
  'hand': ?part.hand,
  if (part.muted.isNotEmpty) 'muted': part.muted.toList(),
};

RunPart? runPartFromJson(Map<String, dynamic>? json) => json == null
    ? null
    : (
        hand: json['hand'] as String?,
        muted: {...?(json['muted'] as List?)?.cast<String>()},
      );

/// The ways of playing a piece whose scores are kept apart: each hand, the kit
/// without some of its pieces, and all of it.
enum PlayedWay {
  rightHand,
  leftHand,
  partOfKit,
  whole;

  static PlayedWay of(RunPart? part) => switch (part) {
    null => whole,
    (hand: 'left', muted: _) => leftHand,
    (hand: null, muted: _) => partOfKit,
    _ => rightHand,
  };
}

/// What a finished run counts for.
class RunCount {
  const RunCount({
    required this.score,
    this.part,
    required this.atSpeed,
    required this.withoutWait,
    this.oneHanded = false,
    this.id,
  });

  /// [twoHands] is whether the piece is written for two: with one, choosing
  /// that hand is playing it all.
  factory RunCount.of(
    SessionResult result, {
    required bool twoHands,
    Set<String> muted = const {},
  }) => RunCount(
    score: result.overallSyncPct,
    part: _partOf(twoHands: twoHands, hand: result.hands, muted: muted),
    atSpeed: result.speed >= .995,
    withoutWait: result.waitOnsetCount == 0,
    oneHanded: !twoHands,
    id: result.runId,
  );

  factory RunCount.fromJson(Map<String, dynamic> json) => RunCount(
    score: (json['score'] as num).toDouble(),
    part: runPartFromJson(json['part'] as Map<String, dynamic>?),
    atSpeed: json['atSpeed'] as bool,
    withoutWait: json['withoutWait'] as bool,
    oneHanded: json['oneHanded'] as bool,
  );

  Map<String, dynamic> toJson() => {
    'score': score,
    if (part case final part?) 'part': runPartToJson(part),
    'atSpeed': atSpeed,
    'withoutWait': withoutWait,
    'oneHanded': oneHanded,
  };

  /// From 0 to 100.
  final double score;

  /// Null for the whole piece.
  final RunPart? part;
  final bool atSpeed;
  final bool withoutWait;

  /// Whether the piece has nothing to play with a second hand.
  final bool oneHanded;

  /// The same on every device that knows this run.
  final String? id;

  PlayedWay get way => PlayedWay.of(part);

  bool get isWhole => part == null;

  /// The first thing a run good enough lacks to master its piece: `speed`,
  /// `hands`, `kit` or `wait`. Null when nothing is missing.
  String? get missingToMaster {
    if (!atSpeed) return 'speed';
    if (part case final part?) return part.hand == null ? 'kit' : 'hands';
    return withoutWait ? null : 'wait';
  }

  bool masters(PracticeSteps steps) =>
      missingToMaster == null && shownScore(score) >= steps.mastered;
}

/// The part of a piece written for [twoHands] that is played with [hand].
RunPart? _partOf({
  required bool twoHands,
  required String hand,
  required Set<String> muted,
}) {
  final one = twoHands && hand != 'both' ? hand : null;
  return one == null && muted.isEmpty ? null : (hand: one, muted: muted);
}

/// The part of its piece [player] is set to play, null for all of it.
RunPart? runPartOf(PlayerData player) => _partOf(
  twoHands: _hasTwoHands(player),
  hand: player.handsSelectionName,
  muted: _mutedOf(player),
);

bool _hasTwoHands(PlayerData player) =>
    !player.isPercussion && player.hasMultipleStaves;

/// A piece muted for another score, that this one does not have, is no matter.
Set<String> _mutedOf(PlayerData player) => player.isPercussion
    ? player.mutedDrumPieces.intersection(player.kitPieceIds.toSet())
    : const {};

/// What [result] counts for, played as [player] is set.
RunCount runCountOf(SessionResult result, PlayerData player) => RunCount.of(
  result,
  twoHands: _hasTwoHands(player),
  muted: _mutedOf(player),
);

/// What a finished run changed for its piece, said once at the end of it.
enum RunStepKind { placeFreed, mastered, partial }

/// [before] is the best score on the whole piece until this run, null without
/// one.
typedef RunStep = ({RunStepKind kind, RunCount run, double? before});

/// What [run] changed for [piece], as it was before it. Null for nothing to say.
///
/// A run good enough but not of the whole piece changes nothing: this is what is
/// said, for the player to know why the place stays taken.
RunStep? runStepOf(PlayedPiece? piece, RunCount run, PracticeSteps steps) {
  if (piece == null) return null;
  RunStep step(RunStepKind kind) => (kind: kind, run: run, before: piece.best);
  if (run.masters(steps) && !piece.mastered) return step(RunStepKind.mastered);
  if (!piece.holdsPlace || !isFreed(run.score, steps)) return null;
  return step(run.isWhole ? RunStepKind.placeFreed : RunStepKind.partial);
}

/// Where a piece stands. Each piece played is in exactly one group.
enum PieceGroup { inProgress, toPolish, setAside, mastered }

PieceGroup groupOf(PlayedPiece piece, PracticeSteps steps) {
  if (piece.mastered) return PieceGroup.mastered;
  if (isFreed(piece.best, steps)) return PieceGroup.toPolish;
  return piece.holdsPlace ? PieceGroup.inProgress : PieceGroup.setAside;
}

/// Whether [best] is enough to be replayed at any time without a place.
bool isFreed(double? best, PracticeSteps steps) =>
    best != null && shownScore(best) >= steps.free;

/// [pieces] with the places of a player who had none yet: the three latest that
/// are not good enough take them, for each instrument.
List<PlayedPiece> withFirstPlaces(
  List<PlayedPiece> pieces,
  PracticeSteps steps,
) => _filled([for (final p in pieces) p.copyWith(holdsPlace: false)], steps);

/// [pieces], latest first, after some of them came from elsewhere. A piece that
/// is good enough leaves its place, and only the three latest keep theirs. Those
/// [added] take what is free. What changes does so at [now].
List<PlayedPiece> withPlacesOf(
  List<PlayedPiece> pieces,
  PracticeSteps steps, {
  required DateTime now,
  Set<String> added = const {},
}) {
  final taken = <AppInstrument, int>{};
  final kept = [
    for (final piece in pieces)
      piece.copyWith(
        holdsPlace:
            piece.holdsPlace &&
            !isFreed(piece.best, steps) &&
            _take(taken, piece.instrument),
      ),
  ];
  final placed = _filled(kept, steps, only: added);
  return [
    for (final (i, piece) in placed.indexed)
      piece.holdsPlace == pieces[i].holdsPlace
          ? piece
          : pieces[i].withPlace(held: piece.holdsPlace, at: now),
  ];
}

List<PlayedPiece> _filled(
  List<PlayedPiece> pieces,
  PracticeSteps steps, {
  Set<String>? only,
}) {
  final taken = <AppInstrument, int>{};
  for (final piece in pieces) {
    if (piece.holdsPlace) _take(taken, piece.instrument);
  }
  return [
    for (final piece in pieces)
      if (!piece.holdsPlace &&
          !isFreed(piece.best, steps) &&
          (only == null || piece.isAnyOf(only)) &&
          _take(taken, piece.instrument))
        piece.copyWith(holdsPlace: true)
      else
        piece,
  ];
}

bool _take(Map<AppInstrument, int> taken, AppInstrument instrument) {
  final count = taken[instrument] ?? 0;
  if (count >= placesPerInstrument) return false;
  taken[instrument] = count + 1;
  return true;
}

/// Whether playing [entry] needs a place while the three are taken: the player
/// then says which piece leaves. Never for a piece in progress, nor for one that
/// is good enough.
bool needsSwap(
  List<PlayedPiece> pieces,
  CatalogEntry entry,
  AppInstrument instrument,
  PracticeSteps steps,
) {
  final own = pieces.where((p) => p.isAnyOf({entry.id})).firstOrNull;
  if (own != null && (own.holdsPlace || isFreed(own.best, steps))) return false;
  return pieces
          .where((p) => p.instrument == instrument && p.holdsPlace)
          .length >=
      placesPerInstrument;
}

/// The piece that leaves its place once [arriving] is played: chosen in the swap
/// window. Opening a piece takes no place, so nothing changes before.
@Riverpod(keepAlive: true)
class PendingSwap extends _$PendingSwap {
  @override
  ({String leaving, String arriving})? build() => null;

  void choose({required String leaving, required String arriving}) =>
      state = (leaving: leaving, arriving: arriving);

  /// Who leaves for [arriving], or null.
  String? leavingFor(String arriving) =>
      state?.arriving == arriving ? state?.leaving : null;

  void clear() => state = null;
}

/// Whether the piece opened holds one of the three places.
@riverpod
bool openPieceHoldsPlace(Ref ref) {
  final id = ref.watch(selectedScoreProvider)?.id;
  final pieces = ref.watch(recentPiecesProvider).valueOrNull;
  return id != null &&
      pieces != null &&
      pieces.any((p) => p.holdsPlace && p.isAnyOf({id}));
}
