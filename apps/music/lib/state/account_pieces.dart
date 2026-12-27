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

import 'instrument_context.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';

part 'account_pieces.freezed.dart';

/// A piece the account has played, as the server tells it (change:
/// add-music-played-pieces).
@freezed
abstract class AccountPiece with _$AccountPiece {
  const factory AccountPiece({
    required CatalogEntry entry,

    /// The other [CatalogEntry.id] of the same piece: a score of the player that
    /// was accepted into the catalogue.
    String? otherId,
    required DateTime playedAt,

    /// Best score on the whole piece, 0 to 100, null while there is none.
    double? best,
  }) = _AccountPiece;
}

/// The pieces of the [device] and those of the [account] together, latest first:
/// the highest best, the latest date, each piece once. What the device calls a
/// piece stays, and nothing of the device is lost but what passes [limit].
List<PlayedPiece> mergePlayedPieces(
  List<PlayedPiece> device,
  List<AccountPiece> account, {
  required int limit,
}) {
  final merged = [...device];
  for (final piece in account) {
    final ids = {piece.entry.id, ?piece.otherId};
    final same = [
      for (final p in merged)
        if (p.isAnyOf(ids)) p,
    ];
    merged
      ..removeWhere(same.contains)
      ..add(
        PlayedPiece.joining(
          same,
          entry: same.firstOrNull?.entry ?? piece.entry,
          otherIds: ids,
          instrument:
              same.firstOrNull?.instrument ??
              (piece.entry.instrument == ScoreInstrument.percussion
                  ? AppInstrument.drums
                  : AppInstrument.keyboard),
          playedAt: piece.playedAt,
          best: piece.best,
        ),
      );
  }
  merged.sort((a, b) => b.playedAt.compareTo(a.playedAt));
  return merged.take(limit).toList(growable: false);
}
