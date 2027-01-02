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

import 'package:freezed_annotation/freezed_annotation.dart';

import 'instrument_context.dart';
import 'practice_places.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';

part 'account_pieces.freezed.dart';

/// A piece the account has played, as the server tells it (change:
/// add-music-played-pieces).
@freezed
abstract class AccountPiece with _$AccountPiece {
  const AccountPiece._();

  const factory AccountPiece({
    required CatalogEntry entry,

    /// The other [CatalogEntry.id] of the same piece: a score of the player that
    /// was accepted into the catalogue.
    String? otherId,
    required DateTime playedAt,

    /// Best score on the whole piece, 0 to 100, null while there is none.
    double? best,

    /// Null from a server that does not keep it yet.
    AccountProgress? progress,
  }) = _AccountPiece;

  Set<String> get ids => {entry.id, ?otherId};
}

/// What the runs of a piece on every device tell (change:
/// add-music-practice-places).
@freezed
abstract class AccountProgress with _$AccountProgress {
  const factory AccountProgress({
    /// Best run of the whole piece at normal speed without waiting.
    double? bestMastering,
    @Default(false) bool oneHanded,
    @Default(<PartBest>[]) List<PartBest> partBests,

    /// Every finished run, of which [tries] are the last.
    @Default(0) int runCount,
    @Default(<PieceTry>[]) List<PieceTry> tries,

    /// Null when no device has said whether it is in progress.
    PlaceState? place,
  }) = _AccountProgress;
}

/// Whether a piece is in progress. [startedAt] is null while it was only chosen.
typedef PlaceState = ({bool held, DateTime changedAt, DateTime? startedAt});

/// A piece that took or left its place, for the other devices.
@freezed
abstract class PlaceChange with _$PlaceChange {
  const factory PlaceChange({
    required String scoreId,
    required bool held,
    required DateTime changedAt,
    DateTime? startedAt,
  }) = _PlaceChange;

  /// What the server takes in one call.
  static const int mostAtOnce = 200;
}

/// The pieces of the [device] and those of the [account] together, latest first:
/// the highest best, the latest date, each piece once, each run once. What the
/// device calls a piece stays, and nothing of the device is lost. Its first notes
/// are those of the account when it has them: the device may have kept the piece
/// before they were known. The latest word
/// on a place is kept: how many there are is not looked at here.
List<PlayedPiece> mergePlayedPieces(
  List<PlayedPiece> device,
  List<AccountPiece> account,
  PracticeSteps steps,
) {
  final merged = [...device];
  for (final piece in account) {
    final same = [
      for (final p in merged)
        if (p.isAnyOf(piece.ids)) p,
    ];
    final joined = PlayedPiece.joining(
      same,
      entry: same.firstOrNull?.entry.withOpeningOf(piece.entry) ?? piece.entry,
      otherIds: piece.ids,
      instrument:
          same.firstOrNull?.instrument ??
          (piece.entry.instrument == ScoreInstrument.percussion
              ? AppInstrument.drums
              : AppInstrument.keyboard),
      playedAt: piece.playedAt,
      best: piece.best,
    );
    merged
      ..removeWhere(same.contains)
      ..add(switch (piece.progress) {
        final progress? => _withProgress(
          joined,
          progress,
          steps,
          wasOnlyChosen: same.every((p) => p.onlyChosen),
        ),
        null => joined.copyWith(
          onlyChosen: same.isNotEmpty && same.every((p) => p.onlyChosen),
        ),
      });
  }
  merged.sort((a, b) => b.playedAt.compareTo(a.playedAt));
  return merged;
}

PlayedPiece _withProgress(
  PlayedPiece piece,
  AccountProgress progress,
  PracticeSteps steps, {
  required bool wasOnlyChosen,
}) {
  final known = progress.tries;
  // Not sent yet. A run of before has no id: the same score played the same way is
  // the same run.
  final unsent = [
    for (final t in piece.tries)
      if (!known.any(
        (k) => t.id == null
            ? k.way == t.way && (k.score - t.score).abs() < .01
            : k.id == t.id,
      ))
        t,
  ];
  final knowsAll = known.length >= progress.runCount;
  final uncounted = unsent
      .where((t) => knowsAll || t.at.isAfter(known.first.at))
      .length;
  final place = progress.place;
  final since = piece.placeSince;
  final isNews =
      place != null && (since == null || place.changedAt.isAfter(since));
  return piece.copyWith(
    mastered:
        piece.mastered ||
        shownScore(progress.bestMastering ?? 0) >= steps.mastered,
    oneHanded: piece.oneHanded || progress.oneHanded,
    partBests: PlayedPiece.bestOfEachWay([
      ...piece.partBests,
      ...progress.partBests,
    ]),
    tryCount: math.max(piece.tryCount, progress.runCount + uncounted),
    tries: PlayedPiece.lastTries([...known, ...unsent]),
    holdsPlace: isNews ? place.held : piece.holdsPlace,
    placeChangedAt: isNews ? place.changedAt : piece.placeChangedAt,
    onlyChosen:
        wasOnlyChosen &&
        progress.runCount == 0 &&
        place != null &&
        place.startedAt == null,
  );
}
